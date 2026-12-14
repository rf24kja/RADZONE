#!/usr/bin/env python3
"""Generate RADZONE worldmap data from the original Fallout 2 text files.

Reads the two text data files shipped inside the retail DAT archives and
writes a single JSON document consumed by scripts/campaign/worldmap_data.gd:

  master.dat:data/CITY.TXT      - area (city) worldmap positions
  master.dat:data/WORLDMAP.TXT  - terrain tiles, encounter tables, groups

Both inputs are licensed game data: extract them locally (see
scripts/tools/dat_extract.py) and keep the generated JSON inside
licensed_data/generated/ (gitignored). Nothing Fallout-specific is committed.

Usage:
  python scripts/tools/gen_worldmap_data.py \
      --city-txt   <dir>/data/CITY.TXT \
      --worldmap-txt <dir>/data/WORLDMAP.TXT \
      --out licensed_data/generated/worldmap_data.json
"""

from __future__ import annotations

import argparse
import json
import re
from pathlib import Path

# The worldmap pixel size is not stored in WORLDMAP.TXT. It is derived from the
# data: every [Area] world_pos fits inside 1400x1500, and with the 4x5 tile grid
# (num_horizontal_tiles=4, 20 [Tile] sections) and the documented 7x6 cells per
# tile that gives exactly 50x50 px cells (350x300 px tiles). Callers may
# override it; the loader keeps it as plain data.
DEFAULT_WORLDMAP_WIDTH = 1400
DEFAULT_WORLDMAP_HEIGHT = 1500


def _strip_comment(line: str) -> str:
    return line.split(";", 1)[0].rstrip()


def _read_sections(path: Path) -> list[tuple[str, list[str]]]:
    """Split a Fallout datafile into ([section header, ...] raw lines) pairs."""
    sections: list[tuple[str, list[str]]] = []
    current: tuple[str, list[str]] | None = None
    for raw in path.read_text(encoding="latin-1").splitlines():
        line = _strip_comment(raw).strip()
        if not line:
            continue
        if line.startswith("[") and line.endswith("]"):
            current = (line[1:-1].strip(), [])
            sections.append(current)
            continue
        if current is not None:
            current[1].append(line)
    return sections


def parse_city_txt(path: Path) -> list[dict]:
    areas: list[dict] = []
    for header, lines in _read_sections(path):
        m = re.match(r"Area\s+(\d+)$", header)
        if not m:
            continue
        area: dict = {"index": int(m.group(1)), "name": "", "world_pos": None,
                      "start_state": "", "size": "", "entrances": []}
        for line in lines:
            if "=" not in line:
                continue
            key, value = line.split("=", 1)
            key = key.strip()
            value = value.strip()
            if key == "area_name":
                area["name"] = value
            elif key == "world_pos":
                parts = [p.strip() for p in value.split(",")]
                if len(parts) >= 2 and parts[0].lstrip("-").isdigit() and parts[1].lstrip("-").isdigit():
                    area["world_pos"] = {"x": int(parts[0]), "y": int(parts[1])}
            elif key == "start_state":
                area["start_state"] = value
            elif key == "size":
                area["size"] = value
            elif key.startswith("entrance_"):
                fields = [f.strip() for f in value.split(",")]
                if len(fields) >= 3:
                    area["entrances"].append({
                        "state": fields[0],
                        "x": int(fields[1]) if fields[1].lstrip("-").isdigit() else -1,
                        "y": int(fields[2]) if fields[2].lstrip("-").isdigit() else -1,
                        "map_name": fields[3] if len(fields) > 3 else "",
                    })
        areas.append(area)
    return areas


def _split_top_level(value: str) -> list[str]:
    """Split on commas that are not inside parentheses."""
    parts: list[str] = []
    depth = 0
    buf = ""
    for ch in value:
        if ch == "(":
            depth += 1
        elif ch == ")":
            depth = max(0, depth - 1)
        if ch == "," and depth == 0:
            parts.append(buf.strip())
            buf = ""
        else:
            buf += ch
    if buf.strip():
        parts.append(buf.strip())
    return parts


def _count_range(text: str) -> tuple[int, int]:
    """Parse '(2-5)' / '(3)' prefixes into an inclusive range."""
    m = re.match(r"\((\d+)(?:-(\d+))?\)", text)
    if not m:
        return 1, 1
    lo = int(m.group(1))
    hi = int(m.group(2)) if m.group(2) else lo
    return min(lo, hi), max(lo, hi)


