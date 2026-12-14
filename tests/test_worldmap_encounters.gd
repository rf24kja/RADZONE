extends SceneTree

## Headless checks for WorldmapEncounters: day phases, encounter rolls and
## combatant building from original critter prototypes (with stubs).

const WorldmapEncounters = preload("res://scripts/campaign/worldmap_encounters.gd")

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run()
	print("RESULT: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _check(label: String, ok: bool) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		print("FAIL: " + label)


func _run() -> void:
	_check("night at 0", WorldmapEncounters.time_of_day(0) == "night")
	_check("night at 5", WorldmapEncounters.time_of_day(5) == "night")
	_check("morning at 6", WorldmapEncounters.time_of_day(6) == "morning")
	_check("morning at 11", WorldmapEncounters.time_of_day(11) == "morning")
	_check("afternoon at 12", WorldmapEncounters.time_of_day(12) == "afternoon")
	_check("afternoon at 17", WorldmapEncounters.time_of_day(17) == "afternoon")
	_check("night at 18", WorldmapEncounters.time_of_day(18) == "night")
	_check("night at 23", WorldmapEncounters.time_of_day(23) == "night")
	_check("wraps 30 -> 6", WorldmapEncounters.time_of_day(30) == "morning")
	_check("wraps -1 -> 23", WorldmapEncounters.time_of_day(-1) == "night")

	_check("new game starts at 8", WorldmapEncounters.hour_of_day(0.0) == 8)
	_check("8 + 4h = 12", WorldmapEncounters.hour_of_day(4.0) == 12)
	_check("8 + 10h = 18", WorldmapEncounters.hour_of_day(10.0) == 18)
	_check("8 + 16h = 0", WorldmapEncounters.hour_of_day(16.0) == 0)
	_check("negative clamps to 8", WorldmapEncounters.hour_of_day(-3.0) == 8)

	var rng := RandomNumberGenerator.new()
	rng.seed = 12345

	# No worldmap / no rng / empty roll.
	_check("null worldmap", WorldmapEncounters.roll_travel_encounter(null, Vector2.ZERO, Vector2.ONE, "morning", {}, rng).is_empty())
	var stub := StubWorldMap.new()
	_check("null rng", WorldmapEncounters.roll_travel_encounter(stub, Vector2.ZERO, Vector2.ONE, "morning", {}, null).is_empty())
	_check("empty encounter", WorldmapEncounters.roll_travel_encounter(stub, Vector2.ZERO, Vector2.ONE, "morning", {}, rng).is_empty())

	# Encounter at the midpoint of the leg.
	stub.encounter = {"group": "Raiders", "count_min": 2, "count_max": 2}
	stub.group_pids = [16, 16]
	var encounter: Dictionary = WorldmapEncounters.roll_travel_encounter(
		stub, Vector2(100, 200), Vector2(300, 400), "night", {"level": 3}, rng)
	_check("encounter rolled", not encounter.is_empty())
	_check("encounter count", int(encounter.get("count", 0)) == 2)
	_check("encounter pids", encounter.get("pids", []) == [16, 16])
	_check("rolled at midpoint", stub.last_x == 200.0 and stub.last_y == 300.0)
	_check("time passed through", stub.last_time_of_day == "night")
	_check("context passed through", int(stub.last_context.get("level", 0)) == 3)

	# A group without eligible critters is no encounter.
	stub.group_pids = []
	_check("empty group pids", WorldmapEncounters.roll_travel_encounter(stub, Vector2.ZERO, Vector2.ONE, "morning", {}, rng).is_empty())

	# Combatants from prototypes.
	var table := StubProtoTable.new()
	var combatants: Array = WorldmapEncounters.build_combatants([16, 999], table, "enc")
	_check("two combatants", combatants.size() == 2)
	var raider: Dictionary = combatants[0]
	_check("id prefix", String(raider.get("id", "")) == "enc_1")
	_check("proto name", String(raider.get("name", "")) == "Raider")
	_check("team enemy", String(raider.get("team", "")) == "enemy")
	_check("hp from proto", int(raider.get("hp", 0)) == 22 and int(raider.get("max_hp", 0)) == 22)
	_check("ap from proto", int(raider.get("ap", 0)) == 8 and int(raider.get("max_ap", 0)) == 8)
	_check("ac from proto", int(raider.get("ac", -1)) == 5)
	_check("stats overridden", int((raider.get("stats") as Dictionary).get("might", 0)) == 7)
	_check("stats default kept", int((raider.get("stats") as Dictionary).get("awareness", 0)) == 5)
	_check("skill from proto", int((raider.get("skills") as Dictionary).get("small_guns", 0)) == 60)
	_check("critter pid kept", int(raider.get("critter_pid", 0)) == 16)
	_check("xp from proto", int(raider.get("xp_value", 0)) == 130)
	var unknown: Dictionary = combatants[1]
	_check("unknown fallback hp", int(unknown.get("hp", 0)) == 10)
	_check("unknown fallback ap", int(unknown.get("ap", 0)) == 5)
	_check("unknown has no ac", not unknown.has("ac"))
	_check("unknown has no xp", not unknown.has("xp_value"))
	_check("unknown named", String(unknown.get("name", "")) == "Critter 999")
	_check("unknown defaults stats", int((unknown.get("stats") as Dictionary).get("fortune", 0)) == 5)

	_check("no pids", WorldmapEncounters.build_combatants([], table).is_empty())
	_check("null table still builds", WorldmapEncounters.build_combatants([16], null).size() == 1)


class StubWorldMap:
	var encounter: Dictionary = {}
	var group_pids: Array = []
	var last_x := -1.0
	var last_y := -1.0
	var last_time_of_day := ""
	var last_context: Dictionary = {}

	func roll_encounter(x: float, y: float, time_of_day: String, _rng: RandomNumberGenerator, context: Dictionary = {}) -> Dictionary:
		last_x = x
		last_y = y
		last_time_of_day = time_of_day
		last_context = context
		return encounter.duplicate(true)

	func roll_group_critters(_name: String, _count: int, _rng: RandomNumberGenerator, _include_dead: bool = false) -> Array[int]:
		var pids: Array[int] = []
		for pid in group_pids:
			pids.append(int(pid))
		return pids


class StubProtoTable:
	func find_proto(pid: int = 0, _msg_id: int = 0, _display_name: String = "") -> Dictionary:
		if pid == 16:
			return {"pid": 16, "name": "Raider", "hp": 22, "ap": 8, "ac": 5, "experience": 130}
		return {}

	func build_combat_overrides(proto: Dictionary) -> Dictionary:
		if int(proto.get("pid", 0)) != 16:
			return {}
		return {
			"stats": {"might": 7},
			"hp": 22,
			"ap": 8,
			"ac": 5,
			"skills": {"small_guns": 60},
		}
