extends CanvasLayer
class_name LevelUpUI

## Level-up screen: spend skill points and pick perks.
##
## The vanilla rules already live in CharacterSystem (skill cap 300,
## unspent_skill_points / unspent_perk_points, perk requirements in
## _update_available_perks / acquire_perk). This screen only exposes them:
## GameManager shows it when a level-up grants points, and every press goes
## through the existing CharacterSystem API so nothing is applied twice.
##
## The whole UI is built in code so it stays valid without scene edits.

signal closed

const SKILL_LABELS := {
	"small_guns": "Small Guns",
	"big_guns": "Big Guns",
	"energy_weapons": "Energy Weapons",
	"unarmed": "Unarmed",
	"melee": "Melee Weapons",
	"throwing": "Throwing",
	"first_aid": "First Aid",
	"doctor": "Doctor",
	"sneak": "Sneak",
	"lockpick": "Lockpick",
	"steal": "Steal",
	"traps": "Traps",
	"science": "Science",
	"repair": "Repair",
	"speech": "Speech",
	"barter": "Barter",
	"gambling": "Gambling",
	"outdoorsman": "Outdoorsman",
}

const BUTTON_MIN_SIZE := Vector2(72, 56)
const DONE_BUTTON_MIN_SIZE := Vector2(200, 64)

var _content: Control = null
var _title_label: Label = null
var _points_label: Label = null
var _skills_box: VBoxContainer = null
var _perks_header: Label = null
var _perks_box: VBoxContainer = null
var _done_button: Button = null

## skill_id -> {"value": Label, "plus1": Button, "plus5": Button}
var skill_rows: Dictionary = {}
## perk_id -> Button
var perk_rows: Dictionary = {}

func _ready() -> void:
	layer = 120
	# Must keep working while the pause menu froze the tree.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_content = Control.new()
	_content.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_content)
	_build()
	_content.visible = false

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_content.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	_content.add_child(margin)

	var panel := PanelContainer.new()
	margin.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	_title_label = Label.new()
	_title_label.text = "LEVEL UP"
	_title_label.add_theme_font_size_override("font_size", 28)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_title_label)

	_points_label = Label.new()
	_points_label.add_theme_font_size_override("font_size", 20)
	_points_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_points_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 360)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)

	_skills_box = VBoxContainer.new()
	_skills_box.add_theme_constant_override("separation", 4)
	list.add_child(_skills_box)

	_perks_header = Label.new()
	_perks_header.text = "PERKS"
	_perks_header.add_theme_font_size_override("font_size", 22)
	list.add_child(_perks_header)

	_perks_box = VBoxContainer.new()
	_perks_box.add_theme_constant_override("separation", 6)
	list.add_child(_perks_box)

	var done_row := HBoxContainer.new()
	done_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(done_row)

	_done_button = Button.new()
	_done_button.text = "Done"
	_done_button.custom_minimum_size = DONE_BUTTON_MIN_SIZE
	_done_button.pressed.connect(close)
	done_row.add_child(_done_button)

## Opens the screen and refreshes it from CharacterSystem.
func show_level_up() -> void:
	_content.visible = true
	_refresh()

func is_open() -> bool:
	return _content != null and _content.visible

func close() -> void:
	_content.visible = false
	closed.emit()

func _refresh() -> void:
	var cs = _character_system()
	if cs == null:
		return
	var data: Dictionary = cs.character_data
	var skill_points: int = int(data.get("unspent_skill_points", 0))
	var perk_points: int = int(data.get("unspent_perk_points", 0))
	_points_label.text = "Skill points: %d    Perk points: %d" % [skill_points, perk_points]
	_rebuild_skills(data, skill_points)
	_rebuild_perks(cs, perk_points)

func _character_system():
	return get_node_or_null("/root/CharacterSystem")

func _clear_box(box: VBoxContainer) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()

func _rebuild_skills(data: Dictionary, skill_points: int) -> void:
	_clear_box(_skills_box)
	skill_rows = {}
	var skills: Dictionary = data.get("skills", {})
	for skill_id in skills:
		var value: int = int(skills[skill_id])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)

		var name_label := Label.new()
		name_label.text = SKILL_LABELS.get(skill_id, skill_id)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.add_theme_font_size_override("font_size", 18)
		row.add_child(name_label)

		var value_label := Label.new()
		value_label.text = str(value)
		value_label.custom_minimum_size = Vector2(56, 0)
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value_label.add_theme_font_size_override("font_size", 18)
		row.add_child(value_label)

		var plus1 := Button.new()
		plus1.text = "+1"
		plus1.custom_minimum_size = BUTTON_MIN_SIZE
		plus1.disabled = skill_points <= 0 or value >= 300
		plus1.pressed.connect(_on_skill_button.bind(skill_id, 1))
		row.add_child(plus1)

		var plus5 := Button.new()
		plus5.text = "+5"
		plus5.custom_minimum_size = BUTTON_MIN_SIZE
		plus5.disabled = skill_points <= 0 or value >= 300
		plus5.pressed.connect(_on_skill_button.bind(skill_id, 5))
		row.add_child(plus5)

		_skills_box.add_child(row)
		skill_rows[skill_id] = {"value": value_label, "plus1": plus1, "plus5": plus5}

func _rebuild_perks(cs, perk_points: int) -> void:
	_clear_box(_perks_box)
	perk_rows = {}
	_perks_header.visible = perk_points > 0
	if perk_points <= 0:
		return
	for perk in cs.get_available_perks():
		var perk_id: String = str(perk.get("perk_id", ""))
		if perk_id == "":
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)

		var text_box := VBoxContainer.new()
		text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var name_label := Label.new()
		name_label.text = "%s (rank %d/%d)" % [str(perk.get("name", perk_id)), int(perk.get("current_rank", 0)), int(perk.get("max_ranks", 1))]
		name_label.add_theme_font_size_override("font_size", 18)
		text_box.add_child(name_label)
		var desc_label := Label.new()
		desc_label.text = str(perk.get("description", ""))
		desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_label.add_theme_font_size_override("font_size", 14)
		text_box.add_child(desc_label)
		row.add_child(text_box)

		var take := Button.new()
		take.text = "Take"
		take.custom_minimum_size = Vector2(96, 56)
		take.pressed.connect(_on_perk_button.bind(perk_id))
		row.add_child(take)

		_perks_box.add_child(row)
		perk_rows[perk_id] = take

func _on_skill_button(skill_id: String, amount: int) -> void:
	var cs = _character_system()
	if cs and cs.spend_skill_points(skill_id, amount):
		_refresh()

func _on_perk_button(perk_id: String) -> void:
	var cs = _character_system()
	if cs and cs.acquire_perk(perk_id):
		_refresh()
