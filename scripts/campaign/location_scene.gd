class_name LocationScene
extends Node2D

## Builds a REAL playable 2D scene from flexible importer map data.
##
## Expected (all keys optional, defaults are headless-safe):
## {
##   width: int, height: int,
##   tiles:    [ {x,y,w,h,color} | [x,y,w,h] | {position:[x,y]} ],
##   critters: [ {id,x,y} | "critter_id" ],
##   items:    [ {id,x,y} | "item_id" ],
##   scenery:  [ {id,x,y,w,h,color} ],
##   exits:    [ {to/id,x,y,label,requires} | "location_id" ]
## }
##
## No textures are loaded — ColorRect markers and simple collision shapes work
## in a headless SceneTree with no renderer dependency. Even with no markers
## the result is non-empty: ground + boundary + spawn + a fallback exit.

signal exit_interacted(to_id: String)
signal map_exit_interacted(destination_stem: String, destination_tile: int, destination_elevation: int, destination_map: int)

const DEFAULT_WIDTH := 1280.0
const DEFAULT_HEIGHT := 720.0
const MAX_MARKERS := 256  # guard against bloated/garbage map data
const MAX_WALLS := 4096
const WALL_COLOR := Color(0.13, 0.13, 0.16, 0.92)
## map_defs.h HEX_GRID_WIDTH - MAP object coordinates run over 200x200 tiles.
const HEX_GRID_WIDTH := 200
## map_defs.h SQUARE_GRID_WIDTH/HEIGHT - the floor square grid is 100x100.
const SQUARE_GRID_SIZE := 100

var location: Dictionary = {}
var map_data: Dictionary = {}
var world_map: Node = null
## MAP exit grids of the current map: [{x, y, destination_stem, destination_tile}].
var map_exits: Array = []
## MAP wall runs of the current map: [{y, x0, x1, elevation}].
var map_walls: Array = []
## MAP floor tile ids of the current elevation (200x200 hexes), empty when unknown.
var map_tiles: PackedInt32Array = PackedInt32Array()

var _built: bool = false


func configure(p_location: Dictionary, p_map_data: Dictionary) -> void:
	location = p_location.duplicate(true)
	map_data = p_map_data.duplicate(true)
	_clear_built_children()
	_build()
	_built = true


func set_world_map(pm: Node) -> void:
	world_map = pm


func is_configured() -> bool:
	return _built


func _clear_built_children() -> void:
	# Free immediately so freshly rebuilt nodes can reuse canonical names
	# (Ground, PlayerSpawn, ...). queue_free() defers removal, causing Godot
	# to auto-rename same-named new children to "Ground2" etc.
	for child in get_children():
		child.free()


func _num(v: Variant, fallback: float = 0.0) -> float:
	if v == null:
		return fallback
	if v is float or v is int:
		return float(v)
	if v is String and (v as String).is_valid_float():
		return float(v)
	return fallback


func _str(v: Variant) -> String:
	if v == null:
		return ""
	return v if v is String else str(v)


func _color(v: Variant, default: Color) -> Color:
	if v is Color:
		return v
	if v is String:
		var c := Color.html(str(v))
		return c
	return default


