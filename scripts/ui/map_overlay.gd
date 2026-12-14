extends CanvasLayer

## World map overlay.
## Lists the locations known to CampaignLoader plus the current location when a
## CampaignRoot is present, shows each city at its real worldmap position and
## lets the player travel along the campaign world-map graph (the same
## `can_travel`/`travel_to` rules as location exits).

const CampaignLoader = preload("res://scripts/campaign/campaign_loader.gd")
const WorldmapDataScript = preload("res://scripts/campaign/worldmap_data.gd")

const TITLE_TEXT := "Карта мира"
const EMPTY_TEXT := "Данные карты недоступны (нет .local/generated)"

const PATH_LIST := "Center/Panel/Margin/Box/Scroll/LocationList"
const PATH_CURRENT := "Center/Panel/Margin/Box/CurrentLocationLabel"
const PATH_CLOSE := "Center/Panel/Margin/Box/CloseButton"

const KEY_ID := ["id", "location_id", "pid", "lid", "index"]
const KEY_NAME := ["name", "title", "display_name", "label", "area"]
const KEY_DESC := ["description", "desc", "text", "notes"]

var _list
var _current_label
var _close_button
var _worldmap: Variant = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 55
	_list = get_node_or_null(PATH_LIST)
	_current_label = get_node_or_null(PATH_CURRENT)
	_close_button = get_node_or_null(PATH_CLOSE)
	if _close_button != null and _close_button.has_signal("pressed"):
		if not _close_button.is_connected("pressed", Callable(self, "_on_close_pressed")):
			_close_button.connect("pressed", Callable(self, "_on_close_pressed"))
	_build_entries()


## Rebuilds and shows the overlay.
func open() -> void:
	_build_entries()
	show()


func close() -> void:
	hide()


func _on_close_pressed() -> void:
	close()


func _build_entries() -> void:
	if _list == null:
		return
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_update_current_location()
	_build_map_canvas()
	var locations: Array = _load_locations()
	if locations.is_empty():
		_list.add_child(_make_label(EMPTY_TEXT, 26, false))
		return
	var shown: int = 0
	for entry in locations:
		if not (entry is Dictionary):
			continue
		var record: Dictionary = entry
		var entry_id: String = _first_string(record, KEY_ID)
		var display_name: String = _first_string(record, KEY_NAME)
		var description: String = _first_string(record, KEY_DESC)
		if display_name.is_empty():
			display_name = entry_id
		if display_name.is_empty():
			display_name = "Локация %d" % (shown + 1)
		var header: String = display_name
		if not entry_id.is_empty() and entry_id != display_name:
			header = "%s — %s" % [display_name, entry_id]
		var position: Variant = _area_position_for(display_name)
		if position != null:
			header = "%s  (%d, %d)" % [header, int(position.x), int(position.y)]
		_list.add_child(_make_label(header, 28, true))
		if not description.is_empty():
			_list.add_child(_make_label(description, 22, false))
		_list.add_child(_make_travel_button(entry_id))
		shown += 1
	if shown == 0:
		_list.add_child(_make_label(EMPTY_TEXT, 26, false))


## Returns the WorldmapData instance (loaded on first use, may be empty).
func _get_worldmap() -> Variant:
	if _worldmap == null:
		_worldmap = WorldmapDataScript.new().load_from()
	return _worldmap


## Worldmap position for a location display name, or null.
func _area_position_for(display_name: String) -> Variant:
	if display_name.is_empty():
		return null
	var wm: Variant = _get_worldmap()
	if wm == null or not wm.has_data():
		return null
	return wm.area_position(display_name)


## Layout for the schematic map: every area with a known position, scaled from
## the original worldmap pixels into `area_size` (dots keep an 8 px margin).
## Entries: { name: String, point: Vector2, current: bool }.
static func build_marker_layout(wm: Variant, area_size: Vector2, current_name: String = "") -> Array:
	var result: Array = []
	if wm == null or not wm.has_data() or area_size.x <= 16.0 or area_size.y <= 16.0:
		return result
	var world: Vector2 = wm.world_size()
	if world.x <= 0.0 or world.y <= 0.0:
		return result
	for name in wm.area_names():
		var position: Variant = wm.area_position(String(name))
		if position == null:
			continue
		var scaled := Vector2(
			(position.x / world.x) * area_size.x,
			(position.y / world.y) * area_size.y)
		scaled.x = clampf(scaled.x, 8.0, area_size.x - 8.0)
		scaled.y = clampf(scaled.y, 8.0, area_size.y - 8.0)
		result.append({
			"name": String(name),
			"point": scaled,
			"current": not current_name.is_empty() and String(name) == current_name,
		})
	return result


