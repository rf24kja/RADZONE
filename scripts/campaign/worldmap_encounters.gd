class_name WorldmapEncounters
extends RefCounted

## Turns worldmap travel into an optional random encounter: rolls the encounter
## for the midpoint of the travelled leg, picks the critters of its group and
## builds CombatSystem combatant dictionaries from the original critter
## prototypes. Pure static helpers so the whole path is testable headless.

## Fallout 2 starts a new game at 8:00; the game clock here counts hours since
## the start of the game, so the hour of day is START_HOUR + game_time.
const START_HOUR := 8.0

const DEFAULT_STATS := {
	"might": 5, "awareness": 5, "vigor": 5, "presence": 5,
	"intellect": 5, "dexterity": 5, "fortune": 5,
}


## Morning 06-11, afternoon 12-17, night 18-05 (the three WORLDMAP.TXT ranges).
static func time_of_day(hour: int) -> String:
	var h := ((hour % 24) + 24) % 24
	if h >= 6 and h < 12:
		return "morning"
	if h >= 12 and h < 18:
		return "afternoon"
	return "night"


static func hour_of_day(game_time_hours: float) -> int:
	return int(floor(START_HOUR + maxf(0.0, game_time_hours))) % 24


## Roll an encounter for a travel between two worldmap points. Returns {} when
## nothing happens, otherwise the encounter record with "count" and "pids".
static func roll_travel_encounter(worldmap: Variant, from_point: Vector2,
		to_point: Vector2, time_of_day_name: String, context: Dictionary,
		rng: RandomNumberGenerator) -> Dictionary:
	if worldmap == null or rng == null or not worldmap.has_method("roll_encounter"):
		return {}
	var mid := (from_point + to_point) * 0.5
	var encounter: Dictionary = worldmap.roll_encounter(mid.x, mid.y, time_of_day_name, rng, context)
	if encounter.is_empty():
		return {}
	var count := rng.randi_range(int(encounter.get("count_min", 1)), int(encounter.get("count_max", 1)))
	var pids: Array = worldmap.roll_group_critters(String(encounter.get("group", "")), count, rng)
	if pids.is_empty():
		return {}
	encounter["count"] = count
	encounter["pids"] = pids
	return encounter


## Combatant dictionaries for the encounter critters. `table` is a
## CritterProtoLoader (or null); unknown pids get bare fallback entries.
static func build_combatants(pids: Array, table: Variant, id_prefix: String = "encounter") -> Array:
	var result: Array = []
	var index := 0
	for pid_variant in pids:
		index += 1
		var pid := int(pid_variant)
		var proto: Dictionary = {}
		if table != null and table.has_method("find_proto"):
			proto = table.find_proto(pid, 0, "")
		var overrides: Dictionary = {}
		if not proto.is_empty() and table != null and table.has_method("build_combat_overrides"):
			overrides = table.build_combat_overrides(proto)
		result.append(build_combatant(proto, overrides, pid, "%s_%d" % [id_prefix, index]))
	return result


static func build_combatant(proto: Dictionary, overrides: Dictionary, pid: int, combat_id: String) -> Dictionary:
	var display_name := String(proto.get("name", "Critter %d" % pid)).strip_edges()
	if display_name.is_empty():
		display_name = "Critter %d" % pid
	var stats: Dictionary = DEFAULT_STATS.duplicate()
	if overrides.get("stats") is Dictionary:
		for key in (overrides["stats"] as Dictionary).keys():
			stats[String(key)] = int((overrides["stats"] as Dictionary)[key])
	var hp := int(overrides.get("hp", proto.get("hp", 10)))
	if hp <= 0:
		hp = 10
	var ap := int(overrides.get("ap", proto.get("ap", 5)))
	if ap <= 0:
		ap = 5
	var combatant := {
		"id": combat_id,
		"name": display_name,
		"team": "enemy",
		"hp": hp,
		"max_hp": hp,
		"ap": ap,
		"max_ap": ap,
		"stats": stats,
		"skills": {"small_guns": 40, "melee": 40, "unarmed": 40},
		"traits": [],
		"weapon": {},
		"inventory": {},
		"critter_pid": pid,
	}
	var experience := int(proto.get("experience", 0))
	if experience > 0:
		# CombatSystem pays this out as XP when the critter dies.
		combatant["xp_value"] = experience
	var ac := int(overrides.get("ac", proto.get("ac", 0)))
	if ac > 0:
		combatant["ac"] = ac
	if overrides.get("skills") is Dictionary:
		var proto_skills: Dictionary = overrides["skills"]
		for pair in [["small_guns", "small_guns"], ["melee_weapons", "melee"], ["unarmed", "unarmed"]]:
			if proto_skills.has(pair[0]):
				(combatant["skills"] as Dictionary)[pair[1]] = int(proto_skills[pair[0]])
	return combatant
