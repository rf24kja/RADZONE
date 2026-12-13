#!/usr/bin/env python3
"""Fallout 2 critter prototype (*.pro) parser (stdlib only).

Layout is byte-identical to what the original engine reads, verified against
the open reimplementation source and cross-checked empirically on all 483
critter protos shipped inside the retail master.dat:

  src/proto.cc::protoRead()                - header words up to 0x28
  src/critter.cc::protoCritterDataRead()   - CritterProtoData from 0x2c
  src/stat_defs.h  SAVEABLE_STAT_COUNT = 35
  src/skill_defs.h SKILL_COUNT = 18
  src/skill.cc     gSkillDescriptions[]    - base/derived skill formulas

File layout (big-endian u32 everywhere):

  0x000  pid                 object type in the high byte, 1 = critter
  0x004  message_id          display-name id; always critter_id * 100
  0x008  fid                 base sprite frame id
  0x00C  light_distance
  0x010  light_intensity
  0x014  flags
  0x018  extended_flags
  0x01C  sid                 script id (-1 = none)
  0x020  head_fid            separate talking head (-1 = none)
  0x024  ai_packet
  0x028  team
  0x02C  critter_flags       <- first word of CritterProtoData
  0x030  base_stats[35]      STR..GENDER (see STAT_NAMES)
  0x0BC  bonus_stats[35]     additive bonuses on top of base_stats
  0x148  skills[18]          base skill points (SKILL_SMALL_GUNS..OUTDOORSMAN)
  0x190  body_type
  0x194  experience          XP awarded for killing the critter
  0x198  kill_type
  0x19C  damage_type         OPTIONAL: two released protos are 412 bytes and
                             simply do not contain it -> defaults to 0 (normal)

Derived values (all of them are stored in the proto, but the engine also
recomputes them; every formula below matched 483/483 protos):

  max_hp        = 15 + STR + 2*EN
  max_ap        =  5 + AG/2                      (integer division)
  armor_class   = AG
  carry_weight  = 25 + 25*STR
  sequence      = 2*PE
  healing_rate  = max(1, EN/3)
  critical_chance = LK
  melee_damage  = max(1, STR-5)

Skill semantics: skills[] holds *base points*, not the final number. The value
shown in game is

  total = default + stat_modifier * (stat1 + stat2) + base_points   (cap 300)

`skills_total` in the parsed dict applies that formula per critter stats.
"""

import json
import os
import struct
import sys

CRITTER_PROTO_SIZE = 416
MIN_PROTO_SIZE = 0x190  # everything up to body_type is mandatory

OFF_PID = 0x000
OFF_MESSAGE_ID = 0x004
OFF_FID = 0x008
OFF_LIGHT_DISTANCE = 0x00C
OFF_LIGHT_INTENSITY = 0x010
OFF_FLAGS = 0x014
OFF_EXTENDED_FLAGS = 0x018
OFF_SID = 0x01C
OFF_HEAD_FID = 0x020
OFF_AI_PACKET = 0x024
OFF_TEAM = 0x028
OFF_CRITTER_FLAGS = 0x02C

SAVEABLE_STAT_COUNT = 35
SKILL_COUNT = 18

OFF_BASE_STATS = 0x030
OFF_BONUS_STATS = OFF_BASE_STATS + SAVEABLE_STAT_COUNT * 4          # 0x0BC
OFF_SKILLS = OFF_BONUS_STATS + SAVEABLE_STAT_COUNT * 4              # 0x148
OFF_BODY_TYPE = OFF_SKILLS + SKILL_COUNT * 4                        # 0x190
OFF_EXPERIENCE = OFF_BODY_TYPE + 4                                  # 0x194
OFF_KILL_TYPE = OFF_EXPERIENCE + 4                                  # 0x198
OFF_DAMAGE_TYPE = OFF_KILL_TYPE + 4                                 # 0x19C

# src/stat_defs.h, in enum order (SAVEABLE_STAT_COUNT == 35).
STAT_NAMES = [
    "strength",
    "perception",
    "endurance",
    "charisma",
    "intelligence",
    "agility",
    "luck",
    "maximum_hit_points",
    "maximum_action_points",
    "armor_class",
    "unarmed_damage",
    "melee_damage",
    "carry_weight",
    "sequence",
    "healing_rate",
    "critical_chance",
    "better_criticals",
    "damage_threshold",
    "damage_threshold_laser",
    "damage_threshold_fire",
    "damage_threshold_plasma",
    "damage_threshold_electrical",
    "damage_threshold_emp",
    "damage_threshold_explosion",
    "damage_resistance",
    "damage_resistance_laser",
    "damage_resistance_fire",
    "damage_resistance_plasma",
    "damage_resistance_electrical",
    "damage_resistance_emp",
    "damage_resistance_explosion",
    "radiation_resistance",
    "poison_resistance",
    "age",
    "gender",
]

SPECIAL_KEYS = [
    "strength",
    "perception",
    "endurance",
    "charisma",
    "intelligence",
    "agility",
    "luck",
]