func _build() -> void:
	var width := maxf(1.0, _num(map_data.get("width", DEFAULT_WIDTH), DEFAULT_WIDTH))
	var height := maxf(1.0, _num(map_data.get("height", DEFAULT_HEIGHT), DEFAULT_HEIGHT))

	# 1. Ground — a real ColorRect sized to the map.
	var ground := ColorRect.new()
	ground.name = "Ground"
	ground.color = _color(map_data.get("ground_color", "#3b3a32"), Color(0.23, 0.23, 0.20))
	ground.position = Vector2.ZERO
	ground.size = Vector2(width, height)
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ground.z_index = -2
	add_child(ground)

	# 2. Collision boundary — StaticBody2D with a rectangular shape.
	var boundary := StaticBody2D.new()
	boundary.name = "Boundary"
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(width, height)
	shape.shape = rect
	shape.position = Vector2(width / 2.0, height / 2.0)
	boundary.add_child(shape)
	add_child(boundary)

	# 3. Player spawn point — prefer explicit spawn, else map center-left.
	var spawn := Node2D.new()
	spawn.name = "PlayerSpawn"
	var sx := _num(map_data.get("spawn_x", map_data.get("spawn", {}).get("x", 0.0)) if map_data.get("spawn", null) is Dictionary else map_data.get("spawn_x", 0.0), 0.0)
	var sy := _num(map_data.get("spawn_y", 0.0), 0.0)
	if map_data.get("spawn", null) is Dictionary:
		var sp: Dictionary = map_data["spawn"]
		sx = _num(sp.get("x", sx), sx)
		sy = _num(sp.get("y", sy), sy)
	spawn.position = Vector2(sx, sy)
	add_child(spawn)

	# 4. Tiles / scenery / critters / items as simple colored markers.
	_make_markers("Tiles", map_data.get("tiles", []), Color(0.35, 0.30, 0.22), width, height, true)
	_make_markers("Scenery", map_data.get("scenery", []), Color(0.40, 0.38, 0.30), width, height, false)
	_make_markers("Critters", map_data.get("critters", location.get("npcs", [])), Color(0.75, 0.25, 0.20), width, height, false)
	_make_markers("Items", map_data.get("items", location.get("items", [])), Color(0.85, 0.75, 0.30), width, height, false)

	# 5. Exit markers — interactive areas that travel through WorldMap.
	var exits: Array = []
	var raw_exits: Variant = map_data.get("exits", location.get("exits", []))
	if raw_exits is Array:
		exits = raw_exits
	elif raw_exits is Dictionary:
		exits = [raw_exits]
	var used := 0
	for i in range(exits.size()):
		if used >= MAX_MARKERS:
			break
		var entry: Variant = exits[i]
		var to_id := ""
		var px := width - 60.0
		var py := height / 2.0 + (i - exits.size() / 2.0) * 48.0
		var label_text := ""
		if entry is Dictionary:
			var ed: Dictionary = entry
			to_id = _str(ed.get("to", ed.get("id", ed.get("target", ""))))
			px = _num(ed.get("x", px), px)
			py = _num(ed.get("y", py), py)
			label_text = _str(ed.get("label", ed.get("name", to_id)))
		else:
			to_id = _str(entry)
			label_text = to_id
		if label_text.is_empty():
			label_text = "EXIT " + str(i + 1)
		_make_exit(to_id, label_text, Vector2(px, py), used)
		used += 1

	# Fallback: never produce an empty world graph marker set.
	if exits.is_empty():
		_make_exit("", "EXIT", Vector2(width - 60.0, height / 2.0), 0)

	# 6. MAP exit grids of this map (hex tile positions from the MAP data).
	_make_map_exit_markers(width, height)


func _make_markers(group_name: String, entries: Variant, default_color: Color, width: float, height: float, use_tiles: bool) -> void:
	if not (entries is Array):
		return
	var root := Node2D.new()
	root.name = group_name
	add_child(root)
	var count := 0
	for entry in entries:
		if count >= MAX_MARKERS:
			break
		var x := 0.0
		var y := 0.0
		var w := 24.0
		var h := 24.0
		var col := default_color
		if entry is Dictionary:
			var d: Dictionary = entry
			x = _num(d.get("x", d.get("position_x", 0.0)), 0.0)
			y = _num(d.get("y", d.get("position_y", 0.0)), 0.0)
			if d.get("position", null) is Array and (d["position"] as Array).size() >= 2:
				x = _num((d["position"] as Array)[0], x)
				y = _num((d["position"] as Array)[1], y)
			if use_tiles:
				w = _num(d.get("w", d.get("width", w)), w)
				h = _num(d.get("h", d.get("height", h)), h)
				col = _color(d.get("color", col), col)
		elif entry is Array and (entry as Array).size() >= 2:
			x = _num((entry as Array)[0], 0.0)
			y = _num((entry as Array)[1], 0.0)
			if use_tiles and (entry as Array).size() >= 4:
				w = _num((entry as Array)[2], w)
				h = _num((entry as Array)[3], h)
		x = clampf(x, 0.0, maxf(0.0, width - w))
		y = clampf(y, 0.0, maxf(0.0, height - h))
		var marker := ColorRect.new()
		marker.name = "%s_%d" % [group_name, count]
		marker.color = col
		marker.position = Vector2(x, y)
		marker.size = Vector2(w, h)
		marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(marker)
		count += 1


