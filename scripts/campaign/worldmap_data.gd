class_name WorldmapData
extends RefCounted

## Optional adapter for licensed_data/generated/worldmap_data.json.
##
## The JSON is produced by `scripts/tools/gen_worldmap_data.py`, which parses
## the retail `data\CITY.TXT` and `data\WORLDMAP.TXT` (area worldmap positions,
## terrain tiles, encounter tables and encounter groups). It lives in a
## GITIGNORED directory, so it may simply not exist: every entry point here is
## fail-soft and returns empty collections instead of pushing an error.
##
## Coordinate space: original worldmap pixels (the layout block in the JSON
## stores the tile/cell sizes). Pixel (x, y) -> tile (x / tile_width,
## y / tile_height) -> cell ((x % tile_width) / cell_width, ...). Each cell
## carries a terrain, a morning/afternoon/night encounter frequency name and an
## encounter-table lookup code (e.g. "Den_D").

## Packaged copy of the generated data (gitignored, bundled at build time).
const DEFAULT_PATH := "res://licensed_data/generated/worldmap_data.json"
## Same data staged under user:// by a dev run of the generator.
const FALLBACK_USER_PATH := "user://fallout2_data/worldmap_data.json"

## Where the last successful load actually read from ("" when unavailable).
var _source: String = ""
var _layout: Dictionary = {}
var _frequencies: Dictionary = {}
var _areas: Array = []
var _areas_by_name: Dictionary = {}
var _tiles: Array = []
var _tables: Dictionary = {}
var _groups: Dictionary = {}


## Load the worldmap data. `path` overrides discovery entirely (used by tests
## and by callers that stage the JSON somewhere unusual). Returns self so the
## call can be chained: `var wm := WorldmapData.new().load_from()`.
func load_from(path: String = "") -> WorldmapData:
	_reset()
	var candidates: Array[String] = []
	if not path.strip_edges().is_empty():
		candidates.append(path)
	else:
		candidates.append(DEFAULT_PATH)
		candidates.append(FALLBACK_USER_PATH)
	for candidate in candidates:
		if not FileAccess.file_exists(candidate):
			continue
		var file := FileAccess.open(candidate, FileAccess.READ)
		if file == null:
			continue
		var parsed: Variant = JSON.parse_string(file.get_as_text())
		if not (parsed is Dictionary):
			continue
		var doc: Dictionary = parsed
		if not (doc.get("tiles", []) is Array) or not (doc.get("tables", {}) is Dictionary):
			continue
		_apply(doc)
		_source = candidate
		break
	return self


## Where the last successful load read from ("" when nothing loaded).
func get_source() -> String:
	return _source


func has_data() -> bool:
	return not _tiles.is_empty() and not _tables.is_empty()


func get_layout() -> Dictionary:
	return _layout.duplicate()


## Worldmap size in original pixels, from the tile grid (e.g. 1400x1500 for
## the retail data: 4x5 tiles of 350x300).
func world_size() -> Vector2:
	if _layout.is_empty():
		return Vector2.ZERO
	return Vector2(
		float(_layout.get("tile_columns", 0)) * float(_layout.get("tile_width", 0)),
		float(_layout.get("tile_rows", 0)) * float(_layout.get("tile_height", 0)))


## Encounter frequency percentages from the [Data] section
## (Frequent=38, Common=22, Uncommon=12, Rare=4, ...).
func chance_percent(category: String) -> int:
	return int(_frequencies.get(category, 0))


## All area names that carry a worldmap position.
func area_names() -> Array[String]:
	var names: Array[String] = []
	for name in _areas_by_name.keys():
		names.append(String(name))
	names.sort()
	return names


## Worldmap pixel position for an area name, or null when unknown. Areas come
## in several records per city (CITY.TXT keeps patched duplicates); an entry
## with `start_state == "On"` wins, otherwise the first record with a position.
func area_position(name: String) -> Variant:
	var records: Array = _areas_by_name.get(name, [])
	if records.is_empty() and not name.is_empty():
		# Location ids and CITY.TXT area names may only differ in case.
		var lowered := name.to_lower()
		for key in _areas_by_name.keys():
			if String(key).to_lower() == lowered:
				records = _areas_by_name[key]
				break
	var first: Variant = null
	for record in records:
		var pos: Variant = (record as Dictionary).get("world_pos", null)
		if not (pos is Dictionary):
			continue
		var point := Vector2(float(pos.get("x", 0)), float(pos.get("y", 0)))
		if first == null:
			first = point
		if String(record.get("start_state", "")) == "On":
			return point
	return first


