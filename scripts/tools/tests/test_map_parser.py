#!/usr/bin/env python3
"""Unit tests for scripts/tools/map_parser.py.

Builds a small synthetic MAP file in memory (no licensed data needed) and checks
the header, squares, scripts, object records, inventory recursion and exit grid
parsing for both byte orders, plus the format error paths.

Run from the repository root:
  python -m unittest discover -s scripts/tools/tests
"""

import os
import struct
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import map_parser  # noqa: E402

OBJ_ITEM = 0
OBJ_CRITTER = 1
OBJ_MISC = 5
EXIT_GRID_PID = 0x5000010


def _u32(endian, value):
    return struct.pack(endian + "i", value)


def _object(endian, pid, x=1, y=2, inventory=(), extras=()):
    """One object record: 18 header words, inventory block, type extras, items."""
    words = [
        1, x + y * 100, x, y, 1, 1, 0, 0,
        0x01000001, 0, 0, pid, pid, 0, 0, 0, 0, 0,
    ]
    data = b"".join(_u32(endian, w) for w in words)
    data += _u32(endian, len(inventory))  # inventory length
    data += _u32(endian, 40)  # capacity
    data += _u32(endian, 0)  # on-disk copy of the inventory pointer
    data += b"".join(_u32(endian, w) for w in extras)
    for quantity, child in inventory:
        data += _u32(endian, quantity) + child
    return data


def _critter(endian, pid, inventory=()):
    # field_0, combat[7], hp, radiation, poison
    extras = [0] + [0] * 7 + [20, 0, 0]
    return _object(endian, pid, x=3, y=4, inventory=inventory, extras=extras)


def _weapon_item(endian, pid):
    # item extra data: data.flags then weapon: ammo quantity + ammo pid
    return _object(endian, pid, extras=[0, 10, 41])


def _build_map(endian=">", version=20, flags=14, critter_count=1, objects_total=None):
    """flags=14 skips all three square grids (2|4|8)."""
    header = _u32(endian, version)
    header += b"TESTMAP.MAP".ljust(16, b"\x00")  # 16-byte name
    header += b"".join(_u32(endian, v) for v in [
        100, 0, 0,  # entering tile/elevation/rotation
        0, 0,  # local variables, script index
        flags, 0, 0,  # flags, darkness, global variables
        0, 0,  # index, last visit time
    ])
    header += b"\x00" * (44 * 4)  # field_3C: 44 int32 words
    data = header
    data += b"".join(_u32(endian, 0) for _ in range(5))  # five empty script sections
    weapon = _weapon_item(endian, 41)
    critter = _critter(endian, 0x01000011, inventory=[(1, weapon)])
    exit_obj = _object(endian, EXIT_GRID_PID, x=9, y=9, extras=[0, 7, 500, 1, 2])
    total = objects_total if objects_total is not None else (critter_count + 1)
    data += _u32(endian, total)
    data += _u32(endian, critter_count) + critter * critter_count
    data += _u32(endian, 0)
    data += _u32(endian, 1) + exit_obj
    return data


class MapParserTest(unittest.TestCase):
    def _write(self, payload):
        path = os.path.join(os.path.dirname(__file__), "_synthetic.map")
        with open(path, "wb") as handle:
            handle.write(payload)
        self.addCleanup(lambda: os.path.exists(path) and os.remove(path))
        return path

    def _parse(self, payload, item_types=None, scenery_types=None):
        return map_parser.parse_map(self._write(payload), item_types or {41: map_parser.ITEM_TYPE_WEAPON}, scenery_types or {})

    def test_big_endian_map(self):
        result = self._parse(_build_map(">"))
        self.assertEqual(result["version"] if "version" in result else result["header"]["version"], 20)
        self.assertEqual(result["object_count_declared"], 2)
        self.assertEqual(result["object_count_parsed"], 2)
        self.assertEqual(result["trailing_bytes"], 0)
        critter, exit_obj = result["objects"]
        self.assertEqual(critter["pid"], 0x01000011)
        self.assertEqual((critter["x"], critter["y"]), (3, 4))
        self.assertEqual(len(critter["inventory"]), 1)
        self.assertEqual(critter["inventory"][0]["quantity"], 1)
        self.assertEqual(critter["inventory"][0]["item"]["pid"], 41)
        self.assertEqual(critter["inventory"][0]["item"]["ammo_quantity"], 10)
        self.assertEqual(exit_obj["exit"]["map"], 7)
        self.assertEqual(exit_obj["exit"]["tile"], 500)
        self.assertEqual(exit_obj["exit"]["elevation"], 1)
        self.assertEqual(exit_obj["exit"]["rotation"], 2)

    def test_little_endian_map(self):
        result = self._parse(_build_map("<"))
        self.assertEqual(result["header"]["version"], 20)
        self.assertEqual(result["objects"][0]["pid"], 0x01000011)
        self.assertEqual(result["objects"][1]["exit"]["map"], 7)

    def test_square_grid_is_read_when_enabled(self):
        # flags=0 -> three full 100x100 square grids of int32.
        endian = ">"
        payload = _build_map(endian, flags=0, critter_count=0)
        squares = b"".join(_u32(endian, i) for i in range(3 * 10000))
        # Insert the squares right after the 236-byte header.
        payload = payload[:236] + squares + payload[236:]
        result = self._parse(payload)
        self.assertEqual(result["elevations_with_squares"], [0, 1, 2])
        self.assertEqual(len(result["objects"]), 1)

    def test_bad_version_raises(self):
        with self.assertRaises(map_parser.MapFormatError):
            self._parse(_build_map(">", version=7))

    def test_truncated_file_raises(self):
        payload = _build_map(">")[:100]
        with self.assertRaises(map_parser.MapFormatError):
            self._parse(payload)

    def test_negative_object_count_raises(self):
        with self.assertRaises(map_parser.MapFormatError):
            self._parse(_build_map(">", objects_total=-1))

    def test_bad_inventory_length_raises(self):
        endian = ">"
        payload = bytearray(_build_map(endian))
        # Inventory length lives 18 words after the critter header start:
        # header(236) + scripts(20) + total(4) + elev count(4) + 18*4.
        offset = 236 + 20 + 4 + 4 + 18 * 4
        payload[offset:offset + 4] = _u32(endian, -5)
        with self.assertRaises(map_parser.MapFormatError):
            self._parse(bytes(payload))


if __name__ == "__main__":
    unittest.main()
