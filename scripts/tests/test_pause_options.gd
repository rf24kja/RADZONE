extends SceneTree

## M01694 - UI readiness tests: pause menu, options/settings menu, quest-log
## access, world map overlay, and the GameSettings persistence layer.
## Run: godot --headless --path . --script res://scripts/tests/test_pause_options.gd --quit-after 150

const GameSettings = preload("res://scripts/core/game_settings.gd")
const CampaignLoader = preload("res://scripts/campaign/campaign_loader.gd")

const PAUSE_SCENE := "res://scenes/ui/pause_menu.tscn"
const OPTIONS_SCENE := "res://scenes/ui/options_menu.tscn"
const MAP_SCENE := "res://scenes/ui/map_overlay.tscn"
const QUEST_LOG_SCENE := "res://scenes/ui/quest_log.tscn"

const SETTINGS_PATH := "user://settings.cfg"
const SETTINGS_SECTION_AUDIO := "audio"
const SETTINGS_SECTION_CONTROLS := "controls"
const SETTINGS_KEY_VOLUME := "master_volume_db"
const SETTINGS_KEY_TOUCH := "touch_controls_visible"

const SLOT_ZERO_PATH := "user://saves/slot_0.save"

const PAUSE_BOX := "Center/Panel/Margin/Box/"
const OPTIONS_BOX := "Center/Panel/Margin/Box/"
const MAP_BOX := "Center/Panel/Margin/Box/"

const BUTTON_TEXTS := {
	"ResumeButton": "Продолжить",
	"SaveButton": "Сохранить",
	"QuestLogButton": "Журнал заданий",
	"OptionsButton": "Настройки",
	"MainMenuButton": "Главное меню",
}

var _passed: int = 0
var _failed: int = 0

var _gm: Node = null
var _eb: Node = null
var _ss: Node = null

var _save_hits: int = 0
var _save_slots: Array = []

var _settings_existed: bool = false
var _settings_backup: PackedByteArray = PackedByteArray()
var _slot_existed: bool = false
var _slot_backup: PackedByteArray = PackedByteArray()

var _spawned: Array = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== PAUSE / OPTIONS / MAP UI TESTS ===")
	_gm = root.get_node_or_null("GameManager")
	_eb = root.get_node_or_null("EventBus")
	_ss = root.get_node_or_null("SaveSystem")
	_expect("autoloads_available", _gm != null and _eb != null and _ss != null,
		"GameManager=%s EventBus=%s SaveSystem=%s" % [str(_gm), str(_eb), str(_ss)])
	if _gm == null or _eb == null or _ss == null:
		_finish()
		return
	_backup_user_data()
	_eb.connect("save_requested", Callable(self, "_on_save_requested"))
	_test_settings()
	_test_pause_menu()
	await _test_options_menu()
	await _test_map_overlay()
	await _test_quest_log_access()
	await _cleanup()
	_restore_user_data()
	_finish()


func _on_save_requested(slot: int) -> void:
	_save_hits += 1
	_save_slots.append(slot)


# ------------------------------------------------------------------ settings

func _test_settings() -> void:
	if _settings_existed:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))
	GameSettings.load_settings()
	_expect("settings_default_volume", is_equal_approx(GameSettings.get_master_volume_db(), 0.0),
		"volume=" + str(GameSettings.get_master_volume_db()))
	_expect("settings_default_touch_controls", GameSettings.get_touch_controls_visible() == true,
		"touch=" + str(GameSettings.get_touch_controls_visible()))
	GameSettings.set_master_volume_db(-100.0)
	_expect("settings_volume_clamped_min", is_equal_approx(GameSettings.get_master_volume_db(), -40.0),
		"volume=" + str(GameSettings.get_master_volume_db()))
	GameSettings.set_master_volume_db(12.0)
	_expect("settings_volume_clamped_max", is_equal_approx(GameSettings.get_master_volume_db(), 0.0),
		"volume=" + str(GameSettings.get_master_volume_db()))
	GameSettings.apply_all()
	_expect("settings_apply_audio_bus", is_equal_approx(AudioServer.get_bus_volume_db(0), 0.0),
		"bus_db=" + str(AudioServer.get_bus_volume_db(0)))
	var cfg := ConfigFile.new()
	var loaded := cfg.load(SETTINGS_PATH) == OK
	_expect("settings_file_written", loaded, "path=" + SETTINGS_PATH)
	if loaded:
		_expect("settings_file_volume_value",
			is_equal_approx(float(cfg.get_value(SETTINGS_SECTION_AUDIO, SETTINGS_KEY_VOLUME, 99.0)), 0.0),
			"cfg=" + str(cfg.get_value(SETTINGS_SECTION_AUDIO, SETTINGS_KEY_VOLUME, 99.0)))
		_expect("settings_file_touch_value",
			bool(cfg.get_value(SETTINGS_SECTION_CONTROLS, SETTINGS_KEY_TOUCH, false)) == true,
			"cfg=" + str(cfg.get_value(SETTINGS_SECTION_CONTROLS, SETTINGS_KEY_TOUCH, false)))


