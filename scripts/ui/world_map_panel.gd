extends CanvasLayer

## Travel overlay for the campaign. Lists every location known to the world
## map and lets the player fast-travel to the reachable ones. The panel only
## emits travel_requested; CampaignRoot performs the actual travel.
##
## Built in code (no .tscn) so it works on every platform and is easy to test.

signal travel_requested(to_id: String)
signal closed

const PANEL_WIDTH := 560.0
const ENTRY_HEIGHT := 64.0

var _world_map: Node = null
var _panel: PanelContainer = null
var _list: VBoxContainer = null


func _init() -> void:
	layer = 118
	visible = false
	_build()


## Connects the panel to a WorldMap-like node (get_current_id,
## get_all_locations, can_travel).
func configure(world_map: Node) -> void:
	_world_map = world_map
	_rebuild()


func open() -> void:
	visible = true
	_rebuild()


func close() -> void:
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible


## Location ids of the listed entries, in display order.
func get_entry_ids() -> Array:
	var result: Array = []
	if _list == null:
		return result
	for child in _list.get_children():
		if child is Button:
			result.append(str(child.get_meta("location_id", "")))
	return result


func get_entry_button(location_id: String) -> Button:
	if _list == null:
		return null
	for child in _list.get_children():
		if child is Button and str(child.get_meta("location_id", "")) == location_id:
			return child
	return null


## Programmatic interaction hook for mobile controls / tests.
func press_entry(location_id: String) -> void:
	var button := get_entry_button(location_id)
	if button != null and not button.disabled:
		button.pressed.emit()


func _build() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	_panel.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	vbox.add_child(header)

	var title := Label.new()
	title.text = "МИРОВАЯ КАРТА"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	header.add_child(title)

	var close_button := Button.new()
	close_button.name = "CloseButton"
	close_button.text = "ЗАКРЫТЬ"
	close_button.custom_minimum_size = Vector2(160.0, ENTRY_HEIGHT)
	close_button.pressed.connect(close)
	header.add_child(close_button)

	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_list = VBoxContainer.new()
	_list.name = "LocationList"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)


func _rebuild() -> void:
	if _list == null:
		return
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	if _world_map == null:
		return
	var current := ""
	if _world_map.has_method("get_current_id"):
		current = str(_world_map.call("get_current_id"))
	var locations: Array = []
	if _world_map.has_method("get_all_locations"):
		var fetched: Variant = _world_map.call("get_all_locations")
		if fetched is Array:
			locations = fetched
	for entry in locations:
		if not (entry is Dictionary):
			continue
		var loc: Dictionary = entry
		var location_id := str(loc.get("id", ""))
		if location_id.is_empty():
			continue
		_add_entry(loc, current)


func _add_entry(loc: Dictionary, current_id: String) -> void:
	var location_id := str(loc.get("id", ""))
	var label := str(loc.get("name", location_id))
	var region := str(loc.get("region", ""))
	if not region.is_empty():
		label += "  (%s)" % region
	var button := Button.new()
	button.custom_minimum_size = Vector2(0.0, ENTRY_HEIGHT)
	button.set_meta("location_id", location_id)
	if location_id == current_id:
		button.text = "◆ " + label
		button.disabled = true
	else:
		var reachable := false
		if _world_map.has_method("can_travel"):
			reachable = bool(_world_map.call("can_travel", current_id, location_id))
		if reachable:
			button.text = label
		else:
			button.text = label + "  — далеко"
			button.disabled = true
	button.pressed.connect(_on_entry_pressed.bind(location_id))
	_list.add_child(button)


func _on_entry_pressed(location_id: String) -> void:
	travel_requested.emit(location_id)
