extends SceneTree

## Verifies WorldmapData end to end: area positions, pixel -> tile -> cell
## lookup, encounter frequency, weighted encounter rolls with condition
## evaluation, and critter pid rolls. Also validates the real generated data
## (counts and lookups) when licensed_data/generated/worldmap_data.json exists.
##
## The fixture is written to user:// so the test never depends on the licensed
## generated data being present (licensed_data/ is gitignored and CI will not
## have it).

const FIXTURE_PATH := "user://test_worldmap_data_fixture.json"
const BROKEN_PATH := "user://test_worldmap_data_broken.json"
const MISSING_PATH := "user://test_worldmap_data_absent_%d.json" % 987654322
# Preloaded instead of relying on the global class cache (it can be stale
# right after a new script is added).
const WorldmapDataScript := preload("res://scripts/campaign/worldmap_data.gd")

var _passed := 0
var _failed := 0

func _check(label: String, ok: bool) -> void:
	if ok:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		print("FAIL: ", label)

func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		print("FAIL: cannot write ", path)
		return
	file.store_string(text)
	file.close()

func _fixture_doc() -> Dictionary:
	var ocean_cell := {"terrain": "Ocean", "fill": "Fill_W", "morning": "None",
		"afternoon": "None", "night": "None", "table_code": "Fish_O"}
	var desert_cell := {"terrain": "Desert", "fill": "No_Fill", "morning": "Forced",
		"afternoon": "Uncommon", "night": "None", "table_code": "Test_T"}
	return {
		"layout": {
			"worldmap_width": 200, "worldmap_height": 200,
			"tile_columns": 2, "tile_rows": 2,
			"tile_width": 100, "tile_height": 100,
			"cell_columns": 5, "cell_rows": 5,
			"cell_width": 20, "cell_height": 20,
		},
		"areas": [
			{"index": 0, "name": "Alpha", "world_pos": {"x": 10, "y": 20}, "start_state": "Off"},
			{"index": 1, "name": "Alpha", "world_pos": {"x": 30, "y": 40}, "start_state": "On"},
			{"index": 2, "name": "Beta", "world_pos": null, "start_state": "On"},
		],
		"frequencies": {"Forced": 100, "Frequent": 38, "Common": 22, "Uncommon": 12, "Rare": 4, "None": 0},
		"tiles": [
			{"index": 0, "art_idx": 1, "encounter_difficulty": -15,
				"cells": {"0_0": ocean_cell, "1_2": desert_cell}},
			{"index": 1, "art_idx": 2, "encounter_difficulty": 0, "cells": {"0_0": ocean_cell}},
			{"index": 2, "art_idx": 3, "encounter_difficulty": 0, "cells": {}},
			{"index": 3, "art_idx": 4, "encounter_difficulty": 5, "cells": {}},
		],
		"tables": {
			"Test_T": {
				"index": 7, "lookup_name": "Test_T", "maps": ["Test Map"],
				"entries": [
					{"chance": 50, "count_min": 1, "count_max": 2, "group": "G1",
						"condition": "", "special": false},
					{"chance": 50, "count_min": 1, "count_max": 1, "group": "G2",
						"condition": "If(Player(Level) > 5)", "special": false},
					{"chance": 25, "count_min": 1, "count_max": 1, "group": "G3",
						"condition": "If(Rand(50))", "special": false},
				],
			},
		},
		"encounter_groups": {
			"G1": {"name": "G1", "types": [
				{"ratio": 100, "pid": 111, "dead": false},
			]},
			"G2": {"name": "G2", "types": [
				{"ratio": 40, "pid": 222, "dead": false},
				{"ratio": 60, "pid": 333, "dead": false},
			]},
		},
	}