## Draws (or refreshes) the schematic map canvas above the location list.
func _build_map_canvas() -> void:
	var box := get_node_or_null("Center/Panel/Margin/Box")
	if box == null:
		return
	var canvas := box.get_node_or_null("MapCanvas") as Control
	if canvas == null:
		canvas = Control.new()
		canvas.name = "MapCanvas"
		canvas.custom_minimum_size = Vector2(0, 240)
		canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var background := ColorRect.new()
		background.name = "Background"
		background.color = Color(0.08, 0.09, 0.07, 1.0)
		background.set_anchors_preset(Control.PRESET_FULL_RECT)
		background.mouse_filter = Control.MOUSE_FILTER_IGNORE
		canvas.add_child(background)
		box.add_child(canvas)
		var scroll := box.get_node_or_null("Scroll")
		if scroll != null:
			box.move_child(canvas, scroll.get_index())
	for child in canvas.get_children():
		if child.name.begins_with("CityDot_"):
			canvas.remove_child(child)
			child.queue_free()
	var current_name := _resolve_current_location_text()
	var layout: Array = build_marker_layout(_get_worldmap(), Vector2(704, 240), current_name)
	for marker in layout:
		var dot := ColorRect.new()
		dot.name = "CityDot_" + _sanitize_node_name(String(marker.get("name", "")))
		dot.color = Color(1.0, 0.85, 0.3) if bool(marker.get("current", false)) else Color(0.85, 0.55, 0.25)
		dot.size = Vector2(10, 10)
		dot.position = (marker.get("point", Vector2.ZERO) as Vector2) - Vector2(5, 5)
		dot.tooltip_text = String(marker.get("name", ""))
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		canvas.add_child(dot)


static func _sanitize_node_name(text: String) -> String:
	var sanitized := text
	for bad in [":", ".", "@", "/", "\"", "%"]:
		sanitized = sanitized.replace(bad, "_")
	return sanitized


func _load_locations() -> Array:
	var result: Array = []
	var loader: Variant = CampaignLoader.new()
	if loader == null:
		return result
	var data: Variant = loader.load_all()
	if not (data is Dictionary):
		return result
	var raw: Variant = (data as Dictionary).get("locations", [])
	if raw is Array:
		result = raw
	return result


func _update_current_location() -> void:
	if _current_label == null:
		return
	var text: String = _resolve_current_location_text()
	if text.is_empty():
		_current_label.text = ""
		_current_label.visible = false
		return
	_current_label.text = "Текущая локация: %s" % text
	_current_label.visible = true


func _resolve_current_location_text() -> String:
	var location_data: Variant = _current_location_record()
	if not (location_data is Dictionary):
		return ""
	var record: Dictionary = location_data
	var name_text: String = _first_string(record, KEY_NAME)
	if name_text.is_empty():
		name_text = _first_string(record, KEY_ID)
	return name_text


## The location id the world map uses for the current location ("" if unknown).
func _resolve_current_location_id() -> String:
	var location_data: Variant = _current_location_record()
	if not (location_data is Dictionary):
		return ""
	return _first_string(location_data as Dictionary, KEY_ID)


func _current_location_record() -> Variant:
	var campaign: Node = _get_campaign_root()
	if campaign == null:
		return null
	var location_node: Variant = campaign.get("current_location")
	if location_node == null or not is_instance_valid(location_node):
		return null
	return location_node.get("location")


func _get_campaign_root() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.root.get_node_or_null("CampaignRoot")


## Travel availability for a location row: { available: bool, reason: String }.
## Pure decision helper so the rules are testable without a scene.
static func travel_state(world_map: Variant, from_id: String, to_id: String) -> Dictionary:
	if world_map == null or not world_map.has_method("can_travel"):
		return {"available": false, "reason": "Карта путей недоступна"}
	if from_id.is_empty():
		return {"available": false, "reason": "Текущая локация неизвестна"}
	if to_id.is_empty():
		return {"available": false, "reason": "У локации нет id"}
	if from_id == to_id:
		return {"available": false, "reason": "Вы уже здесь"}
	if bool(world_map.call("can_travel", from_id, to_id)):
		return {"available": true, "reason": ""}
	return {"available": false, "reason": "Нет пути отсюда"}


func _make_travel_button(to_id: String) -> Button:
	var campaign: Node = _get_campaign_root()
	var world_map: Variant = null
	if campaign != null:
		world_map = campaign.get("world_map")
	var state: Dictionary = travel_state(world_map, _resolve_current_location_id(), to_id)
	var button := Button.new()
	button.text = "Перейти"
	button.disabled = not bool(state.get("available", false))
	button.tooltip_text = String(state.get("reason", ""))
	button.custom_minimum_size = Vector2(0, 56)
	button.add_theme_font_size_override("font_size", 26)
	button.pressed.connect(_on_travel_pressed.bind(to_id))
	return button


func _on_travel_pressed(to_id: String) -> void:
	var campaign: Node = _get_campaign_root()
	if campaign == null or not campaign.has_method("travel_to"):
		return
	if bool(campaign.call("travel_to", to_id)):
		_build_entries()


func _first_string(record: Dictionary, keys: Array) -> String:
	for key in keys:
		if not record.has(key):
			continue
		var value: Variant = record[key]
		if value is String:
			var text: String = (value as String).strip_edges()
			if not text.is_empty():
				return text
		elif value is int or value is float:
			return str(value)
	return ""


func _make_label(text: String, font_size: int, highlighted: bool) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	if highlighted:
		label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	return label
