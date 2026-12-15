class_name MapWorldContent
extends RefCounted

## Optional adapter for licensed_data/generated/map_world_content.json.
##
## The JSON is produced by `scripts/tools/gen_map_world_content.py`, which walks
## every `maps\*.MAP` entry of the retail master.dat with
## `scripts/tools/map_parser.py`. It lives in a GITIGNORED directory, so it may
## simply not exist: every entry point here is fail-soft and returns empty
## collections instead of pushing an error.
##
## Record shape written by the generator:
##   { "source": "master.dat",
##     "maps": {
##       "denbus1": {
##         "critters": [{"pid": 16777281, "x": 12, "y": 40, "elevation": 0,
##                       "rotation": 3, "inventory": [{"pid": .., "quantity": 1}]}],
##         "items":    [{"pid": .., "x": .., "y": .., "elevation": ..,
##                       "rotation": .., "quantity": 1}],
##         "exits":    [{"pid": .., "x": .., "y": .., "elevation": ..,
##                       "rotation": .., "destination_map": 7,
##                       "destination_tile": .., "destination_elevation": ..,
##                       "destination_rotation": ..}] } } }
##
## Map ids are the lower-cased file stems ("denbus1"), exactly what
## locations.json lists in each location's "maps" array.

## Packaged copy of the generated data (gitignored, bundled at build time).
const DEFAULT_PATH := "res://licensed_data/generated/map_world_content.json"
## Same data staged under user:// by a dev run of the generator.
const FALLBACK_USER_PATH := "user://fallout2_data/map_world_content.json"

## Squares per map axis (map_defs.h SQUARE_GRID_WIDTH/SQUARE_GRID_HEIGHT).
const SQUARE_GRID_SIZE := 100
## Hex tiles per map axis (map_defs.h HEX_GRID_WIDTH) - object positions.
const HEX_GRID_WIDTH := 200

## Where the last successful load actually read from ("" when unavailable).
var _source: String = ""
var _maps: Dictionary = {}


## Load the map content table. `path` overrides discovery entirely (used by
## tests and by callers that stage the JSON somewhere unusual). Returns self
## so the call can be chained: `var content := MapWorldContent.new().load_from()`.
func load_from(path: String = "") -> MapWorldContent:
	_source = ""
	_maps = {}
	var candidates: Array[String] = []
	if not path.strip_edges().is_empty():
		candidates.append(path)
	else:
		candidates.append(DEFAULT_PATH)
		candidates.append(FALLBACK_USER_PATH)

	for candidate in candidates:
		if not FileAccess.file_exists(candidate):
			continue
		var parsed: Variant = _read_json(candidate)
		if not (parsed is Dictionary):
			continue
		var maps: Variant = (parsed as Dictionary).get("maps", null)
		if not (maps is Dictionary) or (maps as Dictionary).is_empty():
			continue
		_maps = (maps as Dictionary).duplicate(true)
		_source = candidate
		break
	return self


## True when no usable map content could be loaded.
func is_empty() -> bool:
	return _maps.is_empty()


## Number of map entries loaded.
func count() -> int:
	return _maps.size()


## Where the last successful load actually read from ("" when unavailable).
func get_source() -> String:
	return _source


## True when content for `map_name` (case-insensitive) is loaded.
func has_map(map_name: String) -> bool:
	return _maps.has(_normalize_map_id(map_name))


## Content of one map as a dictionary with "critters"/"items"/"exits"
## arrays; an empty dictionary when the map is unknown.
func get_map(map_name: String) -> Dictionary:
	var entry: Variant = _maps.get(_normalize_map_id(map_name), null)
	if entry is Dictionary:
		return (entry as Dictionary).duplicate(true)
	return {}


