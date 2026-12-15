extends SceneTree

## Verifies MapWorldContent end to end: map indexing, location map de-duplication,
## critter/item/exit collection with limits, square-to-world placement and the
## fail-soft paths (missing file, malformed JSON, wrong shape).
##
## The fixture is written to user:// so the test never depends on the licensed
## generated data being present (licensed_data/ is gitignored and CI will not
## have it).

const FIXTURE_PATH := "user://test_map_world_content_fixture.json"
const BROKEN_PATH := "user://test_map_world_content_broken.json"
const WRONG_SHAPE_PATH := "user://test_map_world_content_shape.json"
const MISSING_PATH := "user://test_map_world_content_absent_%d.json" % 987654322
## preload avoids depending on a rebuilt global class cache.
const MapWorldContent = preload("res://scripts/campaign/map_world_content.gd")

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

## Floor tiles of denbus1 elevation 0: tile id = index % 7 over the 100x100
## square grid, packed as big-endian uint16, gzip-compressed and
## base64-encoded like the generator writes them.
func _encoded_tiles() -> String:
	var raw := PackedByteArray()
	raw.resize(100 * 100 * 2)
	for i in range(100 * 100):
		var tile_id := i % 7
		raw[i * 2] = (tile_id >> 8) & 0xFF
		raw[i * 2 + 1] = tile_id & 0xFF
	return Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_GZIP))


func _fixture_text() -> String:
	var doc := {
		"source": "fixture.dat",
		"maps": {
			"denbus1": {
				"critters": [
					{"pid": 16777281, "x": 10, "y": 20, "elevation": 0, "rotation": 3, "inventory": []},
					{"pid": 16777282, "x": 30, "y": 40, "elevation": 0, "rotation": 0, "inventory": [{"pid": 41, "quantity": 1, "msg_id": 4100, "item_id": "item_msg_4100", "type": 3}]}
				],
				"items": [
					{"pid": 41, "x": 5, "y": 5, "elevation": 0, "rotation": 0, "quantity": 1, "msg_id": 4100, "item_id": "item_msg_4100"}
				],
				"exits": [
					{"pid": 83886097, "x": 50, "y": 50, "elevation": 0, "rotation": 0, "destination_map": 7,
					"destination_tile": 12345, "destination_elevation": 0, "destination_rotation": 0}
				],
				"walls": [
					{"elevation": 0, "y": 10, "x0": 20, "x1": 24},
					{"elevation": 0, "y": 11, "x0": 0, "x1": 1},
					{"elevation": 2, "y": 30, "x0": 5, "x1": 5}
				],
				"tiles": {"0": _encoded_tiles()}
			},
			"denbus2": {
				"critters": [
					{"pid": 16777283, "x": 60, "y": 70, "elevation": 1, "rotation": 1, "inventory": []}
				],
				"items": [],
				"exits": [],
				"walls": [
					{"elevation": 1, "y": 40, "x0": 7, "x1": 9}
				]
			}
		}
	}
	return JSON.stringify(doc)

