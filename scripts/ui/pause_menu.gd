extends CanvasLayer

## In-game pause menu (mobile "pause" action).
## Lives on a CanvasLayer with PROCESS_MODE_ALWAYS so it keeps working while
## GameManager switched the tree to PAUSED (time_scale 0).

const QUEST_LOG_SCENE := "res://scenes/ui/quest_log.tscn"
const OPTIONS_MENU_SCENE := "res://scenes/ui/options_menu.tscn"
const MAIN_MENU_SCENE := "res://scenes/ui/main_menu.tscn"

const STATE_MAIN_MENU := 0
const STATE_PLAYING := 1
const STATE_PAUSED := 2
const SAVE_SLOT := 0

var _prev_state: int = STATE_PLAYING

var _resume_button
var _save_button
var _quest_log_button
var _level_up_button: Button = null
var _character_button: Button = null
var _options_button
var _main_menu_button
var _status_label

var _quest_log: Node = null
var _options_menu: Node = null
var _save_load_ui: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 50
	_resume_button = get_node_or_null("Center/Panel/Margin/Box/ResumeButton")
	_save_button = get_node_or_null("Center/Panel/Margin/Box/SaveButton")
	_quest_log_button = get_node_or_null("Center/Panel/Margin/Box/QuestLogButton")
	_options_button = get_node_or_null("Center/Panel/Margin/Box/OptionsButton")
	_main_menu_button = get_node_or_null("Center/Panel/Margin/Box/MainMenuButton")
	_status_label = get_node_or_null("Center/Panel/Margin/Box/StatusLabel")
	_connect_button(_resume_button, "_on_resume_pressed")
	_connect_button(_save_button, "_on_save_pressed")
	_connect_button(_quest_log_button, "_on_quest_log_pressed")
	_connect_button(_options_button, "_on_options_pressed")
	_connect_button(_main_menu_button, "_on_main_menu_pressed")
	# Level-up entry is added in code: it only exists when points are pending.
	_level_up_button = Button.new()
	_level_up_button.text = "Level Up"
	_level_up_button.visible = false
	var box := get_node_or_null("Center/Panel/Margin/Box")
	if box != null:
		box.add_child(_level_up_button)
		if _quest_log_button != null:
			box.move_child(_level_up_button, _quest_log_button.get_index() + 1)
	_connect_button(_level_up_button, "_on_level_up_pressed")
	# Character sheet entry: always available, read-only.
	_character_button = Button.new()
	_character_button.text = "Character"
	var box_node := get_node_or_null("Center/Panel/Margin/Box")
	if box_node != null:
		box_node.add_child(_character_button)
		if _level_up_button != null:
			box_node.move_child(_character_button, _level_up_button.get_index())
	_connect_button(_character_button, "_on_character_pressed")
	_add_save_slot_buttons()
	hide()
	if _status_label != null:
		_status_label.text = ""


## Adds the slot-manager entries in code next to the quick Save button, so the
## player can pick any of the ten SaveSystem slots for saving or loading.
func _add_save_slot_buttons() -> void:
	var box := get_node_or_null("Center/Panel/Margin/Box")
	if box == null:
		return
	var save_slot_button := Button.new()
	save_slot_button.name = "SaveSlotButton"
	save_slot_button.text = "Сохранить в слот"
	save_slot_button.custom_minimum_size = Vector2(0, 56)
	save_slot_button.pressed.connect(_on_save_slot_pressed)
	box.add_child(save_slot_button)
	var load_slot_button := Button.new()
	load_slot_button.name = "LoadSlotButton"
	load_slot_button.text = "Загрузить слот"
	load_slot_button.custom_minimum_size = Vector2(0, 56)
	load_slot_button.pressed.connect(_on_load_slot_pressed)
	box.add_child(load_slot_button)
	if _save_button != null:
		box.move_child(save_slot_button, _save_button.get_index() + 1)
		box.move_child(load_slot_button, save_slot_button.get_index() + 1)


func _on_save_slot_pressed() -> void:
	_open_save_load_ui("save")


func _on_load_slot_pressed() -> void:
	_open_save_load_ui("load")


func _open_save_load_ui(mode: String) -> void:
	if _save_load_ui == null or not is_instance_valid(_save_load_ui):
		var script := load("res://scripts/ui/save_load_ui.gd")
		if script == null:
			_set_status("Менеджер сохранений недоступен")
			return
		_save_load_ui = script.new()
		_save_load_ui.name = "SaveLoadUI"
		add_child(_save_load_ui)
	_save_load_ui.call("show_saves", mode)


## Opens the menu and freezes the game (GameManager PAUSED state).
func show_menu() -> void:
	var gm := _get_game_manager()
	if gm != null:
		var state: int = int(gm.get("current_state"))
		if state != STATE_PAUSED:
			_prev_state = state
		gm.call("change_state", STATE_PAUSED)
	if _status_label != null:
		_status_label.text = ""
	_update_level_up_button()
	show()