func _initialize() -> void:
	_write(FIXTURE_PATH, JSON.stringify(_fixture_doc()))
	_write(BROKEN_PATH, "{not json")
	var wm := WorldmapDataScript.new().load_from(FIXTURE_PATH)
	_check("fixture loads", wm.has_data())
	_check("layout exposed", int(wm.get_layout().get("tile_width", 0)) == 100)
	_check("world size from tile grid", wm.world_size() == Vector2(200, 200))

	# Area positions: the entry with start_state On wins over earlier records.
	_check("area position prefers On record", wm.area_position("Alpha") == Vector2(30, 40))
	_check("area without position is null", wm.area_position("Beta") == null)
	_check("unknown area is null", wm.area_position("Gamma") == null)

	# Pixel -> tile -> cell: (10,20) -> tile 0, cell (0, 1) is empty; (5,5) is 0_0.
	_check("cell at (5,5) is ocean", String(wm.cell_at(5, 5).get("terrain", "")) == "Ocean")
	_check("cell at (25,45) is desert", String(wm.cell_at(25, 45).get("terrain", "")) == "Desert")
	_check("missing cell is empty", wm.cell_at(10, 30).is_empty())
	_check("out of map is empty", wm.cell_at(500, 500).is_empty())
	_check("negative position is empty", wm.cell_at(-1, 10).is_empty())
	_check("tile index recorded", int(wm.cell_at(5, 5).get("tile", -1)) == 0)
	_check("tile difficulty carried", int(wm.cell_at(25, 45).get("encounter_difficulty", 0)) == -15)

	# Encounter frequency per time of day.
	_check("forced in the morning", wm.chance_category_at(25, 45, "morning") == "Forced")
	_check("uncommon in the afternoon", wm.chance_category_at(25, 45, "afternoon") == "Uncommon")
	_check("none at night", wm.chance_category_at(25, 45, "night") == "None")
	_check("unknown time falls back to morning", wm.chance_category_at(25, 45, "dusk") == "Forced")
	_check("frequency percentage", wm.chance_percent("Uncommon") == 12)
	_check("unknown frequency is zero", wm.chance_percent("Whatever") == 0)

	# Table lookup.
	var table := wm.table_by_code("Test_T")
	_check("table lookup", int(table.get("index", -1)) == 7)
	_check("unknown table is empty", wm.table_by_code("Nope").is_empty())

	# Encounter rolls. Forced frequency always passes the 100% gate, so the
	# seeded RNG only decides which weighted entry is picked.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var enc := wm.roll_encounter(25, 45, "morning", rng, {"level": 1})
	_check("forced encounter rolls", not enc.is_empty())
	_check("encounter group known", ["G1", "G2"].has(String(enc.get("group", ""))))
	_check("count within range", int(enc.get("count_min", 0)) >= 1)
	_check("map name carried", String(enc.get("map_name", "")) == "Test Map")
	_check("low level skips level-gated entry", int(enc.get("condition_skipped", -1)) == 1)
	var enc_high := wm.roll_encounter(25, 45, "morning", rng, {"level": 10})
	_check("high level evaluates the level gate", int(enc_high.get("condition_skipped", -1)) == 1)
	var hits := 0
	for i in range(200):
		var roll := wm.roll_encounter(25, 45, "morning", rng, {"level": 10})
		if not roll.is_empty() and String(roll.get("group", "")) == "G2":
			hits += 1
	_check("level-gated group appears at high level", hits > 0)
	_check("no encounter at night", wm.roll_encounter(25, 45, "night", rng, {"level": 10}).is_empty())
	_check("no encounter on empty cell", wm.roll_encounter(10, 30, "morning", rng, {}).is_empty())

	# Critter pid rolls.
	var pids := wm.roll_group_critters("G2", 4, rng)
	_check("pid count", pids.size() == 4)
	var only_known := true
	for pid in pids:
		if pid != 222 and pid != 333:
			only_known = false
	_check("pids come from the group", only_known)
	_check("unknown group has no pids", wm.roll_group_critters("Nope", 3, rng).is_empty())

	# Fail-soft paths.
	_check("missing file is empty", not WorldmapDataScript.new().load_from(MISSING_PATH).has_data())
	_check("broken json is empty", not WorldmapDataScript.new().load_from(BROKEN_PATH).has_data())
	_check("default discovery without data is empty or real",
		WorldmapDataScript.new().load_from().has_data() == FileAccess.file_exists(WorldmapDataScript.DEFAULT_PATH))

	# Real generated data, when present.
	var real := WorldmapDataScript.new().load_from()
	if real.has_data():
		_check("real areas >= 13", real.area_names().size() >= 13)
		var layout := real.get_layout()
		_check("real tile grid 4x5", int(layout.get("tile_columns", 0)) == 4 and int(layout.get("tile_rows", 0)) == 5)
		_check("real world size 1400x1500", real.world_size() == Vector2(1400, 1500))
		_check("real position for Den", real.area_position("Den") != null)
		var arroyo: Variant = real.area_position("Arroyo")
		_check("real position for Arroyo", arroyo != null)
		if arroyo != null:
			var cell := real.cell_at(arroyo.x, arroyo.y)
			_check("arroyo cell resolves", not cell.is_empty())
			_check("arroyo cell has a table code", not String(cell.get("table_code", "")).is_empty())
		var tile_cells := 0
		for tile_index in range(4):
			# every tile has the documented 7x6 cell grid
			var probe := real.cell_at(float(tile_index % 4) * 350.0 + 5.0, float(tile_index / 4) * 300.0 + 5.0)
			if not probe.is_empty():
				tile_cells += 1
		_check("real tiles resolve cells", tile_cells > 0)
	else:
		print("SKIP: real generated worldmap data not present")

	print("")
	if _failed == 0:
		print("RESULT: ALL PASS (%d passed)" % _passed)
	else:
		print("RESULT: %d passed, %d FAILED" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