# ---------------------------------------------------------------- pause menu

func _test_pause_menu() -> void:
	var pause := _instantiate(PAUSE_SCENE)
	_expect("pause_scene_instantiates", pause != null, PAUSE_SCENE)
	if pause == null:
		return
	_expect("pause_process_mode_always", int(pause.process_mode) == Node.PROCESS_MODE_ALWAYS,
		"process_mode=" + str(pause.process_mode))
	_expect("pause_hidden_on_ready", not bool(pause.visible), "visible=" + str(pause.visible))
	for key in BUTTON_TEXTS.keys():
		var button: Variant = pause.get_node_or_null(PAUSE_BOX + String(key))
		_expect("pause_button_" + String(key), button != null, "node missing: " + PAUSE_BOX + String(key))
		if button == null:
			continue
		_expect("pause_button_text_" + String(key), String(button.text) == String(BUTTON_TEXTS[key]),
			"text=" + String(button.text))
		_expect("pause_button_height_" + String(key), float(button.custom_minimum_size.y) >= 64.0,
			"min_height=" + str(button.custom_minimum_size.y))

	_gm.call("change_state", 1)
	pause.call("show_menu")
	_expect("pause_show_menu_sets_state_2", int(_gm.get("current_state")) == 2,
		"state=" + str(_gm.get("current_state")))
	_expect("pause_show_menu_visible", bool(pause.visible), "visible=" + str(pause.visible))
	pause.call("resume")
	_expect("pause_resume_restores_playing", int(_gm.get("current_state")) == 1,
		"state=" + str(_gm.get("current_state")))
	_expect("pause_resume_hidden", not bool(pause.visible), "visible=" + str(pause.visible))

	# Requirement: previous state 4 (combat) must be restored after resume.
	_gm.call("change_state", 4)
	pause.call("show_menu")
	_expect("pause_from_combat_sets_state_2", int(_gm.get("current_state")) == 2,
		"state=" + str(_gm.get("current_state")))
	pause.call("resume")
	_expect("pause_resume_restores_combat", int(_gm.get("current_state")) == 4,
		"state=" + str(_gm.get("current_state")))

	_save_hits = 0
	_save_slots.clear()
	pause.call("show_menu")
	var save_button: Variant = pause.get_node_or_null(PAUSE_BOX + "SaveButton")
	if save_button != null:
		save_button.emit_signal("pressed")
	_expect("pause_save_emits_request", _save_hits >= 1, "hits=" + str(_save_hits))
	_expect("pause_save_slot_zero", _save_slots.has(0), "slots=" + str(_save_slots))
	_expect("pause_save_file_exists", bool(_ss.call("has_save", 0)), "slot_0 missing")
	var status: Variant = pause.get_node_or_null(PAUSE_BOX + "StatusLabel")
	_expect("pause_save_status_label", status != null and String(status.text) == "Сохранено",
		"status=" + (String(status.text) if status != null else "<null>"))

	# Resume back to a plain playing state before the node is freed.
	_gm.call("change_state", 1)


# ------------------------------------------------------------- options menu