## Shows the level-up entry only while skill/perk points are pending, so
## points can always be spent even after the screen was closed once.
func _update_level_up_button() -> void:
	if _level_up_button == null:
		return
	var pending := 0
	var cs := get_node_or_null("/root/CharacterSystem")
	if cs != null:
		pending = int(cs.character_data.get("unspent_skill_points", 0)) + int(cs.character_data.get("unspent_perk_points", 0))
	_level_up_button.visible = pending > 0
	_level_up_button.text = "Level Up (%d)" % pending


func _on_level_up_pressed() -> void:
	var gm := _get_game_manager()
	if gm != null and gm.has_method("_show_level_up_ui"):
		gm.call("_show_level_up_ui")
	_update_level_up_button()
## Opens the read-only character sheet (SPECIAL, skills, traits, perks).
func _on_character_pressed() -> void:
	var gm := _get_game_manager()
	if gm != null and gm.has_method("_show_character_sheet_ui"):
		gm.call("_show_character_sheet_ui")


## Closes the menu and restores the state that was active before pausing.
func resume() -> void:
	_close_sub_overlays()
	hide()
	var target: int = _prev_state
	if target == STATE_PAUSED:
		target = STATE_PLAYING
	var gm := _get_game_manager()
	if gm != null:
		gm.call("change_state", target)


func toggle_menu() -> void:
	if visible:
		resume()
	else:
		show_menu()


func is_open() -> bool:
	return visible


func _close_sub_overlays() -> void:
	if _is_overlay_visible(_quest_log):
		if _quest_log.has_method("hide_quest_log"):
			_quest_log.call("hide_quest_log")
		else:
			_set_overlay_visible(_quest_log, false)
	if _is_overlay_visible(_options_menu):
		if _options_menu.has_method("close"):
			_options_menu.call("close")
		else:
			_set_overlay_visible(_options_menu, false)


func _is_overlay_visible(node: Node) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	if node is CanvasItem:
		return (node as CanvasItem).visible
	if node is CanvasLayer:
		return (node as CanvasLayer).visible
	return false


func _set_overlay_visible(node: Node, value: bool) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node is CanvasItem:
		(node as CanvasItem).visible = value
	elif node is CanvasLayer:
		(node as CanvasLayer).visible = value


func _on_resume_pressed() -> void:
	resume()


func _on_save_pressed() -> void:
	var eb := get_node_or_null("/root/EventBus")
	if eb == null:
		_set_status("Ошибка сохранения")
		return
	eb.emit_signal("save_requested", SAVE_SLOT)
	var ss := get_node_or_null("/root/SaveSystem")
	var saved := false
	if ss != null and ss.has_method("has_save"):
		saved = bool(ss.call("has_save", SAVE_SLOT))
	if saved:
		_set_status("Сохранено")
	else:
		_set_status("Ошибка сохранения")


func _on_quest_log_pressed() -> void:
	if _quest_log == null or not is_instance_valid(_quest_log):
		var packed := load(QUEST_LOG_SCENE) as PackedScene
		if packed == null:
			_set_status("Журнал заданий недоступен")
			return
		_quest_log = packed.instantiate()
		_quest_log.name = "QuestLogOverlay"
		add_child(_quest_log)
	if _quest_log.has_method("show_quest_log"):
		_quest_log.call("show_quest_log")
	elif _quest_log is CanvasItem:
		(_quest_log as CanvasItem).visible = true


func _on_options_pressed() -> void:
	if _options_menu == null or not is_instance_valid(_options_menu):
		var packed := load(OPTIONS_MENU_SCENE) as PackedScene
		if packed == null:
			_set_status("Настройки недоступны")
			return
		_options_menu = packed.instantiate()
		_options_menu.name = "OptionsMenuOverlay"
		add_child(_options_menu)
	if _options_menu.has_method("open"):
		_options_menu.call("open")
	elif _options_menu is CanvasItem:
		(_options_menu as CanvasItem).visible = true


func _on_main_menu_pressed() -> void:
	_close_sub_overlays()
	hide()
	var gm := _get_game_manager()
	if gm != null:
		gm.call("change_state", STATE_MAIN_MENU)
	var eb := get_node_or_null("/root/EventBus")
	if eb != null:
		eb.emit_signal("scene_change_requested", MAIN_MENU_SCENE)
	queue_free()


func _set_status(text: String) -> void:
	if _status_label != null:
		_status_label.text = text


func _connect_button(button: Variant, method: String) -> void:
	if button == null or not is_instance_valid(button):
		return
	if not button.has_signal("pressed"):
		return
	if not button.is_connected("pressed", Callable(self, method)):
		button.connect("pressed", Callable(self, method))


func _get_game_manager() -> Node:
	return get_node_or_null("/root/GameManager")
