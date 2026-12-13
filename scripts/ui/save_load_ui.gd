class_name SaveLoadUI
extends CanvasLayer

## Save/Load slot manager for the ten SaveSystem slots.
## Lists every slot with the metadata stored in its save file (name, level,
## map, playtime, date) and lets the player load, save over or delete it.
## Saving and loading go through EventBus ("save_requested"/"load_requested")
## so GameManager stays the single owner of the game state.
## Built in code: no scene or art assets needed.

signal closed

const MAX_SLOTS := 10

var mode := "load"
var slot_buttons: Dictionary = {}      # slot -> Button (main action)
var delete_buttons: Dictionary = {}    # slot -> Button (only for filled slots)
var slot_info_labels: Dictionary = {}  # slot -> Label

var _root: Control
var _list: VBoxContainer
var _title: Label
var _status: Label
var _pending_confirm := -1

func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()

func _build() -> void:
	_root = Control.new()
	_root.name = "SaveLoadRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.65)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	# Generous margins keep the content clear of the Android system bars.
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 48)
	margin.add_theme_constant_override("margin_bottom", 48)
	_root.add_child(margin)

	var panel := PanelContainer.new()
	margin.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)

	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 28)
	box.add_child(_title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)

	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_list)

	_status = Label.new()
	_status.add_theme_color_override("font_color", Color(1, 0.8, 0.4))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)

	var close_button := Button.new()
	close_button.name = "CloseButton"
	close_button.text = "ЗАКРЫТЬ"
	close_button.custom_minimum_size = Vector2(200, 56)
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	close_button.pressed.connect(close_ui)
	box.add_child(close_button)

## Opens the manager in "load" or "save" mode and refreshes the slot list.
func show_saves(new_mode: String) -> void:
	mode = new_mode if new_mode in ["load", "save"] else "load"
	_pending_confirm = -1
	_status.text = ""
	_title.text = "ЗАГРУЗИТЬ ИГРУ" if mode == "load" else "СОХРАНИТЬ ИГРУ"
	visible = true
	_refresh()

func close_ui() -> void:
	visible = false
	closed.emit()

func _refresh() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	slot_buttons.clear()
	delete_buttons.clear()
	slot_info_labels.clear()
	var entries: Dictionary = {}
	var ss := get_node_or_null("/root/SaveSystem")
	if ss != null and ss.has_method("list_saves"):
		for entry in ss.call("list_saves"):
			entries[int(entry.get("slot", -1))] = entry
	for slot in range(MAX_SLOTS):
		_add_slot_row(slot, entries.get(slot, {}))

func _add_slot_row(slot: int, entry: Dictionary) -> void:
	var row := PanelContainer.new()
	var row_box := HBoxContainer.new()
	row_box.add_theme_constant_override("separation", 12)
	row.add_child(row_box)
	_list.add_child(row)

	var info := Label.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.text = slot_info_text(slot, entry)
	row_box.add_child(info)
	slot_info_labels[slot] = info

	var action := Button.new()
	action.custom_minimum_size = Vector2(150, 56)
	action.text = action_text(slot, entry)
	action.disabled = mode == "load" and entry.is_empty()
	action.pressed.connect(_on_slot_action.bind(slot))
	row_box.add_child(action)
	slot_buttons[slot] = action

	if not entry.is_empty():
		var delete_button := Button.new()
		delete_button.custom_minimum_size = Vector2(110, 56)
		delete_button.text = "УДАЛИТЬ"
		delete_button.pressed.connect(_on_slot_delete.bind(slot))
		row_box.add_child(delete_button)
		delete_buttons[slot] = delete_button

func has_save(slot: int) -> bool:
	var ss := get_node_or_null("/root/SaveSystem")
	return ss != null and ss.has_method("has_save") and bool(ss.call("has_save", slot))

func action_text(slot: int, entry: Dictionary) -> String:
	if _pending_confirm == slot:
		return "ТОЧНО?"
	if mode == "load":
		return "ЗАГРУЗИТЬ"
	return "СОХРАНИТЬ" if entry.is_empty() else "ПЕРЕЗАПИСАТЬ"

func _on_slot_action(slot: int) -> void:
	if mode == "save" and has_save(slot) and _pending_confirm != slot:
		_pending_confirm = slot
		_status.text = "Слот %d будет перезаписан: нажмите ещё раз" % (slot + 1)
		_refresh()
		return
	_pending_confirm = -1
	if mode == "load":
		if not has_save(slot):
			_status.text = "Слот %d пуст" % (slot + 1)
			return
		_emit("load_requested", slot)
		close_ui()
	else:
		_emit("save_requested", slot)
		_status.text = "Сохранено в слот %d" % (slot + 1)
		_refresh()

func _on_slot_delete(slot: int) -> void:
	if _pending_confirm != slot:
		_pending_confirm = slot
		_status.text = "Слот %d будет удалён: нажмите УДАЛИТЬ ещё раз" % (slot + 1)
		return
	var ss := get_node_or_null("/root/SaveSystem")
	var ok := false
	if ss != null and ss.has_method("delete_save"):
		ok = bool(ss.call("delete_save", slot))
	_pending_confirm = -1
	_status.text = ("Слот %d удалён" % (slot + 1)) if ok else ("Не удалось удалить слот %d" % (slot + 1))
	_refresh()

func _emit(event: String, slot: int) -> void:
	var eb := get_node_or_null("/root/EventBus")
	if eb == null:
		_status.text = "Ошибка: EventBus недоступен"
		return
	eb.emit_signal(event, slot)

## Two-line slot caption: header with name/level, then map, playtime and date.
static func slot_info_text(slot: int, entry: Dictionary) -> String:
	if entry.is_empty():
		return "Слот %d\nПусто" % (slot + 1)
	return "Слот %d  %s  ур. %d\n%s · %s · %s" % [
		slot + 1,
		str(entry.get("player_name", "Unknown")),
		int(entry.get("level", 1)),
		str(entry.get("map", "unknown")),
		format_playtime(float(entry.get("playtime", 0.0))),
		format_timestamp(int(entry.get("timestamp", 0)))
	]

## Seconds of playtime as "H:MM".
static func format_playtime(seconds: float) -> String:
	var total := maxi(0, int(seconds))
	return "%d:%02d" % [total / 3600, (total % 3600) / 60]

## Unix timestamp as "DD.MM.YYYY HH:MM" (local timezone of the device).
static func format_timestamp(unix_time: int) -> String:
	if unix_time <= 0:
		return "?"
	var dt := Time.get_datetime_dict_from_unix_time(unix_time)
	return "%02d.%02d.%04d %02d:%02d" % [int(dt.day), int(dt.month), int(dt.year), int(dt.hour), int(dt.minute)]
