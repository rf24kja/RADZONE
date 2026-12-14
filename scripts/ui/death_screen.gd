extends CanvasLayer

## Fallout 2 style death overlay. Built in code so it can be attached to any
## scene: the player reads the death message and either reloads the last save
## or returns to the main menu.

signal load_requested
signal autosave_requested
signal menu_requested

const FALLOUT_RED := Color(0.72, 0.08, 0.06)
const FALLOUT_AMBER := Color(0.95, 0.72, 0.2)
const BUTTON_MIN_SIZE := Vector2(360, 72)
const TITLE_FONT_SIZE := 64
const TEXT_FONT_SIZE := 28

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()

func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.02, 0.01, 0.01, 0.92)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var box := VBoxContainer.new()
	box.name = "Box"
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 24)
	center.add_child(box)

	var title := Label.new()
	title.name = "DeathTitle"
	title.text = "YOU HAVE DIED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
	title.add_theme_color_override("font_color", FALLOUT_RED)
	box.add_child(title)

	var subtitle := Label.new()
	subtitle.name = "DeathSubtitle"
	subtitle.text = "The wasteland claims another soul."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", TEXT_FONT_SIZE)
	subtitle.add_theme_color_override("font_color", FALLOUT_AMBER)
	box.add_child(subtitle)

	var load_button := _make_button("Load Last Save", "LoadButton")
	load_button.pressed.connect(func() -> void: load_requested.emit())
	box.add_child(load_button)

	var autosave_button := _make_button("Load Autosave", "AutosaveButton")
	autosave_button.pressed.connect(func() -> void: autosave_requested.emit())
	box.add_child(autosave_button)

	var menu_button := _make_button("Main Menu", "MenuButton")
	menu_button.pressed.connect(func() -> void: menu_requested.emit())
	box.add_child(menu_button)

func _make_button(text: String, node_name: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = BUTTON_MIN_SIZE
	button.add_theme_font_size_override("font_size", TEXT_FONT_SIZE)
	return button