func _test_options_menu() -> void:
	var options := _instantiate(OPTIONS_SCENE)
	_expect("options_scene_instantiates", options != null, OPTIONS_SCENE)
	if options == null:
		return
	var slider: Variant = options.get_node_or_null(OPTIONS_BOX + "VolumeSlider")
	var volume_label: Variant = options.get_node_or_null(OPTIONS_BOX + "VolumeLabel")
	var touch_check: Variant = options.get_node_or_null(OPTIONS_BOX + "TouchCheck")
	var back_button: Variant = options.get_node_or_null(OPTIONS_BOX + "BackButton")
	_expect("options_nodes_present",
		slider != null and volume_label != null and touch_check != null and back_button != null,
		"slider=%s label=%s check=%s back=%s" % [str(slider), str(volume_label), str(touch_check), str(back_button)])
	if slider == null or volume_label == null or touch_check == null or back_button == null:
		return
	_expect("options_slider_range",
		is_equal_approx(float(slider.min_value), -40.0) and is_equal_approx(float(slider.max_value), 0.0)
		and is_equal_approx(float(slider.step), 1.0),
		"min=%s max=%s step=%s" % [str(slider.min_value), str(slider.max_value), str(slider.step)])
	_expect("options_touch_check_text", String(touch_check.text) == "Экранное управление",
		"text=" + String(touch_check.text))
	_expect("options_back_button_height", float(back_button.custom_minimum_size.y) >= 64.0,
		"min_height=" + str(back_button.custom_minimum_size.y))

	slider.value = -12.0
	await process_frame
	_expect("options_slider_applies_to_settings", is_equal_approx(GameSettings.get_master_volume_db(), -12.0),
		"settings_db=" + str(GameSettings.get_master_volume_db()))
	_expect("options_slider_applies_to_bus", is_equal_approx(AudioServer.get_bus_volume_db(0), -12.0),
		"bus_db=" + str(AudioServer.get_bus_volume_db(0)))
	_expect("options_volume_label_text", String(volume_label.text) == "Громкость: -12 дБ",
		"label=" + String(volume_label.text))
	var cfg := ConfigFile.new()
	var cfg_ok := cfg.load(SETTINGS_PATH) == OK
	_expect("options_persist_file", cfg_ok, "path=" + SETTINGS_PATH)
	if cfg_ok:
		_expect("options_persist_volume",
			is_equal_approx(float(cfg.get_value(SETTINGS_SECTION_AUDIO, SETTINGS_KEY_VOLUME, 99.0)), -12.0),
			"cfg=" + str(cfg.get_value(SETTINGS_SECTION_AUDIO, SETTINGS_KEY_VOLUME, 99.0)))

	touch_check.button_pressed = false
	await process_frame
	_expect("options_touch_toggle_settings", GameSettings.get_touch_controls_visible() == false,
		"settings=" + str(GameSettings.get_touch_controls_visible()))
	var cfg2 := ConfigFile.new()
	if cfg2.load(SETTINGS_PATH) == OK:
		_expect("options_touch_toggle_persisted",
			bool(cfg2.get_value(SETTINGS_SECTION_CONTROLS, SETTINGS_KEY_TOUCH, true)) == false,
			"cfg=" + str(cfg2.get_value(SETTINGS_SECTION_CONTROLS, SETTINGS_KEY_TOUCH, true)))
	else:
		_expect("options_touch_toggle_persisted", false, "settings.cfg unreadable")
	touch_check.button_pressed = true
	await process_frame

	_expect("options_visible_before_back", bool(options.visible), "visible=" + str(options.visible))
	back_button.emit_signal("pressed")
	await process_frame
	_expect("options_back_hides", not bool(options.visible), "visible=" + str(options.visible))


# --------------------------------------------------------------- map overlay

func _test_map_overlay() -> void:
	var overlay := _instantiate(MAP_SCENE)
	_expect("map_scene_instantiates", overlay != null, MAP_SCENE)
	if overlay == null:
		return
	var title: Variant = overlay.get_node_or_null(MAP_BOX + "Title")
	_expect("map_title_text", title != null and String(title.text) == "Карта мира",
		"title=" + (String(title.text) if title != null else "<null>"))
	var list: Variant = overlay.get_node_or_null(MAP_BOX + "Scroll/LocationList")
	_expect("map_list_present", list != null, MAP_BOX + "Scroll/LocationList")
	_expect("map_list_built", list != null and list.get_child_count() >= 1,
		"children=" + (str(list.get_child_count()) if list != null else "<null>"))

	var locations: Array = []
	var loader: Variant = CampaignLoader.new()
	if loader != null:
		var data: Variant = loader.load_all()
		if data is Dictionary:
			var raw: Variant = (data as Dictionary).get("locations", [])
			if raw is Array:
				locations = raw
	if locations.is_empty():
		var empty_seen := false
		if list != null:
			for child in list.get_children():
				if child is Label and String(child.text).contains("Данные карты недоступны"):
					empty_seen = true
		_expect("map_empty_placeholder", empty_seen, "no placeholder label for empty data")
	else:
		_expect("map_rows_from_campaign_data", list != null and list.get_child_count() >= locations.size(),
			"rows=%s locations=%s" % [str(list.get_child_count() if list != null else -1), str(locations.size())])

	var current_label: Variant = overlay.get_node_or_null(MAP_BOX + "CurrentLocationLabel")
	_expect("map_current_location_node", current_label != null, MAP_BOX + "CurrentLocationLabel")

	var close_button: Variant = overlay.get_node_or_null(MAP_BOX + "CloseButton")
	_expect("map_close_button", close_button != null and String(close_button.text) == "Закрыть",
		"close=" + (String(close_button.text) if close_button != null else "<null>"))
	if close_button != null:
		_expect("map_close_button_height", float(close_button.custom_minimum_size.y) >= 64.0,
			"min_height=" + str(close_button.custom_minimum_size.y))
	_expect("map_read_only", not overlay.has_method("travel") and not overlay.has_method("fast_travel")
		and not overlay.has_method("change_location"), "overlay exposes travel API")
	if close_button != null:
		close_button.emit_signal("pressed")
		await process_frame
		_expect("map_close_hides", not bool(overlay.visible), "visible=" + str(overlay.visible))


