extends SceneTree

## Verifies the MAP wall support of LocationScene: wall runs become dark
## rectangles, the hex-grid geometry is exact, malformed entries are ignored
## and set_map_walls replaces old walls.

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

	scene.configure({"id": "denbus", "maps": ["denbus1"]}, {"width": 1280, "height": 720})
	scene.set_map_walls([
		{"y": 10, "x0": 20, "x1": 24, "elevation": 0},
		{"y": 12, "x0": 0, "x1": 0, "elevation": 0},
		{"y": 199, "x0": 199, "x1": 199, "elevation": 1},
	])

	_check("MapWalls container exists", scene.get_node_or_null("MapWalls") != null)
	_check("one visual per wall run", scene.get_wall_count() == 3)
	var visuals := scene.get_node("MapWalls")
	var visual_count := 0
	for child in visuals.get_children():
		if child is ColorRect:
			visual_count += 1
	_check("walls are drawn as rectangles", visual_count == 3)

	var rect: Rect2 = scene.wall_rect({"y": 10, "x0": 20, "x1": 24}, Vector2(1280, 720))
	_check("wall rect position on the hex grid", rect.position == Vector2(128.0, 36.0))
	_check("wall rect spans the run", is_equal_approx(rect.size.x, 32.0) and is_equal_approx(rect.size.y, 3.6))

	var edge: Rect2 = scene.wall_rect({"y": 199, "x0": 199, "x1": 199}, Vector2(1280, 720))
	_check("edge wall rect stays on the playfield",
		is_equal_approx(edge.position.x, 1273.6) and is_equal_approx(edge.position.y, 716.4))
	_check("single hex wall rect is one cell wide", is_equal_approx(edge.size.x, 6.4))

	var first := visuals.get_child(0) as ColorRect
	_check("visual placed on the wall rect",
		first != null and first.position == Vector2(128.0, 36.0)
		and is_equal_approx(first.size.x, 32.0) and is_equal_approx(first.size.y, 3.6))

	scene.set_map_walls([{"y": 1, "x0": 1, "x1": 2}, "garbage", {"y": 2, "x0": 5, "x1": 4}])
	_check("set_map_walls replaces the old walls", scene.get_wall_count() == 1)

	scene.set_map_walls([])
	_check("set_map_walls([]) clears walls", scene.get_wall_count() == 0)

	scene.set_map_walls([{"y": 3, "x0": 3, "x1": 3}])
	scene.configure({"id": "empty"}, {})
	_check("reconfigure keeps walls cleared", scene.get_wall_count() == 0)

	print("RESULT: passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
