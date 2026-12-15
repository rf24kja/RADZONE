#!/usr/bin/env python3
"""Fallout 2 MAP file parser (stdlib only).

Reads a .map file - the container Fallout 2 uses for every location - and
returns the placed objects (critters, items, scenery, exit grids) with their
inventory and the script entries attached to them. The game uses it to spawn
real map content instead of procedural placeholders.

Layout verified against the open reimplementation (fallout2-ce):

  src/map.cc      mapHeaderRead, _square_load, mapLoad
  src/scripts.cc  scriptLoadAll, scriptListExtentRead, scriptRead
  src/object.cc   objectLoadAllInternal, objectRead, _obj_load_obj
  src/proto.cc    objectDataWrite (record layout), objectCritterCombatDataRead
  src/proto.h     isExitGridPid

File layout (all words are 32-bit integers):

  header          240 bytes:
                  version, name[16 bytes], entering_tile, entering_elevation,
                  entering_rotation, local_vars_count, script_index, flags,
                  darkness, global_vars_count, index, last_visit_time,
                  field_3c[44]
                  version 19 and 20 are accepted
  global vars     global_vars_count words
  local vars      local_vars_count words
  squares         per elevation 0..2: skipped entirely when
                  (flags & (2, 4, 8)[elevation]) != 0, otherwise
                  200*200 words of tile data
  scripts         5 sections (system, spatial, timed, item, critter), each:
                  count; if count != 0: ceil(count/16) extents, every extent
                  holds 16 script entries followed by length and next
  objects         total count, then per elevation: count and that many object
                  records. A record is 18 words (id, tile, x, y, sx, sy,
                  frame, rotation, fid, flags, elevation, pid, cid,
                  light_distance, light_intensity, outline, sid, script_index)
                  followed by inventory length/capacity/0, then type-specific
                  data, then each inventory item as quantity + nested record.

Integer endianness is detected from the header version word: loose patch maps
are little-endian, maps stored inside a v1 DAT archive are big-endian.

Usage:
  python scripts/tools/map_parser.py --map <path.map> [--elevation N] [--json out.json]
"""

import argparse
import json
import os
import struct
import sys

MAP_ELEVATION_FLAGS = (2, 4, 8)
MAP_ELEVATION_COUNT = 3
# map_defs.h: SQUARE_GRID_WIDTH/HEIGHT are 100x100 (the 200x200 grid is the hex grid).
SQUARE_GRID_SIZE = 100 * 100
MAP_VERSIONS = (19, 20)
HEADER_FIELD_3C_COUNT = 44
NAME_LENGTH = 16

SCRIPT_TYPE_COUNT = 5
SCRIPT_TYPE_SPATIAL = 1
SCRIPT_TYPE_TIMED = 2
SCRIPT_LIST_EXTENT_SIZE = 16

OBJ_TYPE_ITEM = 0
OBJ_TYPE_CRITTER = 1
OBJ_TYPE_SCENERY = 2
OBJ_TYPE_MISC = 5

ITEM_TYPE_WEAPON = 3
ITEM_TYPE_AMMO = 4
ITEM_TYPE_MISC = 5
ITEM_TYPE_KEY = 6

SCENERY_TYPE_DOOR = 0
SCENERY_TYPE_STAIRS = 1
SCENERY_TYPE_ELEVATOR = 2
SCENERY_TYPE_LADDER_UP = 3
SCENERY_TYPE_LADDER_DOWN = 4

FIRST_EXIT_GRID_PID = 0x5000010
LAST_EXIT_GRID_PID = 0x5000017

# A sanity bound so a corrupt stream fails loudly instead of looping.
MAX_INVENTORY_LENGTH = 10000

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DEFAULT_PROTO_TYPES = os.path.join("licensed_data", "generated", "map_proto_types.json")


class MapFormatError(Exception):
    """Raised when a map file does not follow the documented layout."""


