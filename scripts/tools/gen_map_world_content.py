#!/usr/bin/env python3
"""Build licensed_data/generated/map_world_content.json from a retail DAT archive.

The MAP parser (scripts/tools/map_parser.py) reads each maps\\*.MAP entry of
master.dat and this tool keeps only the content a playable location needs:

  critters : every top-level critter (pid type 1) with its square position,
             elevation and carried inventory [{pid, quantity}]
  items    : every top-level item (pid type 0) lying on the ground
  exits    : exit grid objects (pid 0x5000010-0x5000017) with their
             destination map, tile, elevation and rotation

Map names are the lower-cased file stem (maps\\DENBUS1.MAP -> "denbus1"),
the same ids licensed_data/generated/locations.json uses in its "maps" lists.

The licensed installation is only read; the generated file is gitignored.

Usage:
  python scripts/tools/gen_map_world_content.py \
      --dat "C:\\Code\\REA_FALLOUT\\Fallout2\\master.dat" \
      --out licensed_data/generated/map_world_content.json
"""

import argparse
import base64
import gzip
import json
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import dat_extract  # noqa: E402  (same directory)
import map_parser  # noqa: E402

MAP_GLOB = "maps"
OBJ_TYPE_ITEM = 0
OBJ_TYPE_CRITTER = 1
OBJ_TYPE_SCENERY = 2
OBJ_TYPE_WALL = 3
# map_defs.h HEX_GRID_WIDTH: MAP object `tile` values run over the 200x200 hex grid.
HEX_GRID_WIDTH = 200

DEFAULT_OUT = os.path.join("licensed_data", "generated", "map_world_content.json")
DEFAULT_PROTO_TYPES = os.path.join("licensed_data", "generated", "map_proto_types.json")
DEFAULT_ITEM_IDS = os.path.join("licensed_data", "generated", "items.json")


def map_stem(name):
    """maps\\DENBUS1.MAP -> denbus1."""
    base = name.replace("\\", "/").rsplit("/", 1)[-1]
    if base.lower().endswith(".map"):
        base = base[:-4]
    return base.lower()


def inventory_pids(obj, item_messages=None, item_ids=None, item_types=None):
    item_messages = item_messages or {}
    item_types = item_types or {}
    items = []
    for entry in obj.get("inventory", []):
        child = entry.get("item", {})
        pid = int(child.get("pid", 0))
        if pid == 0:
            continue
        item = {"pid": pid, "quantity": int(entry.get("quantity", 1))}
        msg_id = int(item_messages.get(pid, 0))
        if msg_id:
            item["msg_id"] = msg_id
            item_id = "item_msg_%d" % msg_id
            if item_ids is None or item_id in item_ids:
                item["item_id"] = item_id
        if pid in item_types:
            item["type"] = int(item_types[pid])
        items.append(item)
    return items


def wall_runs(walls):
    """Merge wall hexes into horizontal runs per elevation and row."""
    by_row = {}
    for wall in walls:
        by_row.setdefault((wall["elevation"], wall["y"]), []).append(wall["x"])
    runs = []
    for (elevation, y), xs in sorted(by_row.items()):
        xs.sort()
        start = prev = xs[0]
        for x in xs[1:]:
            if x == prev + 1:
                prev = x
                continue
            runs.append({"elevation": elevation, "y": y, "x0": start, "x1": prev})
            start = prev = x
        runs.append({"elevation": elevation, "y": y, "x0": start, "x1": prev})
    return runs


def content_from_map(result, item_messages=None, item_ids=None, item_types=None, map_indexes=None, map_stem_name=""):
    item_messages = item_messages or {}
    map_indexes = map_indexes or {}
    critters = []
    items = []
    exits = []
    walls = []
    for obj in result.get("objects", []):
        pid_type = int(obj.get("pid", 0)) >> 24
        # MAP object x/y are pixel offsets inside the hex tile; the position is
        # the hex tile index (tile_y * HEX_GRID_WIDTH + tile_x).
        tile = int(obj.get("tile", -1))
        if tile >= 0:
            hex_x = tile % HEX_GRID_WIDTH
            hex_y = tile // HEX_GRID_WIDTH
        else:
            hex_x = int(obj.get("x", 0))
            hex_y = int(obj.get("y", 0))
        entry = {
            "id": int(obj.get("id", 0)),
            "pid": int(obj.get("pid", 0)),
            "x": hex_x,
            "y": hex_y,
            "elevation": int(obj.get("file_elevation", 0)),
            "rotation": int(obj.get("rotation", 0)),
        }
        if pid_type == OBJ_TYPE_WALL:
            walls.append({"x": hex_x, "y": hex_y, "elevation": entry["elevation"]})
        elif pid_type == OBJ_TYPE_CRITTER:
            entry["inventory"] = inventory_pids(obj, item_messages, item_ids, item_types)
            critters.append(entry)
        elif pid_type == OBJ_TYPE_ITEM:
            entry["quantity"] = 1
            msg_id = int(item_messages.get(entry["pid"], 0))
            if msg_id:
                entry["msg_id"] = msg_id
                item_id = "item_msg_%d" % msg_id
                if item_ids is None or item_id in item_ids:
                    entry["item_id"] = item_id
            items.append(entry)
        elif pid_type == OBJ_TYPE_SCENERY and (
            "destination_map" in obj or "destination_built_tile" in obj
        ):
            # Stairs/ladders: same destination fields as the MAP exit grids.
            destination_index = int(obj.get("destination_map", -1))
            destination_stem = map_indexes.get(destination_index, "")
            if not destination_stem and destination_index < 0:
                # Version 19 ladders only store the destination tile - same map.
                destination_stem = map_stem_name
            entry.update({
                "kind": "stairs",
                "destination_map": destination_index,
                "destination_tile": int(obj.get("destination_built_tile", 0)),
            })
            if destination_stem:
                entry["destination_stem"] = destination_stem
            exits.append(entry)
        elif "exit" in obj:
            exit_data = obj["exit"]
            destination_index = int(exit_data.get("map", -1))
            entry.update({
                "destination_map": destination_index,
                "destination_tile": int(exit_data.get("tile", 0)),
                "destination_elevation": int(exit_data.get("elevation", 0)),
                "destination_rotation": int(exit_data.get("rotation", 0)),
            })
            destination_stem = map_indexes.get(destination_index, "")
            if destination_stem:
                entry["destination_stem"] = destination_stem
            exits.append(entry)
    return {"critters": critters, "items": items, "exits": exits, "walls": wall_runs(walls),
            "tiles": encode_squares(result.get("squares", {}))}


