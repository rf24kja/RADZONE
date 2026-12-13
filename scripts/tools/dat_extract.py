#!/usr/bin/env python3
"""Fallout 2 DAT v1 reader / extractor (stdlib only).

Layout determined empirically from the local GOG/Ecco installation
(C:\\Code\\REA_FALLOUT\\Fallout2\\critter.dat, master.dat):

    [file data region, offset 0 .. tree_start)     <- per-file zlib streams
    [u32 LE entry_count]
    [entry_count entries]
    [u32 LE trailer]                                <- checksum/magic

    entry := u32 LE name_len
             name_len bytes of name (backslash separated, latin-1)
             u8  flag            (bit 0 = zlib packed, 0x40 = directory)
             u32 LE unpacked_size
             u32 LE stored_size     (bytes occupied inside the dat)
             u32 LE offset          (file data region)

Notes:
  * The directory tree lives at the END of the archive, is little-endian and
    has no root header besides the entry count.
  * Every entry in critter.dat has flag == 1 (zlib). Stored sizes there are the
    compressed lengths, unpacked sizes the inflated lengths (verified: the
    concatenated streams fill exactly [0, tree_start)).
  * The payload inside *.pro files is BIG-endian (Fallout proto on-disk format),
    which is handled by proto_parser.py.

Usage:
    python dat_extract.py --dat <file.dat> --list [--glob "proto\\critters\\*"]
    python dat_extract.py --dat <file.dat> --extract "proto\\critters\\*" --out <dir>
"""

import argparse
import fnmatch
import os
import struct
import sys
import zlib

FLAG_PACKED = 0x01
FLAG_DIR = 0x40


class DatEntry(object):
    __slots__ = ("name", "flag", "unpacked_size", "stored_size", "offset")

    def __init__(self, name, flag, unpacked_size, stored_size, offset):
        self.name = name
        self.flag = flag
        self.unpacked_size = unpacked_size
        self.stored_size = stored_size
        self.offset = offset

    @property
    def is_dir(self):
        return bool(self.flag & FLAG_DIR)

    def __repr__(self):
        return "DatEntry(%r, flag=0x%02x, %d->%d @%d)" % (
            self.name,
            self.flag,
            self.stored_size,
            self.unpacked_size,
            self.offset,
        )


class DatArchive(object):
    def __init__(self, path):
        self.path = path
        self._fh = open(path, "rb")
        self._size = os.fstat(self._fh.fileno()).st_size
        self.tree_start = None
        self.entries = []
        self._load_tree()

    # -- tree discovery ---------------------------------------------------
    def _read_at(self, offset, length):
        self._fh.seek(offset)
        return self._fh.read(length)

    def _parse_tree(self, start):
        """Try to parse a tree at `start`. Returns (count, entries) or None."""
        head = self._read_at(start, self._size - start)
        if len(head) < 8:
            return None
        (count,) = struct.unpack("<I", head[0:4])
        if count <= 0 or count > 2_000_000:
            return None
        pos = 4
        entries = []
        n = len(head)
        for _ in range(count):
            if pos + 4 > n:
                return None
            (name_len,) = struct.unpack("<I", head[pos:pos + 4])
            pos += 4
            if name_len == 0 or name_len > 512 or pos + name_len + 13 > n:
                return None
            raw = head[pos:pos + name_len]
            pos += name_len
            # names must be printable ascii / cp1251-ish, no control chars
            if any(b < 0x20 or b == 0x7F for b in raw):
                return None
            flag = head[pos]
            pos += 1
            unpacked, stored, offset = struct.unpack("<3I", head[pos:pos + 12])
            pos += 12
            if offset > start or stored > self._size:
                return None
            entries.append(
                DatEntry(raw.decode("latin-1"), flag, unpacked, stored, offset)
            )
        return count, entries

    def _discover_tree(self):
        """Find the tree start.

        Primary method: walk the data region as a sequence of zlib streams (the
        shipped archives store every file packed). Fallback: brute-force scan of
        the tail window for a position whose parse consumes the archive exactly.
        """
        start = self._walk_streams()
        if start is not None:
            parsed = self._parse_tree(start)
            if parsed and parsed[0] == len(parsed[1]):
                return start, parsed[1]
        # fallback: scan the tail for a self-consistent tree. The tree start is
        # not guaranteed to be 4-byte aligned relative to the archive start
        # (name lengths are arbitrary), so scan byte by byte.
        window = min(self._size, 16 * 1024 * 1024)
        base = self._size - window
        blob = self._read_at(base, window)
        unpack = struct.Struct("<I").unpack_from
        for delta in range(0, window - 16):
            (count,) = unpack(blob, delta)
            if count < 100 or count > 2_000_000:
                continue
            (name_len,) = unpack(blob, delta + 4)
            if name_len < 3 or name_len > 200:
                continue
            name = blob[delta + 8:delta + 8 + name_len]
            if not name or any(b < 0x20 or b >= 0x7F for b in name):
                continue
            parsed = self._parse_tree(base + delta)
            if parsed and parsed[0] == len(parsed[1]):
                return base + delta, parsed[1]
        raise ValueError("cannot locate DAT directory tree: %s" % self.path)

    def _walk_streams(self):
        """Return the offset right after the last packed file (or None)."""
        self._fh.seek(0)
        offset = 0
        size = self._size
        while offset < size:
            self._fh.seek(offset)
            chunk = self._fh.read(min(4 * 1024 * 1024, size - offset))
            first = chunk[0:1]
            if first not in (b"\x78",):  # not a zlib CMF byte -> end of data region
                return offset if offset else None
            dec = zlib.decompressobj()
            total_in = 0
            try:
                while chunk:
                    dec.decompress(chunk)
                    total_in += len(chunk)
                    if dec.eof:
                        break
                    if total_in >= size - offset:
                        return None
                    chunk = self._fh.read(min(4 * 1024 * 1024, size - offset - total_in))
            except zlib.error:
                return offset if offset else None
            if not dec.eof:
                return None
            consumed = total_in - len(dec.unused_data)
            if consumed <= 0:
                return None
            offset += consumed
        return None

    def _load_tree(self):
        start, entries = self._discover_tree()
        self.tree_start = start
        self.entries = entries

    # -- access -----------------------------------------------------------
    def list(self, pattern=None):
        out = []
        for e in self.entries:
            if e.is_dir:
                continue
            if pattern is None or match_path(e.name, pattern):
                out.append(e)
        return out

    def read(self, entry):
        self._fh.seek(entry.offset)
        raw = self._fh.read(entry.stored_size)
        if entry.flag & FLAG_PACKED:
            data = zlib.decompress(raw)
        else:
            data = raw
        if entry.unpacked_size and len(data) != entry.unpacked_size:
            raise ValueError(
                "size mismatch for %s: got %d expected %d"
                % (entry.name, len(data), entry.unpacked_size)
            )
        return data

    def close(self):
        try:
            self._fh.close()
        except Exception:
            pass