class MapReader(object):
    def __init__(self, data, endian="<"):
        self._data = data
        self._pos = 0
        self._endian = endian
        # Set from the header once it is parsed; some object fields (ladder
        # destinations) changed layout between map versions 19 and 20.
        self.version = 20

    @property
    def endian(self):
        return self._endian

    @property
    def offset(self):
        return self._pos

    def remaining(self):
        return len(self._data) - self._pos

    def skip(self, byte_count):
        if self._pos + byte_count > len(self._data):
            raise MapFormatError("cannot skip %d bytes at offset %d" % (byte_count, self._pos))
        self._pos += byte_count

    def read_int(self):
        if self._pos + 4 > len(self._data):
            raise MapFormatError("unexpected end of map at offset %d" % self._pos)
        value = struct.unpack_from(self._endian + "i", self._data, self._pos)[0]
        self._pos += 4
        return value

    def read_raw(self, count):
        if self._pos + count > len(self._data):
            raise MapFormatError("unexpected end of map at offset %d" % self._pos)
        chunk = self._data[self._pos:self._pos + count]
        self._pos += count
        return chunk


def detect_endian(data):
    if len(data) < 4:
        raise MapFormatError("map file is shorter than its version word")
    candidates = (
        ("<", struct.unpack_from("<i", data, 0)[0]),
        (">", struct.unpack_from(">i", data, 0)[0]),
    )
    for endian, version in candidates:
        if version in MAP_VERSIONS:
            return endian
    raise MapFormatError(
        "unrecognised map version (little-endian %d / big-endian %d)"
        % (candidates[0][1], candidates[1][1])
    )


def _read_header(reader):
    header = {}
    header["version"] = reader.read_int()
    raw_name = reader.read_raw(NAME_LENGTH)
    header["name"] = raw_name.split(b"\0")[0].decode("ascii", "replace")
    header["entering_tile"] = reader.read_int()
    header["entering_elevation"] = reader.read_int()
    header["entering_rotation"] = reader.read_int()
    header["local_vars_count"] = reader.read_int()
    header["script_index"] = reader.read_int()
    header["flags"] = reader.read_int()
    header["darkness"] = reader.read_int()
    header["global_vars_count"] = reader.read_int()
    header["index"] = reader.read_int()
    header["last_visit_time"] = reader.read_int()
    header["field_3c"] = [reader.read_int() for _ in range(HEADER_FIELD_3C_COUNT)]
    return header


def _read_script(reader, section_type):
    script = {"section": section_type}
    script["sid"] = reader.read_int()
    script["field_4"] = reader.read_int()
    sid_type = script["sid"] >> 24
    if sid_type == SCRIPT_TYPE_SPATIAL:
        script["built_tile"] = reader.read_int()
        script["radius"] = reader.read_int()
    elif sid_type == SCRIPT_TYPE_TIMED:
        script["time"] = reader.read_int()
    script["flags"] = reader.read_int()
    script["index"] = reader.read_int()
    script["prg"] = reader.read_int()
    script["owner_id"] = reader.read_int()
    script["local_vars_offset"] = reader.read_int()
    script["local_vars_count"] = reader.read_int()
    script["return_value"] = reader.read_int()
    script["action"] = reader.read_int()
    script["fixed_param"] = reader.read_int()
    script["action_being_used"] = reader.read_int()
    script["script_overrides"] = reader.read_int()
    script["field_48"] = reader.read_int()
    script["how_much"] = reader.read_int()
    script["field_50"] = reader.read_int()
    return script


def _parse_scripts(reader):
    scripts = []
    for section_type in range(SCRIPT_TYPE_COUNT):
        count = reader.read_int()
        if count <= 0:
            continue
        extent_count = (count + SCRIPT_LIST_EXTENT_SIZE - 1) // SCRIPT_LIST_EXTENT_SIZE
        for _ in range(extent_count):
            for _ in range(SCRIPT_LIST_EXTENT_SIZE):
                scripts.append(_read_script(reader, section_type))
            reader.read_int()  # extent length
            reader.read_int()  # next extent
    return scripts


def _read_item_data(reader, obj, item_types):
    proto_id = obj["pid"] & 0xFFFFFF
    item_type = item_types.get(proto_id)
    if item_type is None:
        raise MapFormatError("no item proto type for pid 0x%08x (offset %d)" % (obj["pid"], reader.offset))
    if item_type == ITEM_TYPE_WEAPON:
        obj["ammo_quantity"] = reader.read_int()
        obj["ammo_type_pid"] = reader.read_int()
    elif item_type == ITEM_TYPE_AMMO:
        obj["ammo_quantity"] = reader.read_int()
    elif item_type == ITEM_TYPE_MISC:
        obj["charges"] = reader.read_int()
    elif item_type == ITEM_TYPE_KEY:
        obj["key_code"] = reader.read_int()