func _make_exit(to_id: String, label_text: String, pos: Vector2, index: int) -> void:
	var exit := Area2D.new()
	exit.name = "Exit_%d" % index
	exit.position = pos
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(48.0, 48.0)
	shape.shape = rect
	exit.add_child(shape)
	var label := Label.new()
	label.name = "Label"
	label.text = label_text
	label.position = Vector2(-40.0, 32.0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	exit.add_child(label)
	exit.set_meta("to_id", to_id)
	exit.connect("input_event", Callable(self, "_on_exit_input").bind(to_id))
	add_child(exit)


func _on_exit_input(_viewport: Object, _event: Object, _shape_idx: int, to_id: String) -> void:
	interact_exit(to_id)


## Programmatic interaction hook (also used by mobile controls / tests).
func interact_exit(to_id: String) -> void:
	if to_id.is_empty():
		return
	exit_interacted.emit(to_id)
	if world_map != null and is_instance_valid(world_map) and world_map.has_method("travel_to"):
		world_map.call("travel_to", to_id)


func get_exit_ids() -> Array:
	var result: Array = []
	for child in get_children():
		if child is Area2D and child.has_meta("to_id"):
			result.append(str(child.get_meta("to_id")))
	return result


## Replaces the MAP exit grid markers (called by CampaignRoot with the exits
## of the map currently shown).
func set_map_exits(entries: Array) -> void:
	map_exits = entries
	if not _built:
		return
	var container := get_node_or_null("MapExits")
	if container != null:
		container.free()
	_make_map_exit_markers(
		maxf(1.0, _num(map_data.get("width", DEFAULT_WIDTH), DEFAULT_WIDTH)),
		maxf(1.0, _num(map_data.get("height", DEFAULT_HEIGHT), DEFAULT_HEIGHT)))


const WORLD_MAP_EXIT := -2
const TOWN_MAP_EXIT := -1
## Default when an exit entry carries no destination map index.
const NO_MAP_EXIT := -3


## Exit grids that leave the local maps: world map (-2, and 0 by the
## original rules) and town map (-1).
static func is_special_exit(destination_map: int) -> bool:
	return destination_map == 0 or destination_map == TOWN_MAP_EXIT or destination_map == WORLD_MAP_EXIT


func _make_map_exit_markers(width: float, height: float) -> void:
	var used := 0
	for i in range(map_exits.size()):
		if used >= MAX_MARKERS:
			break
		var entry: Variant = map_exits[i]
		if not (entry is Dictionary):
			continue
		var ed: Dictionary = entry
		var destination := _str(ed.get("destination_stem", ""))
		var destination_map := int(ed.get("destination_map", NO_MAP_EXIT))
		# Exit grids with a special destination (world map -2/0, town map -1)
		# are worth a marker even when no map stem resolves.
		if destination.is_empty() and not is_special_exit(destination_map):
			continue
		var pos := Vector2(
			clampf(_num(ed.get("x", 0), 0.0) / float(HEX_GRID_WIDTH), 0.0, 1.0) * width,
			clampf(_num(ed.get("y", 0), 0.0) / float(HEX_GRID_WIDTH), 0.0, 1.0) * height
		)
		_make_map_exit(destination, int(ed.get("destination_tile", 0)),
			int(ed.get("destination_elevation", 0)), destination_map, pos, i)
		used += 1


func _make_map_exit(destination: String, destination_tile: int, destination_elevation: int, destination_map: int, pos: Vector2, index: int) -> void:
	var container := get_node_or_null("MapExits")
	if container == null:
		container = Node2D.new()
		container.name = "MapExits"
		add_child(container)
	var exit := Area2D.new()
	exit.name = "MapExit_%d" % index
	exit.position = pos
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(64.0, 64.0)
	shape.shape = rect
	exit.add_child(shape)
	var label := Label.new()
	label.name = "Label"
	label.text = "-> " + _map_exit_label(destination, destination_map)
	label.position = Vector2(-40.0, 32.0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	exit.add_child(label)
	exit.set_meta("destination_stem", destination)
	exit.set_meta("destination_tile", destination_tile)
	exit.set_meta("destination_elevation", destination_elevation)
	exit.set_meta("destination_map", destination_map)
	exit.connect("input_event", Callable(self, "_on_map_exit_input").bind(index))
	container.add_child(exit)


func _map_exit_label(destination: String, destination_map: int) -> String:
	if not destination.is_empty():
		return destination
	if destination_map == TOWN_MAP_EXIT:
		return "город"
	if destination_map == 0 or destination_map == WORLD_MAP_EXIT:
		return "мир"
	return "map %d" % destination_map


func _on_map_exit_input(_viewport: Object, _event: Object, _shape_idx: int, index: int) -> void:
	interact_map_exit(index)


## Programmatic interaction hook for MAP exit grids (mobile controls / tests).
func interact_map_exit(index: int) -> void:
	if index < 0 or index >= map_exits.size():
		return
	var entry: Variant = map_exits[index]
	if not (entry is Dictionary):
		return
	var destination := _str((entry as Dictionary).get("destination_stem", ""))
	var destination_map := int((entry as Dictionary).get("destination_map", NO_MAP_EXIT))
	if destination.is_empty() and not is_special_exit(destination_map):
		return
	map_exit_interacted.emit(destination,
		int((entry as Dictionary).get("destination_tile", 0)),
		int((entry as Dictionary).get("destination_elevation", 0)),
		destination_map)


func get_map_exit_destinations() -> Array:
	var result: Array = []
	var container := get_node_or_null("MapExits")
	if container == null:
		return result
	for child in container.get_children():
		if child is Area2D and child.has_meta("destination_stem"):
			result.append(str(child.get_meta("destination_stem")))
	return result


## Wall runs (merged hex rows from the MAP wall objects): each entry is
## { y, x0, x1, elevation } in hex-grid coordinates. Draws dark rectangles so
## buildings read like a floor plan. Visual only: the free 2D player is far
## larger than one hex, so hex-thin solid walls would trap it (solid walls
## need hex-locked movement first).
func set_map_walls(entries: Array) -> void:
	map_walls = entries
	if not _built:
		return
	var container := get_node_or_null("MapWalls")
	if container != null:
		container.free()
	var width := maxf(1.0, _num(map_data.get("width", DEFAULT_WIDTH), DEFAULT_WIDTH))
	var height := maxf(1.0, _num(map_data.get("height", DEFAULT_HEIGHT), DEFAULT_HEIGHT))
	var root := Node2D.new()
	root.name = "MapWalls"
	add_child(root)
	var used := 0
	for entry in map_walls:
		if used >= MAX_WALLS:
			break
		if not (entry is Dictionary):
			continue
		if int((entry as Dictionary).get("x1", (entry as Dictionary).get("x0", 0))) < int((entry as Dictionary).get("x0", 0)):
			continue
		var rect := wall_rect(entry, Vector2(width, height))
		if rect.size.x <= 0.0 or rect.size.y <= 0.0:
			continue
		var visual := ColorRect.new()
		visual.name = "Wall_%d" % used
		visual.color = WALL_COLOR
		visual.position = rect.position
		visual.size = rect.size
		visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(visual)
		used += 1


## World-space rectangle of one wall run on a playfield of `world_size`.
static func wall_rect(entry: Dictionary, world_size: Vector2) -> Rect2:
	var hex_w := world_size.x / float(HEX_GRID_WIDTH)
	var hex_h := world_size.y / float(HEX_GRID_WIDTH)
	var y := float(int(entry.get("y", 0)))
	var x0 := float(int(entry.get("x0", 0)))
	var x1 := float(int(entry.get("x1", entry.get("x0", 0))))
	return Rect2(Vector2(x0 * hex_w, y * hex_h), Vector2(maxf(1.0, x1 - x0 + 1.0) * hex_w, hex_h))


func get_wall_count() -> int:
	var root := get_node_or_null("MapWalls")
	return root.get_child_count() if root != null else 0


## Floor tiles of the current elevation: one pixel per hex, coloured by the
## original floor tile id, so building and street layout reads like a plan.
func set_map_tiles(tile_ids: PackedInt32Array) -> void:
	map_tiles = tile_ids
	if not _built:
		return
	var old := get_node_or_null("MapTiles")
	if old != null:
		old.free()
	if tile_ids.size() < SQUARE_GRID_SIZE * SQUARE_GRID_SIZE:
		return
	var image := Image.create(SQUARE_GRID_SIZE, SQUARE_GRID_SIZE, false, Image.FORMAT_RGBA8)
	for y in range(SQUARE_GRID_SIZE):
		for x in range(SQUARE_GRID_SIZE):
			var tile_id := tile_ids[y * SQUARE_GRID_SIZE + x]
			if tile_id > 0:
				image.set_pixel(x, y, tile_color(tile_id))
	var sprite := Sprite2D.new()
	sprite.name = "MapTiles"
	sprite.texture = ImageTexture.create_from_image(image)
	sprite.centered = false
	sprite.z_index = -1
	var width := maxf(1.0, _num(map_data.get("width", DEFAULT_WIDTH), DEFAULT_WIDTH))
	var height := maxf(1.0, _num(map_data.get("height", DEFAULT_HEIGHT), DEFAULT_HEIGHT))
	sprite.scale = Vector2(width / float(SQUARE_GRID_SIZE), height / float(SQUARE_GRID_SIZE))
	add_child(sprite)


## Deterministic floor colour per original tile id (no FRM art available).
static func tile_color(tile_id: int) -> Color:
	var hue := fmod(float(tile_id) * 0.618034, 1.0)
	var value := 0.42 + float((tile_id >> 3) % 4) * 0.06
	return Color.from_hsv(hue, 0.32, value)


func has_map_tiles() -> bool:
	return get_node_or_null("MapTiles") != null


## World-space player spawn, used by the campaign root when creating the Player.
func get_player_spawn() -> Vector2:
	var spawn := get_node_or_null("PlayerSpawn")
	if spawn != null and spawn is Node2D:
		return (spawn as Node2D).position
	return Vector2(DEFAULT_WIDTH / 2.0, DEFAULT_HEIGHT / 2.0)


## Map extents, used by the campaign root to configure camera limits.
func get_map_size() -> Vector2:
	return Vector2(
		maxf(1.0, _num(map_data.get("width", DEFAULT_WIDTH), DEFAULT_WIDTH)),
		maxf(1.0, _num(map_data.get("height", DEFAULT_HEIGHT), DEFAULT_HEIGHT))
	)