## Tile/cell record at a worldmap pixel position ({} outside the map). The
## returned dictionary adds "tile" (tile index) to the cell record.
func cell_at(x: float, y: float) -> Dictionary:
	if _layout.is_empty() or _tiles.is_empty():
		return {}
	var tile_width := float(_layout.get("tile_width", 0))
	var tile_height := float(_layout.get("tile_height", 0))
	var cell_width := float(_layout.get("cell_width", 0))
	var cell_height := float(_layout.get("cell_height", 0))
	var columns := int(_layout.get("tile_columns", 0))
	if tile_width <= 0.0 or tile_height <= 0.0 or cell_width <= 0.0 or cell_height <= 0.0 or columns <= 0:
		return {}
	if x < 0.0 or y < 0.0:
		return {}
	var tx := int(x / tile_width)
	var ty := int(y / tile_height)
	var tile_index := tx + ty * columns
	if tile_index < 0 or tile_index >= _tiles.size():
		return {}
	var cx := int(fmod(x, tile_width) / cell_width)
	var cy := int(fmod(y, tile_height) / cell_height)
	var tile: Dictionary = _tiles[tile_index]
	var cell: Variant = (tile.get("cells", {}) as Dictionary).get("%d_%d" % [cx, cy], null)
	if not (cell is Dictionary):
		return {}
	var result: Dictionary = (cell as Dictionary).duplicate(true)
	result["tile"] = tile_index
	result["encounter_difficulty"] = int(tile.get("encounter_difficulty", 0))
	return result


## The encounter frequency name for a moment of the day: "morning",
## "afternoon" or "night" (anything else falls back to "morning").
func chance_category_at(x: float, y: float, time_of_day: String = "morning") -> String:
	var cell := cell_at(x, y)
	var key := time_of_day if time_of_day in ["morning", "afternoon", "night"] else "morning"
	return String(cell.get(key, "None"))


## The encounter table record for a lookup code (e.g. "Den_D"), {} if unknown.
func table_by_code(code: String) -> Dictionary:
	var table: Variant = _tables.get(code, null)
	return (table as Dictionary).duplicate(true) if table is Dictionary else {}


## The raw [Encounter: Name] group record, {} if unknown.
func encounter_group(name: String) -> Dictionary:
	var group: Variant = _groups.get(name, null)
	return (group as Dictionary).duplicate(true) if group is Dictionary else {}


## One encounter roll at a worldmap position.
##
## `context` may carry: "level" (player level, default 1) and "globals"
## (Dictionary of world-state ints for If(Global(n)) checks). Entries whose
## condition cannot be evaluated from that context are skipped (counted in
## "condition_skipped"). Returns {} when nothing was encountered.
func roll_encounter(x: float, y: float, time_of_day: String,
		rng: RandomNumberGenerator, context: Dictionary = {}) -> Dictionary:
	if rng == null:
		return {}
	var category := chance_category_at(x, y, time_of_day)
	var chance := chance_percent(category)
	if chance <= 0:
		return {}
	if rng.randf() * 100.0 >= float(chance):
		return {}
	var cell := cell_at(x, y)
	var code := String(cell.get("table_code", ""))
	var table := table_by_code(code)
	if table.is_empty():
		return {}
	var eligible: Array = []
	var total := 0
	var skipped := 0
	for entry in table.get("entries", []):
		if not (entry is Dictionary):
			continue
		var chance_value := int(entry.get("chance", 0))
		if chance_value <= 0:
			continue
		var verdict := _evaluate_condition(String(entry.get("condition", "")), context)
		if verdict == 0:
			skipped += 1
			continue
		if verdict < 0:
			continue
		eligible.append(entry)
		total += chance_value
	if eligible.is_empty():
		return {}
	var pick := rng.randi_range(0, maxi(0, total - 1))
	var chosen: Dictionary = {}
	for entry in eligible:
		pick -= int((entry as Dictionary).get("chance", 0))
		if pick < 0:
			chosen = entry
			break
	if chosen.is_empty():
		chosen = eligible[eligible.size() - 1]
	var maps: Array = table.get("maps", [])
	var map_name: String = String(maps[rng.randi_range(0, maps.size() - 1)]) if not maps.is_empty() else ""
	return {
		"terrain": String(cell.get("terrain", "")),
		"table_code": code,
		"table_index": int(table.get("index", -1)),
		"chance_category": category,
		"group": String(chosen.get("group", "")),
		"count_min": int(chosen.get("count_min", 1)),
		"count_max": int(chosen.get("count_max", 1)),
		"special": bool(chosen.get("special", false)),
		"map_name": map_name,
		"encounter_difficulty": int(cell.get("encounter_difficulty", 0)),
		"condition_skipped": skipped,
	}


