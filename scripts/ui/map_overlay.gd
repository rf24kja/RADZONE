extends CanvasLayer

## Read-only world map overlay.
## Lists the locations known to CampaignLoader plus the current location when a
## CampaignRoot is present. No fast travel, no gameplay/state changes.

const CampaignLoader = preload("res://scripts/campaign/campaign_loader.gd")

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
		_list.add_child(_make_label(header, 28, true))
		if not description.is_empty():
			_list.add_child(_make_label(description, 22, false))
		shown += 1
	if shown == 0:
		_list.add_child(_make_label(EMPTY_TEXT, 26, false))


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
	var tree := get_tree()
	if tree == null:
		return ""
	var campaign: Node = tree.root.get_node_or_null("CampaignRoot")
	if campaign == null:
		return ""
	var location_node: Variant = campaign.get("current_location")
	if location_node == null or not is_instance_valid(location_node):
		return ""
	var location_data: Variant = location_node.get("location")
	if not (location_data is Dictionary):
		return ""
	var record: Dictionary = location_data
	var name_text: String = _first_string(record, KEY_NAME)
	if name_text.is_empty():
		name_text = _first_string(record, KEY_ID)
	return name_text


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
