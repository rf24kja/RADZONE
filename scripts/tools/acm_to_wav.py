#!/usr/bin/env python3
"""InterPlay ACM -> WAV decoder (16-bit PCM).

Direct Python port of the ACM decoder from fallout2-ce
(*src/sound_decoder.cc*, 1296 lines, functions soundDecoderInit/ReadBands/
ReadBand_Fmt*/untransform_*). Only the Python standard library is used.

The port keeps the original C semantics, including:
  * LSB-first bit reader (``hold |= ch << bits``);
  * 512-byte input chunks, EOF is padded with zeros (decoder keeps emitting
    silence up to the declared sample count);
  * the global 16-bit ``_AudioDecoder_scale_tbl`` that is *never* cleared
    between blocks (out-of-range lookups therefore return stale values from
    earlier blocks -- reproduced here via a ``prev_fills`` history);
  * 32-bit truncating arithmetic on the sample/state arrays;
  * ReadBand_Fmt31 (used by some Russian localizations) returning 0, which
    makes ReadBands() report failure so untransform_all() is skipped.

Usage:
  python scripts/tools/acm_to_wav.py --input <dir> --output <dir> [--manifest m.json]
                                     [--jobs N] [--limit N] [--verbose]
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import traceback
from array import array

__all__ = ["AcmDecoder", "AcmError", "decode_file"]

SIGNATURE = 0x032897  # 24 bits: file starts with 97 28 03
VERSION = 1

IN_BUFFER_SIZE = 512

M32 = 0xFFFFFFFF


def s16(v: int) -> int:
    """Truncate to signed 16 bit (C ``short`` store)."""
    v &= 0xFFFF
    return v - 0x10000 if v >= 0x8000 else v


def s32(v: int) -> int:
    """Truncate to signed 32 bit (C ``int`` store)."""
    v &= M32
    return v - 0x100000000 if v >= 0x80000000 else v


class AcmError(Exception):
    pass


# ---------------------------------------------------------------------------
# pack tables (init_pack_tables)
# ---------------------------------------------------------------------------

PACK3_3 = [0] * 32
PACK5_3 = [0] * 128
PACK11_2 = [0] * 128

for _i in range(3):
    for _j in range(3):
        for _m in range(3):
            PACK3_3[_i + _j * 3 + _m * 9] = _i + _j * 4 + _m * 16

for _i in range(5):
    for _j in range(5):
        for _m in range(5):
            PACK5_3[_i + _j * 5 + _m * 25] = _i + _j * 8 + _m * 64

for _i in range(11):
    for _j in range(11):
        PACK11_2[_i + _j * 11] = _i + _j * 16


class AcmDecoder:
    """Streaming-free decoder: file bytes in, list of 16-bit samples out."""

    def __init__(self, blob: bytes):
        self._data = blob
        self._pos = 0
        self.hold = 0
        self.bits = 0

        # scale table emulation (global _AudioDecoder_scale_tbl, never cleared)
        self.step = 0
        self.qn = 0          # filled range: [-qn, qn - 1]
        self.prev_fills = []  # list of (lo, hi, step), newest last

        self._parse_header()

    # -- bit reader (soundDecoderRequireBits / DropBits) --------------------
    def _next_chunk_byte(self) -> int:
        if self._pos < len(self._data):
            b = self._data[self._pos]
            self._pos += 1
            return b
        # EOF: readProc returns 0 -> buffer is zeroed -> infinite zeros
        return 0

    def require_bits(self, n: int) -> None:
        while self.bits < n:
            ch = self._next_chunk_byte()
            self.hold = (self.hold | (ch << self.bits)) & M32
            self.bits += 8

    def drop_bits(self, n: int) -> None:
        self.hold = (self.hold >> n) & M32
        self.bits -= n

    def read(self, n: int) -> int:
        self.require_bits(n)
        v = self.hold & ((1 << n) - 1)
        self.drop_bits(n)
        return v

    # -- header (soundDecoderInit) ------------------------------------------
    def _parse_header(self) -> None:
        if len(self._data) < 8:
            raise AcmError("file too small (%d bytes), not an ACM" % len(self._data))

        sig = self.read(24)
        if sig != SIGNATURE:
            raise AcmError("bad signature 0x%06x (expected 0x%06x)" % (sig, SIGNATURE))

        ver = self.read(8)
        if ver != VERSION:
            raise AcmError("unsupported version %d (expected %d)" % (ver, VERSION))

        file_cnt = self.read(16)
        file_cnt |= self.read(16) << 16
        channels = self.read(16)
        rate = self.read(16)
        levels = self.read(4)
        samples_per_subband = self.read(12)

        if channels <= 0:
            raise AcmError("bad channel count %d" % channels)
        if rate <= 0:
            raise AcmError("bad sample rate %d" % rate)
        if levels > 15:
            raise AcmError("bad levels %d" % levels)
        if samples_per_subband <= 0:
            raise AcmError("bad samples_per_subband %d" % samples_per_subband)

        self.file_cnt = file_cnt
        self.channels = channels
        self.rate = rate
        self.levels = levels
        self.subbands = 1 << levels
        self.samples_per_subband = samples_per_subband
        self.total_samples = samples_per_subband * self.subbands

        if levels:
            v73 = 3 * self.subbands // 2 - 2
        else:
            v73 = 0

        self.block_samples_per_subband = 2048 // self.subbands - 2
        if self.block_samples_per_subband < 1:
            self.block_samples_per_subband = 1
        self.block_total_samples = (
            self.block_samples_per_subband * self.subbands
        )

        # Over-allocated like the C original (which also overruns).
        self.samples = [0] * (self.total_samples + 8 * self.block_total_samples)
        # prev_samples state (int units: one int == the 32-bit pair C reads)
        prev_ints = max(v73, 4 * self.subbands + 16) + 16
        self.prev = [0] * prev_ints

    # -- scale table --------------------------------------------------------
    def scale(self, k: int) -> int:
        qn = self.qn
        if -qn <= k < qn:
            v = (k * self.step) & 0xFFFF
            return v - 0x10000 if v >= 0x8000 else v
        for lo, hi, step in reversed(self.prev_fills):
            if lo <= k <= hi:
                v = (k * step) & 0xFFFF
                return v - 0x10000 if v >= 0x8000 else v
        return 0

    # -- ReadBand_* --------------------------------------------------------
    def band_fail(self, offset: int, bits: int) -> bool:
        return False

    def band_fmt0(self, offset: int, bits: int) -> bool:
        n = self.samples_per_subband
        st = self.subbands
        s = self.samples
        idx = offset
        for _ in range(n):
            s[idx] = 0
            idx += st
        return True

    def band_fmt3_16(self, offset: int, bits: int) -> bool:
        shift = bits - 1
        half = 1 << shift
        n = self.samples_per_subband
        st = self.subbands
        s = self.samples
        mask = (1 << bits) - 1
        qn = self.qn
        step = self.step
        prev_fills = self.prev_fills
        hold = self.hold
        bits_left = self.bits
        read_byte = self._next_chunk_byte
        pos = self._pos
        data = self._data
        dlen = len(data)
        idx = offset
        for _ in range(n):
            while bits_left < bits:
                if pos < dlen:
                    ch = data[pos]
                    pos += 1
                else:
                    ch = 0
                hold = (hold | (ch << bits_left)) & M32
                bits_left += 8
            v = hold & mask
            hold = (hold >> bits) & M32
            bits_left -= bits

            k = v - half
            if -qn <= k < qn:
                x = (k * step) & 0xFFFF
                s[idx] = x - 0x10000 if x >= 0x8000 else x
            else:
                val = 0
                for lo, hi, stp in reversed(prev_fills):
                    if lo <= k <= hi:
                        x = (k * stp) & 0xFFFF
                        val = x - 0x10000 if x >= 0x8000 else x
                        break
                s[idx] = val
            idx += st
        self._pos = pos
        self.hold = hold
        self.bits = bits_left
        return True

    def band_fmt17(self, offset: int, bits: int) -> bool:
        n = self.samples_per_subband
        st = self.subbands
        s = self.samples
        sc = self.scale
        idx = offset
        i = n
        while i != 0:
            self.require_bits(3)
            value = self.hold & 0xFF
            if not (value & 0x01):
                self.drop_bits(1)
                s[idx] = 0
                idx += st
                i -= 1
                if i == 0:
                    break
                s[idx] = 0
                idx += st
                i -= 1
                if i == 0:
                    break
            elif not (value & 0x02):
                self.drop_bits(2)
                s[idx] = 0
                idx += st
                i -= 1
                if i == 0:
                    break
            else:
                self.drop_bits(3)
                s[idx] = sc(1) if (value & 0x04) else sc(-1)
                idx += st
                i -= 1
        return True

    def band_fmt18(self, offset: int, bits: int) -> bool:
        n = self.samples_per_subband
        st = self.subbands
        s = self.samples
        sc = self.scale
        idx = offset
        i = n
        while i != 0:
            self.require_bits(2)
            value = self.hold
            if not (value & 0x01):
                self.drop_bits(1)
                s[idx] = 0
                idx += st
                i -= 1
                if i == 0:
                    return True
            else:
                self.drop_bits(2)
                s[idx] = sc(1) if (value & 0x02) else sc(-1)
                idx += st
                i -= 1
        return True

    def band_fmt19(self, offset: int, bits: int) -> bool:
        n = self.samples_per_subband
        st = self.subbands
        s = self.samples
        sc = self.scale
        idx = offset
        i = n
        while i != 0:
            self.require_bits(5)
            value = self.hold & 0x1F
            self.drop_bits(5)
            value = PACK3_3[value]
            s[idx] = sc((value & 0x03) - 1)
            idx += st
            i -= 1
            if i == 0:
                break
            s[idx] = sc(((value >> 2) & 0x03) - 1)
            idx += st
            i -= 1
            if i == 0:
                break
            s[idx] = sc((value >> 4) - 1)
            idx += st
            i -= 1
        return True

    def band_fmt20(self, offset: int, bits: int) -> bool:
        n = self.samples_per_subband
        st = self.subbands
        s = self.samples
        sc = self.scale
        idx = offset
        i = n
        while i != 0:
            self.require_bits(4)
            value = self.hold & 0xFF
            if not (value & 0x01):
                self.drop_bits(1)
                s[idx] = 0
                idx += st
                i -= 1
                if i == 0:
                    break
                s[idx] = 0
                idx += st
                i -= 1
                if i == 0:
                    break
            elif not (value & 0x02):
                self.drop_bits(2)
                s[idx] = 0
                idx += st
                i -= 1
                if i == 0:
                    break
            else:
                self.drop_bits(4)
                if value & 0x08:
                    s[idx] = sc(2) if (value & 0x04) else sc(1)
                else:
                    s[idx] = sc(-1) if (value & 0x04) else sc(-2)
                idx += st
                i -= 1
        return True

    def band_fmt21(self, offset: int, bits: int) -> bool:
        n = self.samples_per_subband
        st = self.subbands
        s = self.samples
        sc = self.scale
        idx = offset
        i = n
        while i != 0:
            self.require_bits(3)
            value = self.hold & 0xFF
            if not (value & 0x01):
                self.drop_bits(1)
                s[idx] = 0
                idx += st
                i -= 1
                if i == 0:
                    break
            else:
                self.drop_bits(3)
                if value & 0x04:
                    s[idx] = sc(2) if (value & 0x02) else sc(1)
                else:
                    s[idx] = sc(-1) if (value & 0x02) else sc(-2)
                idx += st
                i -= 1
        return True

    def band_fmt22(self, offset: int, bits: int) -> bool:
        n = self.samples_per_subband
        st = self.subbands
        s = self.samples
        sc = self.scale
        idx = offset
        i = n
        while i != 0:
            self.require_bits(7)
            value = self.hold & 0x7F
            self.drop_bits(7)
            value = PACK5_3[value]
            s[idx] = sc((value & 7) - 2)
            idx += st
            i -= 1
            if i == 0:
                break
            s[idx] = sc(((value >> 3) & 7) - 2)
            idx += st
            i -= 1
            if i == 0:
                break
            s[idx] = sc((value >> 6) - 2)
            idx += st
            i -= 1
        return True

    def band_fmt23(self, offset: int, bits: int) -> bool:
        n = self.samples_per_subband
        st = self.subbands
        s = self.samples
        sc = self.scale
        idx = offset
        i = n
        while i != 0:
            self.require_bits(5)
            value = self.hold
            if not (value & 0x01):
                self.drop_bits(1)
                s[idx] = 0
                idx += st
                i -= 1
                if i == 0:
                    break
                s[idx] = 0
                idx += st
                i -= 1
                if i == 0:
                    break
            elif not (value & 0x02):
                self.drop_bits(2)
                s[idx] = 0
                idx += st
                i -= 1
                if i == 0:
                    break
            elif not (value & 0x04):
                self.drop_bits(4)
                s[idx] = sc(1) if (value & 0x08) else sc(-1)
                idx += st
                i -= 1
                if i == 0:
                    break
            else:
                self.drop_bits(5)
                v = (value >> 3) & 0x03
                if v >= 2:
                    v += 3
                s[idx] = sc(v - 3)
                idx += st
                i -= 1
        return True

    def band_fmt24(self, offset: int, bits: int) -> bool:
        n = self.samples_per_subband
        st = self.subbands
        s = self.samples
        sc = self.scale
        idx = offset
        i = n
        while i != 0:
            self.require_bits(4)
            value = self.hold & 0xFF
            if not (value & 0x01):
                self.drop_bits(1)
                s[idx] = 0
                idx += st
                i -= 1
                if i == 0:
                    break
            elif not (value & 0x02):
                self.drop_bits(3)
                s[idx] = sc(1) if (value & 0x04) else sc(-1)
                idx += st
                i -= 1
                if i == 0:
                    break
            else:
                self.drop_bits(4)
                v = (value >> 2) & 0x03
                if v >= 2:
                    v += 3
                s[idx] = sc(v - 3)
                idx += st
                i -= 1
        return True

    def band_fmt26(self, offset: int, bits: int) -> bool:
        n = self.samples_per_subband
        st = self.subbands
        s = self.samples
        sc = self.scale
        idx = offset
        i = n
        while i != 0:
            self.require_bits(5)
            value = self.hold
            if not (value & 0x01):
                self.drop_bits(1)
                s[idx] = 0
                idx += st
                i -= 1
                if i == 0:
                    break
                s[idx] = 0
                idx += st
                i -= 1
                if i == 0:
                    break
            elif not (value & 0x02):
                self.drop_bits(2)
                s[idx] = 0
                idx += st
                i -= 1
                if i == 0:
                    break
            else:
                self.drop_bits(5)
                v = (value >> 2) & 0x07
                if v >= 4:
                    v += 1
                s[idx] = sc(v - 4)
                idx += st
                i -= 1
        return True

    def band_fmt27(self, offset: int, bits: int) -> bool:
        n = self.samples_per_subband
        st = self.subbands
        s = self.samples
        sc = self.scale
        idx = offset
        i = n
        while i != 0:
            self.require_bits(4)
            value = self.hold
            if not (value & 0x01):
                self.drop_bits(1)
                s[idx] = 0
                idx += st
                i -= 1
                if i == 0:
                    break
            else:
                self.drop_bits(4)
                v = (value >> 1) & 0x07
                if v >= 4:
                    v += 1
                s[idx] = sc(v - 4)
                idx += st
                i -= 1
        return True

    def band_fmt29(self, offset: int, bits: int) -> bool:
        n = self.samples_per_subband
        st = self.subbands
        s = self.samples
        sc = self.scale
        idx = offset
        i = n
        while i != 0:
            self.require_bits(7)
            value = self.hold & 0x7F
            self.drop_bits(7)
            value = PACK11_2[value]
            s[idx] = sc((value & 0x0F) - 5)
            idx += st
            i -= 1
            if i == 0:
                break
            s[idx] = sc((value >> 4) - 5)
            idx += st
            i -= 1
        return True

    def band_fmt31(self, offset: int, bits: int) -> bool:
        """Raw 16-bit band (Russian localizations). Returns False like the original."""
        s = self.samples
        shift = 16 - self.levels
        for i in range(self.total_samples):
            v = self.read(16)
            s[i] = s32((v << 16) >> shift)
        return False

    # -- ReadBands ----------------------------------------------------------
    def read_bands(self) -> bool:
        table = _BAND_TABLE
        quant_bits = self.read(4)
        step = self.read(16)
        self.step = step

        qn = 1 << quant_bits
        self.qn = qn
        # C fills [-qn, qn-1]; older fills stay in place elsewhere.
        self.prev_fills.append((-qn, qn - 1, step))
        if len(self.prev_fills) > 64:
            # keep memory bounded, the oldest entries are effectively dead
            del self.prev_fills[0:32]

        for index in range(self.subbands):
            bits = self.read(5)
            if not table[bits](self, index, bits):
                return False
        return True

    # -- untransform --------------------------------------------------------
    def untransform_subband0(self, p1: int, si: int, a3: int, a4: int) -> None:
        prev = self.prev
        s = self.samples

        if a4 == 2:
            return

        if a4 == 4:
            p9 = si + a3
            p10 = si + 3 * a3
            p11 = si + 2 * a3
            q = p1
            for _ in range(a3):
                x = prev[q]
                v12 = x >> 16
                v13 = s[si]
                s[si] = s32(s16(x & 0xFFFF) + 2 * v12 + v13)
                v14 = s[p9]
                s[p9] = s32(2 * v13 - v12 - v14)
                v15 = s[p11]
                s[p11] = s32(2 * v14 + v15 + v13)
                v16 = s[p10]
                s[p10] = s32(2 * v15 - v14 - v16)
                p10 += 1
                p11 += 1
                p9 += 1
                prev[q] = s32((v15 & 0xFFFF) | ((v16 & 0xFFFF) << 16))
                q += 1
                si += 1
            return

        v30 = a4 >> 1
        q = p1
        for _ in range(a3):
            p19 = si
            x = prev[q]
            v20 = s16(x & 0xFFFF)
            v22 = x >> 16
            for _ in range(v30 >> 1):
                v24 = s[p19]
                s[p19] = s32(2 * v22 + v20 + v24)
                p19 += a3
                v26 = s[p19]
                s[p19] = s32(2 * v24 - v22 - v26)
                p19 += a3
                v20 = s[p19]
                s[p19] = s32(2 * v26 + v24 + v20)
                p19 += a3
                v22 = s[p19]
                s[p19] = s32(2 * v20 - v26 - v22)
                p19 += a3
            prev[q] = s32((v20 & 0xFFFF) | ((v22 & 0xFFFF) << 16))
            q += 1
            si += 1

    def untransform_subband(self, p1: int, si: int, a3: int, a4: int) -> None:
        prev = self.prev
        s = self.samples

        if a4 == 4:
            v4i = si + 4 * a3
            v5i = si + 3 * a3
            v6i = si + 2 * a3
            q = p1
            w = si
            for _ in range(a3):
                v7 = prev[q + 1] & M32
                v8 = s[w] & M32
                s[w] = s32((prev[q] & M32) + 2 * v7)
                v9 = s[v4i] & M32
                s[v4i] = s32(2 * v8 - v7 - v9)
                v10 = s[v6i] & M32
                v5i += 1
                s[v6i] = s32((s[v6i] & M32) + 2 * v9 + v8)
                v11 = s[v5i - 1] & M32
                v6i += 1
                s[v5i - 1] = s32(2 * v10 - v9 - v11)
                v4i += 1
                prev[q] = s32(v10)
                prev[q + 1] = s32(v11)
                q += 2
                w += 1
            return

        v24 = a3
        q = p1
        w = si
        while v24 != 0:
            v13 = a4 >> 2
            v14 = w
            v15 = prev[q]
            v16 = prev[q + 1]
            for _ in range(v13):
                v17 = s[v14]
                s[v14] = s32(2 * v16 + v15 + v17)
                v18 = v14 + a3
                v19 = s[v18]
                s[v18] = s32(2 * v17 - v16 - v19)
                v20i = v18 + a3
                v15 = s[v20i]
                s[v20i] = s32(2 * v19 + v17 + v15)
                v21 = v20i + a3
                v16 = s[v21]
                s[v21] = s32(2 * v15 - v19 - v16)
                v14 = v21 + a3
            prev[q] = s32(v15)
            prev[q + 1] = s32(v16)
            q += 2
            w += 1
            v24 -= 1

    def untransform_all(self) -> None:
        if not self.levels:
            return

        s = self.samples
        v8 = self.samples_per_subband
        si = 0
        q = 0
        bsps = self.block_samples_per_subband
        while v8 > 0:
            v3 = self.subbands >> 1
            v4 = bsps
            if v4 > v8:
                v4 = v8
            v4 *= 2

            self.untransform_subband0(q, si, v3, v4)

            for v6 in range(v4):
                i = si + v6 * v3
                s[i] = s32(s[i] + 1)

            j = q + v3
            while True:
                v3 >>= 1
                v4 *= 2
                if v3 == 0:
                    break
                self.untransform_subband(j, si, v3, v4)
                j += 2 * v3

            si += self.block_total_samples
            v8 -= bsps

    # -- block fill / decode (soundDecoderFill / soundDecoderDecode) --------
    def fill(self) -> bool:
        ok = self.read_bands()
        if ok:
            self.untransform_all()
        self.file_cnt -= self.total_samples
        self.samp_ptr = 0
        self.samp_cnt = self.total_samples
        if self.file_cnt < 0:
            self.samp_cnt += self.file_cnt
            self.file_cnt = 0
        return True

    def decode(self) -> array:
        self.samp_ptr = 0
        self.samp_cnt = 0
        out = array("H")
        levels = self.levels
        s = self.samples
        total = self.wanted
        append = out.append
        while len(out) < total:
            if self.samp_cnt == 0:
                if self.file_cnt == 0:
                    break
                self.fill()
            n = self.samp_cnt
            if n > total - len(out):
                n = total - len(out)
            p = self.samp_ptr
            for i in range(p, p + n):
                append((s[i] >> levels) & 0xFFFF)
            self.samp_ptr = p + n
            self.samp_cnt -= n
        return out

    @property
    def wanted(self) -> int:
        return self._wanted

    @wanted.setter
    def wanted(self, v: int) -> None:
        self._wanted = v

    def decode_all(self) -> array:
        self._wanted = self.file_cnt
        return self.decode()


# _ReadBand_tbl[32]
_BAND_TABLE = [
    AcmDecoder.band_fmt0,
    AcmDecoder.band_fail,
    AcmDecoder.band_fail,
    AcmDecoder.band_fmt3_16,
    AcmDecoder.band_fmt3_16,
    AcmDecoder.band_fmt3_16,
    AcmDecoder.band_fmt3_16,
    AcmDecoder.band_fmt3_16,
    AcmDecoder.band_fmt3_16,
    AcmDecoder.band_fmt3_16,
    AcmDecoder.band_fmt3_16,
    AcmDecoder.band_fmt3_16,
    AcmDecoder.band_fmt3_16,
    AcmDecoder.band_fmt3_16,
    AcmDecoder.band_fmt3_16,
    AcmDecoder.band_fmt3_16,
    AcmDecoder.band_fmt3_16,
    AcmDecoder.band_fmt17,
    AcmDecoder.band_fmt18,
    AcmDecoder.band_fmt19,
    AcmDecoder.band_fmt20,
    AcmDecoder.band_fmt21,
    AcmDecoder.band_fmt22,
    AcmDecoder.band_fmt23,
    AcmDecoder.band_fmt24,
    AcmDecoder.band_fail,
    AcmDecoder.band_fmt26,
    AcmDecoder.band_fmt27,
    AcmDecoder.band_fail,
    AcmDecoder.band_fmt29,
    AcmDecoder.band_fail,
    AcmDecoder.band_fmt31,
]
assert len(_BAND_TABLE) == 32


# ---------------------------------------------------------------------------
# WAV output
# ---------------------------------------------------------------------------

def write_wav(path: str, samples: array, rate: int, channels: int) -> None:
    import struct
    import sys as _sys

    if _sys.byteorder != "little":
        samples = array("H", samples)
        samples.byteswap()

    data = samples.tobytes()
    hdr = b"RIFF" + struct.pack("<I", 36 + len(data)) + b"WAVEfmt "
    hdr += struct.pack("<IHHIIHH", 16, 1, channels, rate, rate * channels * 2,
                       channels * 2, 16)
    hdr += b"data" + struct.pack("<I", len(data))
    with open(path, "wb") as f:
        f.write(hdr)
        f.write(data)


def stats_of(samples: array, channels: int):
    """RMS / peak in int16 units."""
    if not samples:
        return 0.0, 0
    peak = 0
    acc = 0
    for v in samples:
        x = v - 65536 if v >= 32768 else v
        if x < 0:
            x = -x
        if x > peak:
            peak = x
        acc += x * x
    rms = (acc / len(samples)) ** 0.5
    return rms, peak


def decode_file(src: str, dst: str | None = None):
    """Decode one ACM file. Returns a manifest record dict."""
    name = os.path.basename(src)
    rec = {
        "name": name,
        "wav": dst,
        "sample_rate": 0,
        "channels": 0,
        "frames": 0,
        "duration": 0.0,
        "ok": False,
        "error": None,
        "source_bytes": os.path.getsize(src),
    }
    try:
        with open(src, "rb") as f:
            blob = f.read()
        dec = AcmDecoder(blob)
        samples = dec.decode_all()
        if not samples:
            raise AcmError("decoder produced 0 samples")
        ch = dec.channels
        rate = dec.rate
        if len(samples) % ch:
            # pad to whole frames
            samples.extend([0] * (ch - len(samples) % ch))
        frames = len(samples) // ch
        rms, peak = stats_of(samples, ch)
        if dst:
            write_wav(dst, samples, rate, ch)
        rec.update({
            "sample_rate": rate,
            "channels": ch,
            "frames": frames,
            "duration": round(frames / rate, 4),
            "levels": dec.levels,
            "subbands": dec.subbands,
            "samples_per_subband": dec.samples_per_subband,
            "rms": round(rms, 2),
            "peak": peak,
            "ok": True,
        })
        if peak == 0:
            rec["warning"] = "silence"
    except AcmError as e:
        rec["error"] = str(e)
    except Exception as e:  # noqa: BLE001 - never abort the whole run
        rec["error"] = "%s: %s" % (type(e).__name__, e)
        rec["traceback"] = traceback.format_exc(limit=3)
    return rec


def _job(args):
    src, dst = args
    return decode_file(src, dst)


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description="Convert InterPlay ACM to 16-bit PCM WAV")
    ap.add_argument("--input", required=True, help="directory with .ACM files")
    ap.add_argument("--output", required=True, help="output directory for .WAV")
    ap.add_argument("--manifest", default=None, help="write JSON manifest here")
    ap.add_argument("--jobs", type=int, default=1, help="parallel processes")
    ap.add_argument("--limit", type=int, default=0, help="only first N files (debug)")
    ap.add_argument("--verbose", action="store_true")
    args = ap.parse_args(argv)

    src_dir = os.path.abspath(args.input)
    out_dir = os.path.abspath(args.output)
    os.makedirs(out_dir, exist_ok=True)

    names = sorted(
        f for f in os.listdir(src_dir) if f.lower().endswith(".acm")
    )
    if args.limit:
        names = names[: args.limit]
    if not names:
        print("no .ACM files in %s" % src_dir, file=sys.stderr)
        return 2

    jobs = [(os.path.join(src_dir, n),
             os.path.join(out_dir, os.path.splitext(n)[0] + ".wav")) for n in names]

    records = []
    if args.jobs > 1:
        import multiprocessing as mp
        with mp.Pool(args.jobs) as pool:
            for i, rec in enumerate(pool.imap_unordered(_job, jobs), 1):
                records.append(rec)
                if args.verbose and i % 50 == 0:
                    print("  %d/%d" % (i, len(jobs)), file=sys.stderr)
    else:
        for i, job in enumerate(jobs, 1):
            records.append(_job(job))
            if args.verbose and i % 50 == 0:
                print("  %d/%d" % (i, len(jobs)), file=sys.stderr)

    records.sort(key=lambda r: r["name"])

    ok = [r for r in records if r["ok"]]
    bad = [r for r in records if not r["ok"]]
    total_dur = sum(r["duration"] for r in ok)
    print("files: %d  ok: %d  fail: %d  (%.2f%% ok)"
          % (len(records), len(ok), len(bad),
             100.0 * len(ok) / max(1, len(records))))
    if ok:
        print("audio: %.1f s total, avg %.2f s/file, avg rate %d Hz, channels %s"
              % (total_dur, total_dur / len(ok),
                 round(sum(r["sample_rate"] for r in ok) / len(ok)),
                 sorted({r["channels"] for r in ok})))

    if args.manifest:
        with open(args.manifest, "w", encoding="utf-8") as f:
            json.dump({"generated_by": "acm_to_wav.py", "input": src_dir,
                       "output": out_dir, "files": records}, f, indent=1)
        print("manifest: %s" % args.manifest)

    return 0 if not bad else 1


if __name__ == "__main__":
    sys.exit(main())