## Pick `count` critter pids for an encounter group, weighted by each type's
## Ratio. Dead-on-arrival types are skipped unless `include_dead` is set.
func roll_group_critters(name: String, count: int, rng: RandomNumberGenerator,
		include_dead: bool = false) -> Array[int]:
	var pids: Array[int] = []
	var group := encounter_group(name)
	var types: Array = group.get("types", [])
	var weighted: Array = []
	var total := 0
	for entry in types:
		if not (entry is Dictionary):
			continue
		if bool(entry.get("dead", false)) and not include_dead:
			continue
		var pid := int(entry.get("pid", 0))
		var ratio := int(entry.get("ratio", 0))
		if pid <= 0:
			continue
		var weight := ratio if ratio > 0 else 1
		weighted.append({"pid": pid, "weight": weight})
		total += weight
	if weighted.is_empty() or rng == null:
		return pids
	for _i in range(maxi(0, count)):
		var pick := rng.randi_range(0, maxi(0, total - 1))
		for entry in weighted:
			pick -= int((entry as Dictionary).get("weight", 0))
			if pick < 0:
				pids.append(int((entry as Dictionary).get("pid", 0)))
				break
	return pids


func _apply(doc: Dictionary) -> void:
	_layout = (doc.get("layout", {}) as Dictionary).duplicate(true) if doc.get("layout", null) is Dictionary else {}
	_frequencies = (doc.get("frequencies", {}) as Dictionary).duplicate(true) if doc.get("frequencies", null) is Dictionary else {}
	_areas = (doc.get("areas", []) as Array).duplicate(true) if doc.get("areas", null) is Array else []
	for record in _areas:
		if not (record is Dictionary):
			continue
		var name := String((record as Dictionary).get("name", ""))
		if name.is_empty():
			continue
		if not _areas_by_name.has(name):
			_areas_by_name[name] = []
		(_areas_by_name[name] as Array).append(record)
	_tiles = (doc.get("tiles", []) as Array).duplicate(true) if doc.get("tiles", null) is Array else []
	_tables = (doc.get("tables", {}) as Dictionary).duplicate(true) if doc.get("tables", null) is Dictionary else {}
	_groups = (doc.get("encounter_groups", {}) as Dictionary).duplicate(true) if doc.get("encounter_groups", null) is Dictionary else {}


func _reset() -> void:
	_source = ""
	_layout = {}
	_frequencies = {}
	_areas = []
	_areas_by_name = {}
	_tiles = []
	_tables = {}
	_groups = {}


## 1 = condition holds, -1 = it does not, 0 = cannot evaluate (skip entry).
## Supported: If(Player(Level) <op> N) and If(Global(n) <op> N) joined by
## " And " / " Or "; anything else (Rand, Time, Enctr, Player(<other stat>)) is
## not evaluated here.
func _evaluate_condition(condition: String, context: Dictionary) -> int:
	var text := condition.strip_edges()
	if text.is_empty():
		return 1
	var level := int(context.get("level", 1))
	var globals: Dictionary = context.get("globals", {}) if context.get("globals", {}) is Dictionary else {}
	var or_parts := text.split(" Or ")
	var and_results: Array[int] = []
	for part in or_parts:
		var sub := 1
		for clause in String(part).split(" And "):
			var verdict := _evaluate_clause(String(clause).strip_edges(), level, globals)
			if verdict < 0:
				sub = -1
				break
			if verdict == 0:
				sub = 0
		and_results.append(sub)
	if 1 in and_results:
		return 1
	if 0 in and_results:
		return 0
	return -1


func _evaluate_clause(clause: String, level: int, globals: Dictionary) -> int:
	var m := RegEx.create_from_string("^If\\((Player|Global)\\(([^)]*)\\)\\s*(<=|>=|==|<|>)\\s*(-?\\d+)\\)$").search(clause)
	if m == null:
		return 0
	var kind := m.get_string(1)
	var key := m.get_string(2).strip_edges()
	var op := m.get_string(3)
	var limit := int(m.get_string(4))
	var value := 0
	if kind == "Player":
		if key != "Level":
			return 0
		value = level
	else:
		if not key.is_valid_int():
			return 0
		if not globals.has(int(key)):
			return 0
		value = int(globals[int(key)])
	match op:
		"<": return 1 if value < limit else -1
		">": return 1 if value > limit else -1
		"<=": return 1 if value <= limit else -1
		">=": return 1 if value >= limit else -1
		"==": return 1 if value == limit else -1
	return 0
