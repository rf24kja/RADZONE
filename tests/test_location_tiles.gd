extends SceneTree

## Verifies the MAP floor tile support of LocationScene: the tile grid becomes
## one texture pixel per hex, colours are deterministic, and set_map_tiles
## replaces or clears the old floor.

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


func _tile_ids() -> PackedInt32Array:
	var ids := PackedInt32Array()
	ids.resize(100 * 100)
	for i in range(ids.size()):
		ids[i] = i % 7
	return ids


func _init() -> void:
	var scene = LocationScene.new()
	get_root().add_child(scene)

	scene.configure({"id": "denbus", "maps": ["denbus1"]}, {"width": 1280, "height": 720})
	_check("no floor before tiles are set", not scene.has_map_tiles())
	scene.set_map_tiles(_tile_ids())

	_check("MapTiles sprite exists", scene.has_map_tiles())
	var sprite := scene.get_node_or_null("MapTiles") as Sprite2D
	_check("floor is a sprite", sprite != null)
	_check("floor texture is 100x100", sprite != null and sprite.texture != null
		and sprite.texture.get_width() == 100 and sprite.texture.get_height() == 100)
	_check("floor scaled to the map", sprite != null
		and is_equal_approx(sprite.scale.x, 12.8) and is_equal_approx(sprite.scale.y, 7.2))
	_check("floor drawn behind markers", sprite != null and sprite.z_index < 0)

	var image: Image = sprite.texture.get_image() if sprite != null else null
	_check("tile 0 stays transparent", image != null and image.get_pixel(0, 0).a == 0.0)
	_check("tile 5 is coloured", image != null and image.get_pixel(5, 0).a > 0.0)
	_check("tile colour is deterministic", LocationScene.tile_color(5) == LocationScene.tile_color(5)
		and LocationScene.tile_color(5) != LocationScene.tile_color(6))

	var ids := _tile_ids()
	ids[5] = 0
	scene.set_map_tiles(ids)
	var replacement := scene.get_node_or_null("MapTiles") as Sprite2D
	var replaced_image: Image = replacement.texture.get_image() if replacement != null and replacement.texture != null else null
	_check("set_map_tiles replaces the floor", replaced_image != null
		and replaced_image.get_pixel(5, 0).a == 0.0)

	scene.set_map_tiles(PackedInt32Array())
	_check("set_map_tiles([]) clears the floor", not scene.has_map_tiles())

	scene.set_map_tiles(_tile_ids())
	scene.configure({"id": "empty"}, {})
	_check("reconfigure keeps tiles cleared", not scene.has_map_tiles())

	print("RESULT: passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
