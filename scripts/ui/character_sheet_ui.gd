extends CanvasLayer
class_name CharacterSheetUI
## Read-only character screen: level, XP, HP/AP, SPECIAL, skills, traits, perks.
##
## Everything is read from CharacterSystem.character_data; the sheet never
## changes game state, so it is safe to open at any time (also while paused).
## The whole UI is built in code so it stays valid without scene edits.
signal closed
const SPECIAL_LABELS := {
	"might": "ST",
	"awareness": "PE",
	"vigor": "EN",
	"presence": "CH",
	"intellect": "IN",
	"dexterity": "AG",
	"fortune": "LK",
}
const SPECIAL_NAMES := {
	"might": "Strength",
	"awareness": "Perception",
	"vigor": "Endurance",
	"presence": "Charisma",
	"intellect": "Intelligence",
	"dexterity": "Agility",
	"fortune": "Luck",
}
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
const CLOSE_BUTTON_MIN_SIZE := Vector2(200, 64)
var _content: Control = null
var _name_label: Label = null
var _stats_label: Label = null
var _xp_label: Label = null
var _cond_label: Label = null
## special stat id -> value Label
var _special_rows: Dictionary = {}
## skill id -> value Label
var _skill_rows: Dictionary = {}
var _trait_label: Label = null
var _perk_label: Label = null
var _karma_label: Label = null
var _close_button: Button = null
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
	var title := Label.new()
	title.text = "CHARACTER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	vbox.add_child(title)
	_name_label = Label.new()
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.add_theme_font_size_override("font_size", 22)
	vbox.add_child(_name_label)
	_stats_label = Label.new()
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_stats_label)
	_xp_label = Label.new()
	_xp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_xp_label)
	_cond_label = Label.new()
	_cond_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cond_label.add_theme_color_override("font_color", Color(0.9, 0.7, 0.3))
	vbox.add_child(_cond_label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	scroll.add_child(body)
	_add_header(body, "SPECIAL")
	for stat in SPECIAL_LABELS:
		var row := HBoxContainer.new()
		var key_label := Label.new()
		key_label.text = "%s  %s" % [SPECIAL_LABELS[stat], SPECIAL_NAMES[stat]]
		key_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(key_label)
		var value_label := Label.new()
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(value_label)
		body.add_child(row)
		_special_rows[stat] = value_label
	_add_header(body, "SKILLS")
	for skill in SKILL_LABELS:
		var row := HBoxContainer.new()
		var key_label := Label.new()
		key_label.text = SKILL_LABELS[skill]
		key_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(key_label)
		var value_label := Label.new()
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(value_label)
		body.add_child(row)
		_skill_rows[skill] = value_label
	_add_header(body, "TRAITS")
	_trait_label = Label.new()
	_trait_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_trait_label)
	_add_header(body, "PERKS")
	_perk_label = Label.new()
	_perk_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_perk_label)
	_add_header(body, "KARMA / REPUTATION")
	_karma_label = Label.new()
	_karma_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_karma_label)
	_close_button = Button.new()
	_close_button.text = "Close"
	_close_button.custom_minimum_size = CLOSE_BUTTON_MIN_SIZE
	_close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_close_button.pressed.connect(_on_close_pressed)
	vbox.add_child(_close_button)
func _add_header(parent: VBoxContainer, text: String) -> void:
	var header := Label.new()
	header.text = text
	header.add_theme_font_size_override("font_size", 20)
	header.add_theme_color_override("font_color", Color(0.85, 0.8, 0.55))
	parent.add_child(header)
func show_sheet() -> void:
	_refresh()
	_content.visible = true
func is_open() -> bool:
	return _content != null and _content.visible
func close() -> void:
	if _content == null or not _content.visible:
		return
	_content.visible = false
	closed.emit()
func _on_close_pressed() -> void:
	close()
func _refresh() -> void:
	var cs := get_node_or_null("/root/CharacterSystem")
	if cs == null:
		return
	var data: Dictionary = cs.character_data
	_name_label.text = "%s  ·  Level %d" % [str(data.get("name", "?")), int(data.get("level", 1))]
	_stats_label.text = "HP: %d / %d    AP: %d / %d" % [
		int(data.get("hp", 0)), int(data.get("max_hp", 0)),
		int(data.get("ap", 0)), int(data.get("max_ap", 0)),
	]
	_xp_label.text = "XP: %d / %d" % [
		int(data.get("xp", 0)), int(data.get("xp", 0)) + int(data.get("xp_to_next", 0)),
	]
	var conditions: Array = []
	if int(data.get("radiation", 0)) > 0:
		conditions.append("Radiation: %d" % int(data.get("radiation", 0)))
	if int(data.get("poison", 0)) > 0:
		conditions.append("Poison: %d" % int(data.get("poison", 0)))
	_cond_label.text = "    ".join(conditions)
	_cond_label.visible = not conditions.is_empty()
	var special: Dictionary = data.get("special", {})
	for stat in _special_rows:
		var value_label: Label = _special_rows[stat]
		value_label.text = str(int(special.get(stat, 0)))
	var skills: Dictionary = data.get("skills", {})
	var tags: Array = data.get("tag_skills", [])
	for skill in _skill_rows:
		var mark := " *" if tags.has(skill) else ""
		var value_label: Label = _skill_rows[skill]
		value_label.text = "%d%s" % [int(skills.get(skill, 0)), mark]
	var traits: Array = data.get("traits", [])
	var trait_names: Array = []
	for t in traits:
		if t is Dictionary:
			trait_names.append(str((t as Dictionary).get("trait_id", t)))
		else:
			trait_names.append(str(t))
	_trait_label.text = ", ".join(trait_names) if not trait_names.is_empty() else "None"
	var perks: Array = data.get("perks", [])
	var perk_names: Array = []
	for p in perks:
		if p is Dictionary:
			var rank := int((p as Dictionary).get("rank", 1))
			perk_names.append("%s (rank %d)" % [str((p as Dictionary).get("perk_id", p)), rank])
		else:
			perk_names.append(str(p))
	_perk_label.text = ", ".join(perk_names) if not perk_names.is_empty() else "None"
	var karma_parts: Array = []
	if data.has("karma"):
		karma_parts.append("Karma: %d" % int(data.get("karma", 0)))
	if data.has("reputation"):
		karma_parts.append("Reputation: %d" % int(data.get("reputation", 0)))
	_karma_label.text = "    ".join(karma_parts) if not karma_parts.is_empty() else "None"