func _initialize() -> void:
	await process_frame

	_write(FIXTURE_PATH, _fixture_text())
	_write(BROKEN_PATH, "{\"maps\": { \"denbus1\": ")
	_write(WRONG_SHAPE_PATH, "{\"unrelated\": 1}")

	# --- happy path ---------------------------------------------------------
	var content := MapWorldContent.new().load_from(FIXTURE_PATH)
	_check("fixture loaded", not content.is_empty())
	_check("fixture count is 2", content.count() == 2)
	_check("fixture source recorded", content.get_source() == FIXTURE_PATH)

	_check("has_map is case-insensitive", content.has_map("DENBUS1"))
	_check("unknown map is absent", not content.has_map("nowhere"))
	var denbus1: Dictionary = content.get_map("denbus1")
	_check("get_map returns critters", (denbus1.get("critters", []) as Array).size() == 2)
	_check("get_map returns items", (denbus1.get("items", []) as Array).size() == 1)
	_check("get_map returns exits", (denbus1.get("exits", []) as Array).size() == 1)
	_check("unknown map returns {}", content.get_map("nowhere").is_empty())
	(denbus1.get("critters") as Array).clear()
	_check("get_map returns a copy", (content.get_map("denbus1").get("critters", []) as Array).size() == 2)

	# --- location helpers ---------------------------------------------------
	var location := {"id": "denbus", "maps": ["denbus1", "denbus2", "denbus1"]}
	var maps: Array = content.get_location_maps(location)
	_check("location maps de-duplicated", maps == ["denbus1", "denbus2"])
	_check("location without maps yields none", content.get_location_maps({"id": "x"}).is_empty())

	var critters: Array = content.collect_critters(location)
	_check("collect_critters merges maps", critters.size() == 3)
	_check("collect_critters tags the map", str(critters[0].get("map", "")) == "denbus1" and str(critters[2].get("map", "")) == "denbus2")
	_check("collect_critters keeps inventory", int((critters[1].get("inventory", []) as Array).size()) == 1)
	_check("collect_critters keeps inventory item_id",
		str(((critters[1].get("inventory", []) as Array)[0] as Dictionary).get("item_id", "")) == "item_msg_4100")
	_check("collect_critters limit", content.collect_critters(location, 2).size() == 2)
	_check("collect_critters elevation filter", content.collect_critters(location, 0, 0).size() == 2)
	_check("collect_critters elevation 1", content.collect_critters(location, 0, 1).size() == 1)
	_check("collect_critters elevation without records", content.collect_critters(location, 0, 2).is_empty())
	_check("collect_items elevation filter keeps ground items",
		content.collect_items(location, 0, 0).size() == content.collect_items(location).size())
	_check("collect_items elevation 1 is empty", content.collect_items(location, 0, 1).is_empty())
	_check("collect_items merges maps", content.collect_items(location).size() == 1)
	_check("collect_items keeps item_id", str(content.collect_items(location)[0].get("item_id", "")) == "item_msg_4100")
	_check("collect_exits merges maps", content.collect_exits(location).size() == 1)
	var walls: Array = content.collect_walls(location)
	_check("collect_walls merges maps", walls.size() == 4)
	_check("collect_walls tags the map", str(walls[0].get("map", "")) == "denbus1" and str(walls[3].get("map", "")) == "denbus2")
	_check("collect_walls keeps runs", int(walls[0].get("x0", -1)) == 20 and int(walls[0].get("x1", -1)) == 24)
	_check("collect_walls elevation filter", content.collect_walls(location, 0).size() == 2)
	_check("collect_walls elevation 1", content.collect_walls(location, 1).size() == 1)
	_check("collect_walls elevation 2", content.collect_walls(location, 2).size() == 1)
	_check("collect_walls elevation without runs", content.collect_walls(location, 3).is_empty())
	_check("collect on unknown map is empty", content.collect_critters({"id": "x", "maps": ["nowhere"]}).is_empty())

	# --- floor tiles --------------------------------------------------------
	var tiles: PackedInt32Array = content.get_tile_ids("denbus1", 0)
	_check("get_tile_ids decodes the grid", tiles.size() == 10000)
	_check("get_tile_ids keeps ids", tiles[0] == 0 and tiles[5] == 5 and tiles[7] == 0 and tiles[10000 - 1] == 9999 % 7)
	_check("get_tile_ids missing elevation", content.get_tile_ids("denbus1", 1).is_empty())
	_check("get_tile_ids unknown map", content.get_tile_ids("nowhere", 0).is_empty())
	_check("get_tile_ids without tiles", content.get_tile_ids("denbus2", 0).is_empty())

	# --- hex placement ------------------------------------------------------
	var size := Vector2(1000.0, 500.0)
	_check("hex (0,0) is the origin", MapWorldContent.hex_to_world(0, 0, size) == Vector2.ZERO)
	_check("hex (100,100) is the centre",
		MapWorldContent.hex_to_world(100, 100, size) == Vector2(500.0, 250.0))
	var corner: Vector2 = MapWorldContent.hex_to_world(199, 199, size)
	_check("hex (199,199) stays inside", corner.x < size.x and corner.y < size.y)

	# --- fail-soft paths ----------------------------------------------------
	var missing := MapWorldContent.new().load_from(MISSING_PATH)
	_check("missing file loads empty", missing.is_empty())
	_check("missing file source is empty", missing.get_source() == "")
	_check("missing file count is 0", missing.count() == 0)

	var broken := MapWorldContent.new().load_from(BROKEN_PATH)
	_check("malformed JSON loads empty", broken.is_empty())

	var wrong := MapWorldContent.new().load_from(WRONG_SHAPE_PATH)
	_check("wrong shape loads empty", wrong.is_empty())
	_check("wrong shape does not crash lookups", wrong.get_map("denbus1").is_empty())

	print("RESULT: passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
