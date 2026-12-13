extends SceneTree

## Level-up screen: skill point spending and perk picks.
##
## Verifies that the UI really drives CharacterSystem (no duplicated rules):
## points are spent, skills raise by 1/5, the cap and empty wallet block
## spending, perks can only be taken while a perk point is pending, and
## "Done" closes the screen. Also checks the GameManager hook that opens the
## screen on a level-up.

const LevelUpScript := preload("res://scripts/ui/level_up_ui.gd")

var _passed := 0
var _failed := 0

func _init() -> void:
	_run.call_deferred()

func _check(label: String, ok: bool) -> void:
	if ok:
		_passed += 1
		print("  PASS: ", label)
	else:
		_failed += 1
		print("  FAIL: ", label)

func _run() -> void:
	var gm = root.get_node_or_null("GameManager")
	var cs = root.get_node_or_null("CharacterSystem")
	_check("GameManager autoload present", gm != null)
	_check("CharacterSystem autoload present", cs != null)

	var ui = LevelUpScript.new()
	root.add_child(ui)
	await process_frame

	# --- skill points -------------------------------------------------------
	cs.character_data.unspent_skill_points = 5
	var before: int = int(cs.character_data.skills.get("small_guns", 0))
	ui.show_level_up()
	_check("screen opens", ui.is_open())
	_check("skill row exists", ui.skill_rows.has("small_guns"))

	ui.skill_rows["small_guns"]["plus1"].pressed.emit()
	_check("+1 spends one point",
		int(cs.character_data.unspent_skill_points) == 4
		and int(cs.character_data.skills["small_guns"]) == before + 1)

	ui.skill_rows["small_guns"]["plus5"].pressed.emit()
	_check("+5 blocked when only 4 points left",
		int(cs.character_data.unspent_skill_points) == 4
		and int(cs.character_data.skills["small_guns"]) == before + 1)

	cs.character_data.unspent_skill_points = 0
	ui.show_level_up()
	ui.skill_rows["small_guns"]["plus1"].pressed.emit()
	_check("no points -> no change",
		int(cs.character_data.skills["small_guns"]) == before + 1)

	cs.character_data.unspent_skill_points = 3
	cs.character_data.skills["small_guns"] = 300
	ui.show_level_up()
	ui.skill_rows["small_guns"]["plus1"].pressed.emit()
	_check("skill cap 300 respected",
		int(cs.character_data.skills["small_guns"]) == 300
		and int(cs.character_data.unspent_skill_points) == 3)

	# --- perks --------------------------------------------------------------
	cs.character_data.level = 3
	cs.character_data.unspent_perk_points = 1
	cs._update_available_perks()
	ui.show_level_up()
	_check("available perk listed", ui.perk_rows.has("awareness"))
	if ui.perk_rows.has("awareness"):
		ui.perk_rows["awareness"].pressed.emit()
	_check("perk acquired and point spent",
		cs.has_perk("awareness")
		and int(cs.character_data.unspent_perk_points) == 0)
	ui.show_level_up()
	_check("no perk list without perk points", ui.perk_rows.is_empty())

	# --- persistence --------------------------------------------------------
	var saved: Dictionary = cs.get_save_data()
	_check("unspent points are saved",
		saved.has("unspent_skill_points") and saved.has("unspent_perk_points"))

	# --- closing + GameManager hook ----------------------------------------
	ui._done_button.pressed.emit()
	_check("Done closes the screen", not ui.is_open())

	cs.character_data.unspent_skill_points = 2
	gm._on_level_up(2, 2, false)
	_check("level-up hook opens the screen", gm._level_up_ui != null and gm._level_up_ui.is_open())
	gm._level_up_ui.close()
	gm._on_level_up(2, 0, false)
	_check("no screen without points", not gm._level_up_ui.is_open())

	# --- pause menu entry ---------------------------------------------------
	cs.character_data.unspent_skill_points = 2
	var pause = load("res://scenes/ui/pause_menu.tscn").instantiate()
	root.add_child(pause)
	await process_frame
	_check("pause menu has a level-up entry", pause._level_up_button != null)
	pause._update_level_up_button()
	_check("entry visible with pending points",
		pause._level_up_button != null and pause._level_up_button.visible
		and pause._level_up_button.text.contains("2"))
	if pause._level_up_button != null:
		pause._level_up_button.pressed.emit()
	_check("pause entry opens the screen", gm._level_up_ui != null and gm._level_up_ui.is_open())
	gm._level_up_ui.close()
	cs.character_data.unspent_skill_points = 0
	pause._update_level_up_button()
	_check("entry hidden without points", not pause._level_up_button.visible)
	pause.free()

	ui.free()
	if gm._level_up_ui != null:
		gm._level_up_ui.free()
		gm._level_up_ui = null

	print("RESULT: %s (%d passed, %d failed)" % ["ALL PASS" if _failed == 0 else "FAILURES", _passed, _failed])
	quit(0 if _failed == 0 else 1)
