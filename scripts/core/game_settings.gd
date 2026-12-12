class_name GameSettings
extends RefCounted

## Persisted user settings (audio + touch controls).
## Storage: user://settings.cfg — read/written through the static API below so
## any UI (main menu, pause menu, options overlay) shares one source of truth.

const SETTINGS_PATH := "user://settings.cfg"
const SECTION_AUDIO := "audio"
const SECTION_CONTROLS := "controls"
const KEY_MASTER_VOLUME_DB := "master_volume_db"
const KEY_TOUCH_CONTROLS := "touch_controls_visible"

const MIN_VOLUME_DB := -40.0
const MAX_VOLUME_DB := 0.0
const DEFAULT_VOLUME_DB := 0.0
const DEFAULT_TOUCH_CONTROLS := true
const MASTER_BUS_INDEX := 0
const MOBILE_CONTROLS_GROUP := "mobile_controls"

static var _volume_db: float = DEFAULT_VOLUME_DB
static var _touch_controls: bool = DEFAULT_TOUCH_CONTROLS
static var _loaded: bool = false


## Reads user://settings.cfg (missing file = defaults). Never throws.
static func load_settings() -> void:
	_volume_db = DEFAULT_VOLUME_DB
	_touch_controls = DEFAULT_TOUCH_CONTROLS
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		var raw_volume: Variant = cfg.get_value(SECTION_AUDIO, KEY_MASTER_VOLUME_DB, DEFAULT_VOLUME_DB)
		if raw_volume is float or raw_volume is int:
			_volume_db = clampf(float(raw_volume), MIN_VOLUME_DB, MAX_VOLUME_DB)
		var raw_touch: Variant = cfg.get_value(SECTION_CONTROLS, KEY_TOUCH_CONTROLS, DEFAULT_TOUCH_CONTROLS)
		if raw_touch is bool:
			_touch_controls = bool(raw_touch)
	_loaded = true


## Writes the current cache to user://settings.cfg. Returns false on I/O error.
static func save_settings() -> bool:
	_ensure_loaded()
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION_AUDIO, KEY_MASTER_VOLUME_DB, _volume_db)
	cfg.set_value(SECTION_CONTROLS, KEY_TOUCH_CONTROLS, _touch_controls)
	var err := cfg.save(SETTINGS_PATH)
	if err != OK:
		push_warning("GameSettings: could not save %s (error %d)" % [SETTINGS_PATH, err])
		return false
	return true


static func get_master_volume_db() -> float:
	_ensure_loaded()
	return _volume_db


static func set_master_volume_db(db: float) -> void:
	_ensure_loaded()
	_volume_db = clampf(db, MIN_VOLUME_DB, MAX_VOLUME_DB)
	save_settings()


static func get_touch_controls_visible() -> bool:
	_ensure_loaded()
	return _touch_controls


static func set_touch_controls_visible(v: bool) -> void:
	_ensure_loaded()
	_touch_controls = v
	save_settings()


## Pushes the cached settings into the running game: master bus volume and the
## touch-control visibility of every node in the "mobile_controls" group.
static func apply_all() -> void:
	_ensure_loaded()
	if AudioServer.get_bus_count() > MASTER_BUS_INDEX:
		AudioServer.set_bus_volume_db(MASTER_BUS_INDEX, _volume_db)
	_apply_touch_controls(_touch_controls)


static func _apply_touch_controls(v: bool) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	for node in tree.get_nodes_in_group(MOBILE_CONTROLS_GROUP):
		if node == null or not is_instance_valid(node):
			continue
		if node.has_method("set_visible_controls"):
			node.call("set_visible_controls", v)
		elif node is CanvasLayer:
			(node as CanvasLayer).visible = v
		elif node is CanvasItem:
			(node as CanvasItem).visible = v


static func _ensure_loaded() -> void:
	if not _loaded:
		load_settings()