def match_path(name, pattern):
    """Glob match with backslash/slash and case insensitivity."""
    n = name.replace("/", "\\").lower()
    p = pattern.replace("/", "\\").lower()
    if fnmatch.fnmatchcase(n, p):
        return True
    # allow matching on the basename only ("*.pro")
    if "\\" not in p and fnmatch.fnmatchcase(n.rsplit("\\", 1)[-1], p):
        return True
    if fnmatch.fnmatchcase(n, "*/" + p):
        return True
    return False


def sanitize_rel_path(name):
    parts = [p for p in name.replace("/", "\\").split("\\") if p not in ("", ".", "..")]
    return os.path.join(*parts) if parts else ""


def guess_obj_type(pid):
    return (pid >> 24) & 0xFF


def main(argv=None):
    ap = argparse.ArgumentParser(description="Fallout 2 DAT v1 reader/extractor")
    ap.add_argument("--dat", required=True, help="path to .dat archive")
    ap.add_argument("--list", action="store_true", help="list matching entries")
    ap.add_argument("--glob", default=None, help="glob filter, eg 'proto\\\\critters\\\\*'")
    ap.add_argument("--extract", default=None, help="glob of entries to extract")
    ap.add_argument("--out", default=None, help="output directory for --extract")
    ap.add_argument("--info", action="store_true", help="print archive layout summary")
    args = ap.parse_args(argv)

    dat = DatArchive(args.dat)
    try:
        if args.info or (not args.list and not args.extract):
            print("archive      : %s" % dat.path)
            print("size         : %d bytes" % dat._size)
            print("tree_start   : %d" % dat.tree_start)
            print("entries      : %d" % len(dat.entries))
            dirs = sum(1 for e in dat.entries if e.is_dir)
            packed = sum(1 for e in dat.entries if e.flag & FLAG_PACKED)
            print("directories  : %d" % dirs)
            print("packed files : %d" % packed)
            from collections import Counter
            pre = Counter(
                e.name.replace("/", "\\").split("\\")[0].lower()
                for e in dat.entries
                if not e.is_dir
            )
            print("top prefixes : %s" % ", ".join(
                "%s(%d)" % kv for kv in pre.most_common(12)))

        if args.list:
            rows = dat.list(args.glob)
            for e in rows:
                print("%-60s %8d -> %8d @%d" % (
                    e.name, e.stored_size, e.unpacked_size, e.offset))
            print("-- %d entries" % len(rows))

        if args.extract:
            if not args.out:
                ap.error("--extract requires --out")
            rows = dat.list(args.extract)
            ok = 0
            bad = []
            for e in rows:
                rel = sanitize_rel_path(e.name)
                dest = os.path.join(args.out, rel)
                os.makedirs(os.path.dirname(dest) or args.out, exist_ok=True)
                data = dat.read(e)
                with open(dest, "wb") as f:
                    f.write(data)
                # sanity checks for proto payloads
                if e.name.lower().endswith(".pro"):
                    if len(data) % 4 != 0:
                        bad.append("%s: size %d not a multiple of 4" % (e.name, len(data)))
                    if len(data) >= 4:
                        pid = struct.unpack(">I", data[0:4])[0]
                        otype = guess_obj_type(pid)
                        if otype > 6:
                            bad.append("%s: pid 0x%08X object type %d out of range"
                                       % (e.name, pid, otype))
                ok += 1
            print("extracted %d files to %s" % (ok, args.out))
            if bad:
                print("sanity warnings (%d):" % len(bad))
                for b in bad[:20]:
                    print("  ! %s" % b)
            else:
                print("proto sanity: all extracted .pro files look valid")
    finally:
        dat.close()


if __name__ == "__main__":
    sys.exit(main())