def parse_worldmap_txt(path: Path) -> dict:
    frequencies: dict[str, int] = {}
    tiles: list[dict] = []
    tables: dict[str, dict] = {}
    groups: dict[str, dict] = {}
    tile_columns = 4

    for header, lines in _read_sections(path):
        if header == "Data":
            for line in lines:
                if "=" not in line:
                    continue
                key, value = line.split("=", 1)
                key = key.strip()
                m = re.match(r"(\d+)%", value.strip())
                if m and key in ("Forced", "Frequent", "Common", "Uncommon", "Rare", "None"):
                    frequencies[key] = int(m.group(1))
        elif header == "Tile Data":
            for line in lines:
                if line.startswith("num_horizontal_tiles="):
                    tile_columns = int(line.split("=", 1)[1])
        elif header.startswith("Tile "):
            tile: dict = {"index": int(header.split()[1]), "art_idx": 0,
                          "encounter_difficulty": 0, "cells": {}}
            for line in lines:
                if "=" not in line:
                    continue
                key, value = line.split("=", 1)
                key = key.strip()
                if key == "art_idx":
                    tile["art_idx"] = int(value)
                elif key == "encounter_difficulty":
                    tile["encounter_difficulty"] = int(value)
                elif re.match(r"^\d+_\d+$", key):
                    fields = [f.strip() for f in value.split(",")]
                    if len(fields) >= 6:
                        tile["cells"][key] = {
                            "terrain": fields[0],
                            "fill": fields[1],
                            "morning": fields[2],
                            "afternoon": fields[3],
                            "night": fields[4],
                            "table_code": fields[5],
                        }
            tiles.append(tile)
        elif header.startswith("Encounter Table "):
            table: dict = {"index": int(header.split()[-1]), "lookup_name": "",
                           "maps": [], "entries": []}
            for line in lines:
                if "=" not in line:
                    continue
                key, value = line.split("=", 1)
                key = key.strip()
                if key == "lookup_name":
                    table["lookup_name"] = value.strip()
                elif key == "maps":
                    table["maps"] = [m.strip() for m in value.split(",") if m.strip()]
                elif key.startswith("enc_"):
                    entry: dict = {"chance": 0, "count_min": 1, "count_max": 1,
                                   "group": "", "condition": "", "special": False,
                                   "raw": value.strip()}
                    for part in _split_top_level(value):
                        if part.startswith("Chance:"):
                            m = re.match(r"Chance:\s*(\d+)%", part)
                            if m:
                                entry["chance"] = int(m.group(1))
                        elif part.startswith("Enc:"):
                            body = part[4:].strip()
                            entry["count_min"], entry["count_max"] = _count_range(body)
                            name = re.sub(r"^\(\d+(?:-\d+)?\)\s*", "", body)
                            name = re.split(r"\s+(?:AMBUSH|FLEE|PATROL)\b", name)[0].strip()
                            entry["group"] = name
                        elif part.startswith("If("):
                            entry["condition"] = part
                        elif part == "Special":
                            entry["special"] = True
                    table["entries"].append(entry)
            if table["lookup_name"]:
                tables[table["lookup_name"]] = table
        elif header.startswith("Encounter: "):
            name = header.split(":", 1)[1].strip()
            group: dict = {"name": name, "types": []}
            for line in lines:
                if not line.startswith("type_"):
                    continue
                _, value = line.split("=", 1)
                entry: dict = {"ratio": 0, "pid": 0, "script": 0, "dead": False,
                               "raw": value.strip()}
                for part in _split_top_level(value):
                    if part.startswith("Ratio:"):
                        m = re.match(r"Ratio:\s*(\d+)%", part)
                        if m:
                            entry["ratio"] = int(m.group(1))
                    elif part.startswith("pid:") and part[4:].strip().isdigit():
                        entry["pid"] = int(part[4:].strip())
                    elif part.startswith("Script:") and part[7:].strip().isdigit():
                        entry["script"] = int(part[7:].strip())
                    elif part == "Dead":
                        entry["dead"] = True
                group["types"].append(entry)
            groups[name] = group

    rows = (max(t["index"] for t in tiles) + 1) // tile_columns if tiles else 0
    return {
        "frequencies": frequencies,
        "tile_columns": tile_columns,
        "tile_rows": rows,
        "tiles": tiles,
        "tables": tables,
        "encounter_groups": groups,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--city-txt", required=True)
    parser.add_argument("--worldmap-txt", required=True)
    parser.add_argument("--out", required=True)
    parser.add_argument("--worldmap-width", type=int, default=DEFAULT_WORLDMAP_WIDTH)
    parser.add_argument("--worldmap-height", type=int, default=DEFAULT_WORLDMAP_HEIGHT)
    args = parser.parse_args()

    city_path = Path(args.city_txt)
    wm_path = Path(args.worldmap_txt)
    wm = parse_worldmap_txt(wm_path)
    tile_width = args.worldmap_width // wm["tile_columns"] if wm["tile_columns"] else 0
    tile_height = args.worldmap_height // wm["tile_rows"] if wm["tile_rows"] else 0
    cell_width = tile_width // 7 if tile_width else 0
    cell_height = tile_height // 6 if tile_height else 0

    doc = {
        "source": {
            "city_txt": city_path.name,
            "worldmap_txt": wm_path.name,
            "note": "Generated from licensed Fallout 2 data; do not commit.",
        },
        "layout": {
            "worldmap_width": args.worldmap_width,
            "worldmap_height": args.worldmap_height,
            "tile_columns": wm["tile_columns"],
            "tile_rows": wm["tile_rows"],
            "tile_width": tile_width,
            "tile_height": tile_height,
            "cell_columns": 7,
            "cell_rows": 6,
            "cell_width": cell_width,
            "cell_height": cell_height,
            "derivation": "worldmap size from [Area] world_pos bounds + 7x6 cells per tile; override with --worldmap-width/--worldmap-height",
        },
        "areas": parse_city_txt(city_path),
        "frequencies": wm["frequencies"],
        "tiles": wm["tiles"],
        "tables": wm["tables"],
        "encounter_groups": wm["encounter_groups"],
    }

    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(doc, ensure_ascii=False, sort_keys=True, separators=(",", ":")),
                   encoding="utf-8")
    print(f"wrote {out} ({out.stat().st_size} bytes): "
          f"{len(doc['areas'])} areas, {len(doc['tiles'])} tiles, "
          f"{len(doc['tables'])} tables, {len(doc['encounter_groups'])} encounter groups")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
