#!/usr/bin/env python3
"""Build licensed_data/generated/map_proto_types.json from a retail DAT archive.

The MAP object stream stores type-specific fields for items and scenery, so a
MAP reader must know each prototype's item/scenery type before it can skip the
right number of integers. This tool pulls every proto\\items\\*.pro and
proto\\scenery\\*.pro out of master.dat (read only - the licensed installation
is never modified) and records {proto_id: type}.

Proto layout (fallout2-ce src/proto.cc, protoRead; big-endian u32 words,
same encoding proto_parser.py documents; src/proto_types.h ItemProto and
SceneryProto both put `type` after pid/messageId/fid/lightDistance/
lightIntensity/flags/extendedFlags/sid):
  items   : pid @0x00 ... type @0x20
  scenery : pid @0x00 ... type @0x20

Usage:
  python scripts/tools/gen_map_proto_types.py \
      --dat "C:\\Code\\REA_FALLOUT\\Fallout2\\master.dat" \
      --out licensed_data/generated/map_proto_types.json
"""

import argparse
import json
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import dat_extract  # noqa: E402  (same directory)

ITEM_PROTO_GLOB = "proto\\items\\*"
SCENERY_PROTO_GLOB = "proto\\scenery\\*"
ITEM_TYPE_OFFSET = 0x20
SCENERY_TYPE_OFFSET = 0x20
## messageId: the display-name id the engine uses (item_id * 100).
MSG_ID_OFFSET = 0x04
DEFAULT_OUT = os.path.join("licensed_data", "generated", "map_proto_types.json")


def collect_types(dat, pattern, type_offset):
    """proto_id -> type for every .pro matching pattern."""
    result = {}
    for entry in dat.list(pattern):
        if entry.is_dir or not entry.name.lower().endswith(".pro"):
            continue
        data = dat.read(entry)
        if len(data) < type_offset + 4:
            continue
        pid = struct.unpack_from(">i", data, 0)[0]
        proto_type = struct.unpack_from(">i", data, type_offset)[0]
        result[pid & 0xFFFFFF] = proto_type
    return result


def collect_msg_ids(dat, pattern, msg_offset):
    """proto_id -> messageId for every .pro matching pattern."""
    result = {}
    for entry in dat.list(pattern):
        if entry.is_dir or not entry.name.lower().endswith(".pro"):
            continue
        data = dat.read(entry)
        if len(data) < msg_offset + 4:
            continue
        pid = struct.unpack_from(">i", data, 0)[0]
        result[pid & 0xFFFFFF] = struct.unpack_from(">i", data, msg_offset)[0]
    return result


def main(argv=None):
    parser = argparse.ArgumentParser(description="Generate map_proto_types.json from a Fallout 2 DAT archive")
    parser.add_argument("--dat", default=r"C:\Code\REA_FALLOUT\Fallout2\master.dat", help="path to master.dat")
    parser.add_argument("--out", default=DEFAULT_OUT, help="output JSON path")
    parser.add_argument("--quiet", action="store_true")
    args = parser.parse_args(argv)

    dat = dat_extract.DatArchive(args.dat)
    try:
        items = collect_types(dat, ITEM_PROTO_GLOB, ITEM_TYPE_OFFSET)
        scenery = collect_types(dat, SCENERY_PROTO_GLOB, SCENERY_TYPE_OFFSET)
        item_messages = collect_msg_ids(dat, ITEM_PROTO_GLOB, MSG_ID_OFFSET)
    finally:
        dat.close()

    if not items and not scenery:
        print("no proto types found in %s" % args.dat, file=sys.stderr)
        return 1

    payload = {
        "source": os.path.basename(args.dat),
        "items": {str(pid): kind for pid, kind in sorted(items.items())},
        "scenery": {str(pid): kind for pid, kind in sorted(scenery.items())},
        "item_messages": {str(pid): msg for pid, msg in sorted(item_messages.items())},
    }
    out_dir = os.path.dirname(os.path.abspath(args.out))
    os.makedirs(out_dir, exist_ok=True)
    with open(args.out, "w", encoding="utf-8") as handle:
        json.dump(payload, handle, indent=1, sort_keys=True)
        handle.write("\n")

    if not args.quiet:
        print("item protos : %d" % len(items))
        print("scenery protos: %d" % len(scenery))
        print("written     : %s" % args.out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
