class_name RadiationSystem
extends RefCounted

## Fallout 2 radiation rules, ported from fallout2-ce `src/critter.cc`.
##
## Level thresholds (`critter.cc:507-518`): radiation > 999 is FATAL, > 599
## DEADLY, > 399 CRITICAL, > 199 ADVANCED, > 99 MINOR, otherwise NONE.
##
## Each level penalizes bonus stats: the six primary stats, current HP and the
## healing rate (`_process_rads()`, `critter.cc:566-596`, table
## `gRadiationEffectPenalties`). Healing (RadAway) applies the same table with
## the opposite sign and can never kill the critter (`critter.cc:598-612`).
##
## A radiation check rolls against END with `gRadiationEnduranceModifiers`
## ({2, 0, -2, -4, -6, -8}); a failed roll raises the level by one
## (`critter.cc:520-522`). `statRoll()` (`stat.cc:708-722`) rolls 1..10 and
## succeeds when the roll is <= stat + modifier.

const LEVEL_NONE := 0
const LEVEL_MINOR := 1
const LEVEL_ADVANCED := 2
const LEVEL_CRITICAL := 3
const LEVEL_DEADLY := 4
const LEVEL_FATAL := 5
const LEVEL_COUNT := 6

## Highest radiation value still belonging to a level (`critter.cc:507-518`).
const LEVEL_MAX_RADS := [99, 199, 399, 599, 999, 0x7FFFFFFF]

## `gRadiationEnduranceModifiers` (`critter.cc:520`).
const ENDURANCE_MODIFIERS := [2, 0, -2, -4, -6, -8]

## Effect order of `gRadiationEffectStats` (`critter.cc:592-594`).
const EFFECT_STATS := [
	"strength", "perception", "endurance", "charisma",
	"intelligence", "agility", "hit_points", "healing_rate",
]

## `gRadiationEffectPenalties` (positive amounts; damage adds, healing subtracts).
const EFFECT_PENALTIES := [
	[0, 0, 0, 0, 0, 0, 0, 0],       # NONE
	[1, 0, 0, 0, 0, 0, 0, 0],       # MINOR
	[1, 0, 0, 0, 0, 1, 0, 3],       # ADVANCED
	[2, 0, 1, 0, 0, 2, 5, 5],       # CRITICAL
	[4, 3, 3, 3, 1, 5, 15, 10],     # DEADLY
	[6, 5, 5, 5, 3, 6, 20, 10],     # FATAL
]

## `statRoll()` rolls between these values (`stat.cc:711`, PRIMARY_STAT_MIN/MAX).
const ROLL_MIN := 1
const ROLL_MAX := 10

## `PRIMARY_STAT_MIN` (`critter.cc:606`): a primary stat below this kills.
const PRIMARY_STAT_MIN := 1

static func get_level(radiation: int) -> int:
	if radiation <= 0:
		return LEVEL_NONE
	for level in LEVEL_COUNT:
		if radiation <= LEVEL_MAX_RADS[level]:
			return level
	return LEVEL_FATAL

## Penalty per effect stat for a level: 0 or a negative number.
static func get_penalties(level: int) -> Dictionary:
	var index := clampi(level, LEVEL_NONE, LEVEL_FATAL)
	var result := {}
	for i in EFFECT_STATS.size():
		result[EFFECT_STATS[i]] = -EFFECT_PENALTIES[index][i]
	return result

static func get_endurance_modifier(level: int) -> int:
	return ENDURANCE_MODIFIERS[clampi(level, LEVEL_NONE, LEVEL_FATAL)]

## `statRoll(critter, STAT_ENDURANCE, modifier)` success (`stat.cc:708-722`).
static func endurance_check_succeeds(endurance: int, level: int, roll: int) -> bool:
	var value := endurance + get_endurance_modifier(level)
	var chance := clampi(roll, ROLL_MIN, ROLL_MAX)
	return chance <= value

## Radiation level after one check: a failed END roll raises it by one.
static func get_checked_level(radiation: int, endurance: int, roll: int) -> int:
	var level := get_level(radiation)
	if not endurance_check_succeeds(endurance, level, roll):
		level += 1
	return mini(level, LEVEL_FATAL)