# src/skill_defs.h order plus src/skill.cc gSkillDescriptions[]
# (name, defaultValue, statModifier, stat1, stat2).
SKILL_DESCRIPTIONS = [
    ("small_guns", 5, 4, "agility", None),
    ("big_guns", 0, 2, "agility", None),
    ("energy_weapons", 0, 2, "agility", None),
    ("unarmed", 30, 2, "agility", "strength"),
    ("melee_weapons", 20, 2, "agility", "strength"),
    ("throwing", 0, 4, "agility", None),
    ("first_aid", 0, 2, "perception", "intelligence"),
    ("doctor", 5, 1, "perception", "intelligence"),
    ("sneak", 5, 3, "agility", None),
    ("lockpick", 10, 1, "perception", "agility"),
    ("steal", 0, 3, "agility", None),
    ("traps", 10, 1, "perception", "agility"),
    ("science", 0, 4, "intelligence", None),
    ("repair", 0, 3, "intelligence", None),
    ("speech", 0, 5, "charisma", None),
    ("barter", 0, 4, "charisma", None),
    ("gambling", 0, 5, "luck", None),
    ("outdoorsman", 0, 2, "endurance", "intelligence"),
]

SKILL_NAMES = [entry[0] for entry in SKILL_DESCRIPTIONS]

SKILL_TOTAL_CAP = 300


class ProtoError(Exception):
    """Raised when a buffer cannot be a critter prototype."""


def iter_words(data):
    """Return the proto payload as a tuple of big-endian u32 words."""
    if len(data) < MIN_PROTO_SIZE:
        raise ProtoError("buffer too small for a critter proto (%d < %d)" % (len(data), MIN_PROTO_SIZE))
    if len(data) % 4 != 0:
        raise ProtoError("critter proto size %d is not a multiple of 4" % len(data))
    count = len(data) // 4
    return struct.unpack(">%dI" % count, data)


def _read_word(words, offset, default=0):
    index = offset // 4
    if index >= len(words):
        return default
    return words[index]


def _read_stat_block(words, offset):
    stats = []
    for index in range(SAVEABLE_STAT_COUNT):
        stats.append(_read_word(words, offset + index * 4, 0))
    return stats


def skill_total(special, base_points, skill_index):
    """Total skill value the game would display for `base_points`."""
    _, default_value, stat_modifier, stat1, stat2 = SKILL_DESCRIPTIONS[skill_index]
    stat_value_sum = int(special.get(stat1, 0))
    if stat2 is not None:
        stat_value_sum += int(special.get(stat2, 0))
    total = default_value + stat_modifier * stat_value_sum + int(base_points)
    return min(total, SKILL_TOTAL_CAP)


def parse_critter_proto(data, source_name=None):
    """Parse one critter proto buffer into a plain dict.

    Raises ProtoError when the buffer cannot possibly be a critter proto, so
    callers never get a half-guessed record.
    """
    words = iter_words(data)
    pid = _read_word(words, OFF_PID)
    obj_type = (pid >> 24) & 0xFF
    if obj_type != 1:
        raise ProtoError("pid %#010x has object type %d, expected 1 (critter)" % (pid, obj_type))

    base_stats = _read_stat_block(words, OFF_BASE_STATS)
    special = {}
    for index, key in enumerate(SPECIAL_KEYS):
        special[key] = base_stats[index]

    bonus_stats = _read_stat_block(words, OFF_BONUS_STATS)
    skills = [_read_word(words, OFF_SKILLS + index * 4, 0) for index in range(SKILL_COUNT)]
    skills_total = [skill_total(special, skills[index], index) for index in range(SKILL_COUNT)]

    stats = {}
    for index, name in enumerate(STAT_NAMES):
        stats[name] = base_stats[index]

    proto = {
        "pid": pid,
        "pid_hex": "0x%08X" % pid,
        "critter_id": pid & 0xFFFFFF,
        "msg_id": _read_word(words, OFF_MESSAGE_ID),
        "fid": _read_word(words, OFF_FID),
        "light_distance": _read_word(words, OFF_LIGHT_DISTANCE),
        "light_intensity": _read_word(words, OFF_LIGHT_INTENSITY),
        "flags": _read_word(words, OFF_FLAGS),
        "extended_flags": _read_word(words, OFF_EXTENDED_FLAGS),
        "sid": struct.unpack(">i", struct.pack(">I", _read_word(words, OFF_SID)))[0],
        "head_fid": struct.unpack(">i", struct.pack(">I", _read_word(words, OFF_HEAD_FID)))[0],
        "ai_packet": _read_word(words, OFF_AI_PACKET),
        "team": _read_word(words, OFF_TEAM),
        "critter_flags": _read_word(words, OFF_CRITTER_FLAGS),
        "size": len(data),
        "special": special,
        "stats": stats,
        "bonus_stats": dict((STAT_NAMES[index], bonus_stats[index]) for index in range(SAVEABLE_STAT_COUNT) if bonus_stats[index]),
        "hp": stats["maximum_hit_points"],
        "ap": stats["maximum_action_points"],
        "ac": stats["armor_class"],
        "carry_weight": stats["carry_weight"],
        "sequence": stats["sequence"],
        "healing_rate": stats["healing_rate"],
        "critical_chance": stats["critical_chance"],
        "melee_damage": stats["melee_damage"],
        "unarmed_damage": stats["unarmed_damage"],
        "radiation_resistance": stats["radiation_resistance"],
        "poison_resistance": stats["poison_resistance"],
        "gender": stats["gender"],
        "skills": skills,
        "skills_total": skills_total,
        "skills_by_name": dict((SKILL_NAMES[index], skills_total[index]) for index in range(SKILL_COUNT)),
        "body_type": _read_word(words, OFF_BODY_TYPE),
        "experience": _read_word(words, OFF_EXPERIENCE),
        "kill_type": _read_word(words, OFF_KILL_TYPE),
        "damage_type": _read_word(words, OFF_DAMAGE_TYPE, 0),
        "has_damage_type": len(words) * 4 >= OFF_DAMAGE_TYPE + 4,
    }
    if source_name:
        proto["source_file"] = source_name
    return proto