## Floor tiles of a map: per elevation the 200x200 hex tile ids, packed as
## big-endian uint16, gzip-compressed and base64-encoded (JSON friendly).
## Gzip because Godot only decompresses gzip/deflate/zstd, not zlib wrappers.
def encode_squares(squares):
    encoded = {}
    for elevation, tiles in sorted((squares or {}).items()):
        if not tiles:
            continue
        raw = struct.pack(">%dH" % len(tiles), *[int(t) & 0xFFFF for t in tiles])
        encoded[str(int(elevation))] = base64.b64encode(gzip.compress(raw, 9)).decode("ascii")
    return encoded


def main(argv=None):
    parser = argparse.ArgumentParser(description="Generate map_world_content.json from a Fallout 2 DAT archive")
    parser.add_argument("--dat", default=r"C:\Code\REA_FALLOUT\Fallout2\master.dat", help="path to master.dat")
    parser.add_argument("--proto-types", default=DEFAULT_PROTO_TYPES, help="path to map_proto_types.json")
    parser.add_argument("--item-ids", default=DEFAULT_ITEM_IDS, help="path to items.json (validates item_msg_<msg> ids)")
    parser.add_argument("--out", default=DEFAULT_OUT, help="output JSON path")
    parser.add_argument("--quiet", action="store_true")
    args = parser.parse_args(argv)

    item_types, scenery_types = map_parser.load_proto_types(args.proto_types)
    item_messages = map_parser.load_proto_messages(args.proto_types)
    item_ids = None
    if os.path.exists(args.item_ids):
        with open(args.item_ids, "r", encoding="utf-8") as handle:
            item_ids = {str(entry.get("id", "")) for entry in json.load(handle)}
        item_ids.discard("")

    dat = dat_extract.DatArchive(args.dat)
    tmp_path = os.path.join(os.path.dirname(os.path.abspath(args.out)) or ".", ".map_world_content.tmp")
    os.makedirs(os.path.dirname(os.path.abspath(args.out)) or ".", exist_ok=True)
    maps = {}
    parsed = []
    try:
        for entry in dat.list():
            if entry.is_dir or not entry.name.lower().endswith(".map"):
                continue
            if not entry.name.lower().startswith(MAP_GLOB + "\\"):
                continue
            with open(tmp_path, "wb") as handle:
                handle.write(dat.read(entry))
            try:
                result = map_parser.parse_map(tmp_path, item_types, scenery_types, with_squares=True)
            except map_parser.MapFormatError as exc:
                print("skip %s: %s" % (entry.name, exc), file=sys.stderr)
                continue
            parsed.append((map_stem(entry.name), result))
    finally:
        dat.close()
        if os.path.exists(tmp_path):
            os.remove(tmp_path)

    map_indexes = {}
    for stem, result in parsed:
        index = int(result.get("header", {}).get("index", -1))
        if index >= 0:
            map_indexes.setdefault(index, stem)
    for stem, result in parsed:
        content = content_from_map(result, item_messages, item_ids, item_types, map_indexes, stem)
        header = result.get("header", {})
        content["entering"] = {
            "tile": int(header.get("entering_tile", 0)),
            "elevation": int(header.get("entering_elevation", 0)),
            "rotation": int(header.get("entering_rotation", 0)),
        }
        maps[stem] = content

    payload = {"source": os.path.basename(args.dat), "maps": maps}
    with open(args.out, "w", encoding="utf-8") as handle:
        json.dump(payload, handle, separators=(",", ":"), sort_keys=True)
        handle.write("\n")

    if not args.quiet:
        critters = sum(len(m["critters"]) for m in maps.values())
        items = sum(len(m["items"]) for m in maps.values())
        exits = sum(len(m["exits"]) for m in maps.values())
        walls = sum(len(m.get("walls", [])) for m in maps.values())
        print("maps     : %d" % len(maps))
        print("critters : %d" % critters)
        print("items    : %d" % items)
        print("exits    : %d" % exits)
        print("walls    : %d" % walls)
        print("written  : %s" % args.out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