def _read_scenery_data(reader, obj, scenery_types):
    proto_id = obj["pid"] & 0xFFFFFF
    scenery_type = scenery_types.get(proto_id)
    if scenery_type is None:
        raise MapFormatError("no scenery proto type for pid 0x%08x (offset %d)" % (obj["pid"], reader.offset))
    if scenery_type == SCENERY_TYPE_DOOR:
        obj["open_flags"] = reader.read_int()
    elif scenery_type == SCENERY_TYPE_STAIRS:
        obj["destination_built_tile"] = reader.read_int()
        obj["destination_map"] = reader.read_int()
    elif scenery_type == SCENERY_TYPE_ELEVATOR:
        obj["elevator_type"] = reader.read_int()
        obj["elevator_level"] = reader.read_int()
    elif scenery_type in (SCENERY_TYPE_LADDER_UP, SCENERY_TYPE_LADDER_DOWN):
        if reader.version >= 20:
            obj["destination_map"] = reader.read_int()
            obj["destination_built_tile"] = reader.read_int()
        else:
            obj["destination_built_tile"] = reader.read_int()


def _read_object(reader, item_types, scenery_types):
    obj = {}
    for key in ("id", "tile", "x", "y", "sx", "sy", "frame", "rotation", "fid", "flags"):
        obj[key] = reader.read_int()
    obj["elevation"] = reader.read_int()
    obj["pid"] = reader.read_int()
    obj["cid"] = reader.read_int()
    obj["light_distance"] = reader.read_int()
    obj["light_intensity"] = reader.read_int()
    obj["outline"] = reader.read_int()
    obj["sid"] = reader.read_int()
    obj["script_index"] = reader.read_int()

    inventory_length = reader.read_int()
    obj["inventory_capacity"] = reader.read_int()
    reader.read_int()  # on-disk copy of the inventory pointer - meaningless
    if not 0 <= inventory_length <= MAX_INVENTORY_LENGTH:
        raise MapFormatError(
            "implausible inventory length %d for object %d (offset %d)"
            % (inventory_length, obj["id"], reader.offset)
        )

    pid_type = obj["pid"] >> 24
    if pid_type == OBJ_TYPE_CRITTER:
        obj["data_flags"] = reader.read_int()
        obj["combat"] = {
            "damage_last_turn": reader.read_int(),
            "maneuver": reader.read_int(),
            "ap": reader.read_int(),
            "results": reader.read_int(),
            "ai_packet": reader.read_int(),
            "team": reader.read_int(),
            "who_hit_me_cid": reader.read_int(),
        }
        obj["hp"] = reader.read_int()
        obj["radiation"] = reader.read_int()
        obj["poison"] = reader.read_int()
    else:
        obj["data_flags"] = reader.read_int()
        if pid_type == OBJ_TYPE_ITEM:
            _read_item_data(reader, obj, item_types)
        elif pid_type == OBJ_TYPE_SCENERY:
            _read_scenery_data(reader, obj, scenery_types)
        elif pid_type == OBJ_TYPE_MISC and FIRST_EXIT_GRID_PID <= obj["pid"] <= LAST_EXIT_GRID_PID:
            obj["exit"] = {
                "map": reader.read_int(),
                "tile": reader.read_int(),
                "elevation": reader.read_int(),
                "rotation": reader.read_int(),
            }

    obj["inventory"] = []
    for _ in range(inventory_length):
        quantity = reader.read_int()
        child = _read_object(reader, item_types, scenery_types)
        obj["inventory"].append({"quantity": quantity, "item": child})

    return obj


def _parse_objects(reader, item_types, scenery_types):
    declared_total = reader.read_int()
    if declared_total < 0:
        raise MapFormatError("negative object total %d" % declared_total)
    objects = []
    for elevation in range(MAP_ELEVATION_COUNT):
        count = reader.read_int()
        if count < 0:
            raise MapFormatError("negative object count %d for elevation %d" % (count, elevation))
        for _ in range(count):
            obj = _read_object(reader, item_types, scenery_types)
            obj["file_elevation"] = elevation
            objects.append(obj)
    return declared_total, objects


def parse_map(path, item_types=None, scenery_types=None, with_squares=False):
    """Parse one .map file and return a JSON-friendly dict."""
    with open(path, "rb") as handle:
        data = handle.read()
    return parse_map_bytes(data, item_types, scenery_types, os.path.abspath(path), with_squares)