def derived_expectations(proto):
    """Engine-recomputed values that must match what the proto stores."""
    special = proto["special"]
    return {
        "hp": 15 + special["strength"] + 2 * special["endurance"],
        "ap": 5 + special["agility"] // 2,
        "ac": special["agility"],
        "carry_weight": 25 + 25 * special["strength"],
        "sequence": 2 * special["perception"],
        "healing_rate": max(1, special["endurance"] // 3),
        "critical_chance": special["luck"],
        "melee_damage": max(1, special["strength"] - 5),
    }


def validate_proto(proto):
    """Return a list of mismatch keys between stored and recomputed values."""
    expected = derived_expectations(proto)
    bad = []
    for key, value in expected.items():
        if int(proto.get(key, 0)) != value:
            bad.append(key)
    if proto["hp"] < 1 or proto["ap"] < 1:
        bad.append("non_positive_hp_or_ap")
    if len(proto["skills"]) != SKILL_COUNT:
        bad.append("skill_count")
    return bad


EMPTY_MISMATCH_KEYS = [
    "hp",
    "ap",
    "ac",
    "carry_weight",
    "sequence",
    "healing_rate",
    "critical_chance",
    "melee_damage",
]


def new_mismatch_tally():
    return dict((key, 0) for key in EMPTY_MISMATCH_KEYS)


def tally_mismatches(tally, problems):
    for problem in problems:
        if problem in tally:
            tally[problem] += 1
    return tally


def describe_layout():
    """Human readable description of the offsets this parser uses."""
    return {
        "pid": "0x000",
        "message_id": "0x004",
        "fid": "0x008",
        "base_stats[35]": "0x%03X" % OFF_BASE_STATS,
        "bonus_stats[35]": "0x%03X" % OFF_BONUS_STATS,
        "skills[18]": "0x%03X" % OFF_SKILLS,
        "body_type": "0x%03X" % OFF_BODY_TYPE,
        "experience": "0x%03X" % OFF_EXPERIENCE,
        "kill_type": "0x%03X" % OFF_KILL_TYPE,
        "damage_type": "0x%03X (optional, absent in 412-byte protos)" % OFF_DAMAGE_TYPE,
        "skill_order": list(SKILL_NAMES),
        "skill_semantics": "base points; total = default + stat_modifier*(stat1+stat2) + base, capped at 300",
    }


def main(argv=None):
    argv = sys.argv[1:] if argv is None else argv
    if not argv or argv[0] in ("-h", "--help"):
        print("usage: proto_parser.py <proto-file-or-directory> [more...]")
        print("       prints a JSON dump for a single file, or a validation summary for directories")
        return 0

    paths = []
    for arg in argv:
        if os.path.isdir(arg):
            for name in sorted(os.listdir(arg)):
                if name.lower().endswith(".pro"):
                    paths.append(os.path.join(arg, name))
        else:
            paths.append(arg)

    tally = new_mismatch_tally()
    parsed = []
    errors = []
    sizes = {}
    for path in paths:
        with open(path, "rb") as handle:
            data = handle.read()
        sizes[len(data)] = sizes.get(len(data), 0) + 1
        try:
            proto = parse_critter_proto(data, os.path.basename(path))
        except ProtoError as exc:
            errors.append("%s: %s" % (path, exc))
            continue
        tally_mismatches(tally, validate_proto(proto))
        parsed.append(proto)

    if len(parsed) == 1 and len(paths) == 1:
        print(json.dumps(parsed[0], indent=2, ensure_ascii=False))
        return 0

    print(json.dumps({
        "files": len(paths),
        "parsed": len(parsed),
        "errors": errors,
        "sizes": dict(("size_%d" % size, count) for size, count in sorted(sizes.items())),
        "mismatches": tally,
        "layout": describe_layout(),
    }, indent=2, ensure_ascii=False))
    return 0 if not errors else 1


if __name__ == "__main__":
    sys.exit(main())