# ------------------------------------------------------- quest log access

func _test_quest_log_access() -> void:
	var quest_log := _instantiate(QUEST_LOG_SCENE)
	_expect("quest_log_instantiates", quest_log != null, QUEST_LOG_SCENE)
	if quest_log == null:
		return
	_expect("quest_log_api", quest_log.has_method("show_quest_log"), "show_quest_log missing")
	quest_log.call("show_quest_log")
	_expect("quest_log_shows", bool(quest_log.visible), "visible=" + str(quest_log.visible))

	var pause := _instantiate(PAUSE_SCENE)
	_expect("pause_for_quest_log", pause != null, PAUSE_SCENE)
	if pause == null:
		return
	pause.call("show_menu")
	var quest_button: Variant = pause.get_node_or_null(PAUSE_BOX + "QuestLogButton")
	var options_button: Variant = pause.get_node_or_null(PAUSE_BOX + "OptionsButton")
	if quest_button != null:
		quest_button.emit_signal("pressed")
	await process_frame
	var quest_child: Node = pause.get_node_or_null("QuestLogOverlay")
	_expect("pause_quest_log_instanced", quest_child != null, "child QuestLogOverlay missing")
	_expect("pause_quest_log_visible", quest_child != null and bool(quest_child.visible),
		"visible=" + (str(quest_child.visible) if quest_child != null else "<null>"))
	_expect("pause_stays_open_behind_quest_log", bool(pause.visible), "visible=" + str(pause.visible))

	if options_button != null:
		options_button.emit_signal("pressed")
	await process_frame
	var options_child: Node = pause.get_node_or_null("OptionsMenuOverlay")
	_expect("pause_options_instanced", options_child != null, "child OptionsMenuOverlay missing")
	_expect("pause_options_visible", options_child != null and bool(options_child.visible),
		"visible=" + (str(options_child.visible) if options_child != null else "<null>"))

	pause.call("resume")
	await process_frame
	_expect("pause_resume_closes_sub_overlays",
		options_child != null and not bool(options_child.visible),
		"options visible=" + (str(options_child.visible) if options_child != null else "<null>"))
	_gm.call("change_state", 1)


# ------------------------------------------------------------------ helpers

func _instantiate(path: String) -> Node:
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var node := packed.instantiate()
	if node == null:
		return null
	root.add_child(node)
	_spawned.append(node)
	return node


func _cleanup() -> void:
	for node in _spawned:
		if node != null and is_instance_valid(node):
			node.queue_free()
	_spawned.clear()
	await process_frame
	await process_frame


func _backup_user_data() -> void:
	_settings_existed = FileAccess.file_exists(SETTINGS_PATH)
	if _settings_existed:
		_settings_backup = _read_all_bytes(SETTINGS_PATH)
	_slot_existed = FileAccess.file_exists(SLOT_ZERO_PATH)
	if _slot_existed:
		_slot_backup = _read_all_bytes(SLOT_ZERO_PATH)


func _restore_user_data() -> void:
	if _settings_existed:
		_write_all_bytes(SETTINGS_PATH, _settings_backup)
	elif FileAccess.file_exists(SETTINGS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))
	if _slot_existed:
		_write_all_bytes(SLOT_ZERO_PATH, _slot_backup)
	elif FileAccess.file_exists(SLOT_ZERO_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SLOT_ZERO_PATH))
	GameSettings.load_settings()
	GameSettings.apply_all()
	Engine.set_time_scale(1.0)
	_gm.call("change_state", 1)


func _read_all_bytes(path: String) -> PackedByteArray:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return PackedByteArray()
	return file.get_buffer(file.get_length())


func _write_all_bytes(path: String, bytes: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return
	file.store_buffer(bytes)


func _expect(name: String, condition: bool, detail: String = "") -> void:
	if condition:
		_passed += 1
		print("PASS [%s]" % name)
	else:
		_failed += 1
		print("FAIL [%s] %s" % [name, detail])


func _finish() -> void:
	Engine.set_time_scale(1.0)
	print("---------------------------------------")
	print("PASSED: %d  FAILED: %d" % [_passed, _failed])
	if _failed == 0:
		print("RESULT: ALL PASS")
		quit(0)
	else:
		print("RESULT: FAIL")
		quit(1)
