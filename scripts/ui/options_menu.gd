extends CanvasLayer

## Options / settings overlay (main menu + pause menu).
## Every change is applied immediately through GameSettings and persisted to
## user://settings.cfg.

const GameSettings = preload("res://scripts/core/game_settings.gd")

const PATH_SLIDER := "Center/Panel/Margin/Box/VolumeSlider"
const PATH_VOLUME_LABEL := "Center/Panel/Margin/Box/VolumeLabel"
const PATH_TOUCH_CHECK := "Center/Panel/Margin/Box/TouchCheck"
const PATH_BACK_BUTTON := "Center/Panel/Margin/Box/BackButton"

var _slider
var _volume_label
var _touch_check
var _back_button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 60
	_slider = get_node_or_null(PATH_SLIDER)
	_volume_label = get_node_or_null(PATH_VOLUME_LABEL)
	_touch_check = get_node_or_null(PATH_TOUCH_CHECK)
	_back_button = get_node_or_null(PATH_BACK_BUTTON)
	_connect_signals()
	_sync_from_settings()


func open() -> void:
	show()
	_sync_from_settings()


func close() -> void:
	hide()


func _connect_signals() -> void:
	if _slider != null and _slider.has_signal("value_changed"):
		if not _slider.is_connected("value_changed", Callable(self, "_on_volume_changed")):
			_slider.connect("value_changed", Callable(self, "_on_volume_changed"))
	if _touch_check != null and _touch_check.has_signal("toggled"):
		if not _touch_check.is_connected("toggled", Callable(self, "_on_touch_controls_toggled")):
			_touch_check.connect("toggled", Callable(self, "_on_touch_controls_toggled"))
	if _back_button != null and _back_button.has_signal("pressed"):
		if not _back_button.is_connected("pressed", Callable(self, "_on_back_pressed")):
			_back_button.connect("pressed", Callable(self, "_on_back_pressed"))


func _sync_from_settings() -> void:
	var db: float = GameSettings.get_master_volume_db()
	if _slider != null:
		_slider.set_block_signals(true)
		_slider.value = db
		_slider.set_block_signals(false)
	_update_volume_label(db)
	if _touch_check != null:
		_touch_check.set_block_signals(true)
		_touch_check.button_pressed = GameSettings.get_touch_controls_visible()
		_touch_check.set_block_signals(false)


func _update_volume_label(db: float) -> void:
	if _volume_label == null:
		return
	_volume_label.text = "Громкость: %d дБ" % int(round(db))


func _on_volume_changed(value: float) -> void:
	GameSettings.set_master_volume_db(value)
	GameSettings.apply_all()
	_update_volume_label(GameSettings.get_master_volume_db())


func _on_touch_controls_toggled(pressed: bool) -> void:
	GameSettings.set_touch_controls_visible(pressed)
	GameSettings.apply_all()


func _on_back_pressed() -> void:
	close()
