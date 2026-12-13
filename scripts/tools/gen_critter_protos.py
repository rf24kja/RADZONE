#!/usr/bin/env python3
"""Build licensed_data/generated/critter_protos.json from a retail DAT archive.

Pulls every proto\\critters\\*.pro file out of master.dat / critter.dat (read
only - the licensed installation is never modified), parses it with
proto_parser.py, joins display names from licensed_data/generated/critters.json
(msg_id -> name) and writes a single JSON document that the Godot game treats as
strictly optional runtime data.

Usage:
  python scripts/tools/gen_critter_protos.py \
      --dat "C:\\Code\\REA_FALLOUT\\Fallout2\\master.dat" \
      --dat "C:\\Code\\REA_FALLOUT\\Fallout2\\critter.dat" \
      --out licensed_data/generated/critter_protos.json

Nothing is written when no archive yields protos: the game keeps its built-in
fallback stats in that case.
"""

import argparse
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import dat_extract  # noqa: E402  (same directory)
import proto_parser  # noqa: E402

PROTO_GLOB = "proto\\critters\\*"
DEFAULT_OUT = os.path.join("licensed_data", "generated", "critter_protos.json")
DEFAULT_CRITTERS_JSON = os.path.join("licensed_data", "generated", "critters.json")


def load_names(path):
    """msg_id -> display name from the generated critters.json (optional)."""
    if not path or not os.path.exists(path):
        return {}
    try:
        with open(path, "r", encoding="utf-8") as handle:
            payload = json.load(handle)
    except (OSError, ValueError) as exc:
        print("warning: cannot read %s (%s)" % (path, exc))
        return {}
    records = payload
    if isinstance(payload, dict):
        for key in ("critters", "records", "data", "items"):
            if isinstance(payload.get(key), list):
                records = payload[key]
                break
    names = {}
    if isinstance(records, list):
        for record in records:
            if not isinstance(record, dict):
                continue
            msg_id = record.get("msg_id")
            if msg_id is None:
                continue
            name = record.get("name") or record.get("display_name") or ""
            if name:
                names[int(msg_id)] = name
    return names


def collect(dat_paths, names, mismatch_tally):
    protos = {}
    sources = []
    errors = []
    for dat_path in dat_paths:
        if not os.path.exists(dat_path):
            print("skip (missing): %s" % dat_path)
            continue
        archive = dat_extract.DatArchive(dat_path)
        try:
            archive._load_tree()
            entries = archive.list(PROTO_GLOB)
            if not entries:
                print("%s: no %s entries" % (os.path.basename(dat_path), PROTO_GLOB))
                continue
            print("%s: %d proto entries" % (os.path.basename(dat_path), len(entries)))
            for entry in entries:
                if not entry.name.lower().endswith(".pro"):
                    # proto\critters\ also ships critters.lst (the index the
                    # engine itself uses); it is not a prototype.
                    continue
                data = archive.read(entry)
                if data is None:
                    errors.append("%s: cannot read %s" % (os.path.basename(dat_path), entry.name))
                    continue
                try:
                    proto = proto_parser.parse_critter_proto(data, entry.name)
                except proto_parser.ProtoError as exc:
                    errors.append("%s: %s" % (entry.name, exc))
                    continue
                proto_parser.tally_mismatches(mismatch_tally, proto_parser.validate_proto(proto))
                proto["name"] = names.get(proto["msg_id"], "")
                protos[proto["pid"]] = proto
            if os.path.basename(dat_path) not in sources:
                sources.append(os.path.basename(dat_path))
        finally:
            archive.close()
    return protos, sources, errors


def build_document(protos, sources, errors, mismatch_tally):
    records = []
    for pid in sorted(protos):
        proto = protos[pid]
        records.append({
            "pid": proto["pid"],
            "pid_hex": proto["pid_hex"],
            "id": proto["critter_id"],
            "msg_id": proto["msg_id"],
            "name": proto["name"],
            "special": proto["special"],
            "hp": proto["hp"],
            "ap": proto["ap"],
            "ac": proto["ac"],
            "skills": proto["skills"],
            "skills_total": proto["skills_total"],
            "skills_by_name": proto["skills_by_name"],
            "carry_weight": proto["carry_weight"],
            "sequence": proto["sequence"],
            "healing_rate": proto["healing_rate"],
            "critical_chance": proto["critical_chance"],
            "melee_damage": proto["melee_damage"],
            "ai_packet": proto["ai_packet"],
            "team": proto["team"],
            "flags": proto["flags"],
            "extended_flags": proto["extended_flags"],
            "fid": proto["fid"],
            "body_type": proto["body_type"],
            "experience": proto["experience"],
            "kill_type": proto["kill_type"],
            "damage_type": proto["damage_type"],
            "has_damage_type": proto["has_damage_type"],
            "proto_size": proto["size"],
        })
    return {
        "source": sources[0] if sources else "",
        "sources": sources,
        "count": len(records),
        "generated_by": "scripts/tools/gen_critter_protos.py",
        "generator_version": 1,
        "mismatches": mismatch_tally,
        "errors": errors,
        "layout": proto_parser.describe_layout(),
        "protos": records,
    }


def main(argv=None):
    parser = argparse.ArgumentParser(description="Generate critter_protos.json from Fallout 2 DAT archives")
    parser.add_argument("--dat", action="append", default=[], help="path to master.dat / critter.dat (repeatable)")
    parser.add_argument("--out", default=DEFAULT_OUT, help="output JSON path")
    parser.add_argument("--critters-json", default=DEFAULT_CRITTERS_JSON, help="msg_id -> name source")
    parser.add_argument("--quiet", action="store_true")
    args = parser.parse_args(argv)

    dat_paths = args.dat or [
        r"C:\Code\REA_FALLOUT\Fallout2\master.dat",
        r"C:\Code\REA_FALLOUT\Fallout2\critter.dat",
    ]
    names = load_names(args.critters_json)
    if not args.quiet:
        print("names known: %d" % len(names))

    mismatch_tally = proto_parser.new_mismatch_tally()
    protos, sources, errors = collect(dat_paths, names, mismatch_tally)
    document = build_document(protos, sources, errors, mismatch_tally)

    if not document["protos"]:
        print("no critter protos found - %s left untouched" % args.out)
        return 1 if errors else 0

    out_dir = os.path.dirname(os.path.abspath(args.out))
    if out_dir:
        os.makedirs(out_dir, exist_ok=True)
    with open(args.out, "w", encoding="utf-8") as handle:
        json.dump(document, handle, indent=1, ensure_ascii=False)
        handle.write("\n")

    unnamed = sum(1 for record in document["protos"] if not record["name"])
    print("wrote %s: %d protos from %s (%d unnamed, %d errors)"
          % (args.out, document["count"], ", ".join(sources) or "?", unnamed, len(errors)))
    print("mismatches: %s" % json.dumps(mismatch_tally))
    if errors:
        for message in errors[:5]:
            print("error: %s" % message)
    return 0


if __name__ == "__main__":
    sys.exit(main())