def parse_map_bytes(data, item_types=None, scenery_types=None, source="<memory>", with_squares=False):
    """Parse MAP file bytes and return a JSON-friendly dict."""
    reader = MapReader(data, detect_endian(data))
    header = _read_header(reader)
    if header["version"] not in MAP_VERSIONS:
        raise MapFormatError("unsupported map version %d" % header["version"])
    reader.version = header["version"]

    global_vars = [reader.read_int() for _ in range(max(0, header["global_vars_count"]))]
    local_vars = [reader.read_int() for _ in range(max(0, header["local_vars_count"]))]

    elevations_with_squares = []
    squares = {}
    for elevation in range(MAP_ELEVATION_COUNT):
        if header["flags"] & MAP_ELEVATION_FLAGS[elevation]:
            continue
        elevations_with_squares.append(elevation)
        if with_squares:
            squares[elevation] = [reader.read_int() for _ in range(SQUARE_GRID_SIZE)]
        else:
            reader.skip(SQUARE_GRID_SIZE * 4)

    scripts = _parse_scripts(reader)
    declared_total, objects = _parse_objects(reader, item_types or {}, scenery_types or {})

    return {
        "path": source,
        "endian": "little" if reader.endian == "<" else "big",
        "header": header,
        "global_vars": global_vars,
        "local_vars": local_vars,
        "elevations_with_squares": elevations_with_squares,
        "squares": squares,
        "scripts": scripts,
        "object_count_declared": declared_total,
        "object_count_parsed": len(objects),
        "trailing_bytes": reader.remaining(),
        "objects": objects,
    }


def load_proto_types(path):
    """Load {proto_id: type} tables written by gen_map_proto_types.py."""
    with open(path, "r", encoding="utf-8") as handle:
        payload = json.load(handle)
    items = {int(pid): kind for pid, kind in payload.get("items", {}).items()}
    scenery = {int(pid): kind for pid, kind in payload.get("scenery", {}).items()}
    return items, scenery


def load_proto_messages(path):
    """Load {item_proto_id: messageId} written by gen_map_proto_types.py."""
    with open(path, "r", encoding="utf-8") as handle:
        payload = json.load(handle)
    return {int(pid): msg for pid, msg in payload.get("item_messages", {}).items()}


def _summarise(result):
    counts = {}
    for obj in result["objects"]:
        pid_type = obj["pid"] >> 24
        counts[pid_type] = counts.get(pid_type, 0) + 1
    lines = [
        "map          : %s" % result["header"]["name"],
        "version      : %d (%s endian)" % (result["header"]["version"], result["endian"]),
        "objects      : %d declared, %d parsed" % (result["object_count_declared"], result["object_count_parsed"]),
        "by pid type  : %s" % ", ".join(
            "%d:%d" % (kind, counts[kind]) for kind in sorted(counts)
        ),
        "scripts      : %d" % len(result["scripts"]),
        "trailing     : %d bytes" % result["trailing_bytes"],
    ]
    return "\n".join(lines)


def main(argv=None):
    parser = argparse.ArgumentParser(description="Parse a Fallout 2 MAP file")
    parser.add_argument("--map", required=True, help="path to the .map file")
    parser.add_argument("--proto-types", default=None, help="proto id -> type table (default: licensed_data/generated/map_proto_types.json)")
    parser.add_argument("--elevation", type=int, default=None, help="only report objects on this elevation")
    parser.add_argument("--json", default=None, help="write the parsed map as JSON to this path")
    parser.add_argument("--quiet", action="store_true")
    args = parser.parse_args(argv)

    proto_types_path = args.proto_types or os.path.join(PROJECT_ROOT, DEFAULT_PROTO_TYPES)
    item_types, scenery_types = load_proto_types(proto_types_path)

    result = parse_map(args.map, item_types, scenery_types)
    if args.elevation is not None:
        result["objects"] = [obj for obj in result["objects"] if obj["elevation"] == args.elevation]

    if not args.quiet:
        print(_summarise(result))

    if args.json:
        out_dir = os.path.dirname(os.path.abspath(args.json))
        os.makedirs(out_dir, exist_ok=True)
        with open(args.json, "w", encoding="utf-8") as handle:
            json.dump(result, handle, indent=1, sort_keys=True)
            handle.write("\n")
        if not args.quiet:
            print("written      : %s" % args.json)

    return 0


if __name__ == "__main__":
    sys.exit(main())
