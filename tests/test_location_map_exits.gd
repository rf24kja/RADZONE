extends SceneTree

## Verifies the MAP exit grid support of LocationScene: markers are built from
## the map exit data with hex-tile placement, interaction emits the destination,
## empty destinations are ignored and set_map_exits replaces old markers.

## preload avoids depending on a rebuilt global class cache.
const LocationScene = preload("res://scripts/campaign/location_scene.gd")

var _passed := 0
var _failed := 0


func _check(label: String, ok: bool) -> void:
	if ok:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		print("FAIL: ", label)


func _init() -> void:
	var scene = LocationScene.new()
	get_root().add_child(scene)

	scene.configure({"id": "denbus", "maps": ["denbus1", "denbus2"]}, {})
	scene.set_map_exits([
		{"x": 0, "y": 0, "destination_stem": "denbus2", "destination_tile": 12345, "destination_elevation": 1},
		{"x": 100, "y": 100, "destination_stem": "denbus1", "destination_tile": 0},
		{"x": 5, "y": 5, "destination_stem": "", "destination_tile": 0},
		{"x": 10, "y": 10, "destination_stem": "", "destination_map": -2},
		{"x": 12, "y": 12, "destination_stem": "", "destination_map": -1, "destination_tile": 7},
		{"x": 14, "y": 14, "destination_stem": "", "destination_map": 42, "destination_tile": 9},
	])

	var destinations: Array = scene.get_map_exit_destinations()
	_check("markers built for resolved exits and special exits", destinations.size() == 4)
	_check("destinations kept in order", destinations == ["denbus2", "denbus1", "", ""])
	_check("world map exit marker placed",
		scene.get_node_or_null("MapExits/MapExit_3") != null
		and str(scene.get_node("MapExits/MapExit_3/Label").text) == "-> мир")
	_check("town map exit marker placed",
		scene.get_node_or_null("MapExits/MapExit_4") != null
		and str(scene.get_node("MapExits/MapExit_4/Label").text) == "-> город")
	_check("unresolved plain map exit has no marker", scene.get_node_or_null("MapExits/MapExit_5") == null)

	var received: Array = []
	scene.map_exit_interacted.connect(func(stem: String, tile: int, elevation: int, map_index: int) -> void: received.append([stem, tile, elevation, map_index]))
	scene.interact_map_exit(0)
	_check("interaction emits destination",
		received.size() == 1 and received[0][0] == "denbus2" and received[0][1] == 12345)
	_check("interaction emits destination elevation", received.size() == 1 and received[0][2] == 1)

	scene.interact_map_exit(1)
	_check("missing elevation defaults to 0", received.size() == 2 and received[1][2] == 0)

	scene.interact_map_exit(2)
	_check("empty destination does not emit", received.size() == 2)
	scene.interact_map_exit(-1)
	scene.interact_map_exit(99)
	_check("out of range is ignored", received.size() == 2)

	scene.interact_map_exit(3)
	_check("world map exit emits its map index",
		received.size() == 3 and received[2][0] == "" and received[2][3] == -2)
	scene.interact_map_exit(4)
	_check("town map exit emits tile and map index",
		received.size() == 4 and received[3][1] == 7 and received[3][3] == -1)
	scene.interact_map_exit(5)
	_check("unresolved plain map exit does not emit", received.size() == 4)

	var marker := scene.get_node_or_null("MapExits/MapExit_1")
	_check("marker placed on the hex grid",
		marker != null and marker.position == Vector2(640.0, 360.0))

	scene.set_map_exits([])
	_check("set_map_exits([]) clears markers", scene.get_map_exit_destinations().is_empty())

	scene.configure({"id": "empty"}, {})
	_check("reconfigure keeps map exits cleared", scene.get_map_exit_destinations().is_empty())

	print("RESULT: passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