## Floor tile ids of one map elevation (SQUARE_GRID_SIZE x SQUARE_GRID_SIZE,
## row-major), decoded from the gzip-compressed base64 grid. Empty when the
## map has no squares.
func get_tile_ids(map_name: String, elevation: int) -> PackedInt32Array:
	var entry: Variant = _maps.get(_normalize_map_id(map_name), null)
	if not (entry is Dictionary):
		return PackedInt32Array()
	var tiles: Variant = (entry as Dictionary).get("tiles", {})
	if not (tiles is Dictionary):
		return PackedInt32Array()
	var encoded := str((tiles as Dictionary).get(str(elevation), ""))
	if encoded.is_empty():
		return PackedInt32Array()
	var raw := Marshalls.base64_to_raw(encoded)
	if raw.is_empty():
		return PackedInt32Array()
	var expected := SQUARE_GRID_SIZE * SQUARE_GRID_SIZE * 2
	var packed := raw.decompress_dynamic(expected, FileAccess.COMPRESSION_GZIP)
	if packed.size() < expected:
		return PackedInt32Array()
	var result := PackedInt32Array()
	result.resize(SQUARE_GRID_SIZE * SQUARE_GRID_SIZE)
	for i in range(result.size()):
		result[i] = (packed[i * 2] << 8) | packed[i * 2 + 1]
	return result


## Unique, lower-cased map ids of a location, in their original order.
## locations.json repeats some maps ("denbus1", "denbus2", "denbus1", ...).
func get_location_maps(location: Dictionary) -> Array:
	var result: Array = []
	var raw: Variant = location.get("maps", [])
	if not (raw is Array):
		return result
	for entry in raw:
		var map_id := _normalize_map_id(str(entry))
		if map_id.is_empty() or result.has(map_id):
			continue
		result.append(map_id)
	return result


## All critter records of a location's maps, tagged with their map id.
## `limit` > 0 caps the result and `elevation` >= 0 keeps only records on
## that MAP elevation (0..2).
func collect_critters(location: Dictionary, limit: int = 0, elevation: int = -1) -> Array:
	return _collect(location, "critters", limit, elevation)


## All ground item records of a location's maps, tagged with their map id.
func collect_items(location: Dictionary, limit: int = 0, elevation: int = -1) -> Array:
	return _collect(location, "items", limit, elevation)


## All exit grid records of a location's maps, tagged with their map id.
func collect_exits(location: Dictionary) -> Array:
	return _collect(location, "exits", 0)


## All wall runs of a location's maps, tagged with their map id. `elevation`
## >= 0 keeps only runs on that MAP elevation (0..2).
func collect_walls(location: Dictionary, elevation: int = -1) -> Array:
	return _collect(location, "walls", 0, elevation)


## Hex-grid tile coordinates (0..199 on each axis, the MAP object `tile`
## space) to a world-space position on a playfield of `world_size`.
static func hex_to_world(x: int, y: int, world_size: Vector2) -> Vector2:
	var cell := Vector2(float(x) / float(HEX_GRID_WIDTH), float(y) / float(HEX_GRID_WIDTH))
	return Vector2(cell.x * world_size.x, cell.y * world_size.y)


func _collect(location: Dictionary, key: String, limit: int, elevation: int = -1) -> Array:
	var result: Array = []
	for map_id in get_location_maps(location):
		var entry: Variant = _maps.get(map_id, null)
		if not (entry is Dictionary):
			continue
		var records: Variant = (entry as Dictionary).get(key, [])
		if not (records is Array):
			continue
		for record in records:
			if not (record is Dictionary):
				continue
			if elevation >= 0 and int((record as Dictionary).get("elevation", 0)) != elevation:
				continue
			var tagged: Dictionary = (record as Dictionary).duplicate(true)
			tagged["map"] = map_id
			result.append(tagged)
			if limit > 0 and result.size() >= limit:
				return result
	return result


static func _normalize_map_id(map_name: String) -> String:
	return map_name.strip_edges().to_lower()


## Parse a JSON file; returns null for unreadable or malformed input.
static func _read_json(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		return null
	return json.data
