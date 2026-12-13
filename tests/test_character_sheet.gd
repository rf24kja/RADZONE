extends SceneTree
## Character sheet: read-only view over CharacterSystem state.
##
## Verifies that the sheet displays the live values (SPECIAL, skills with tag
## marks, traits, perks, karma), never mutates the character, and that the
## GameManager hook opens it.
const CharacterSheetScript := preload("res://scripts/ui/character_sheet_ui.gd")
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
	var ui = CharacterSheetScript.new()
	root.add_child(ui)
	await process_frame
	_check("sheet starts closed", not ui.is_open())
	# --- known state ---------------------------------------------------------
	cs.character_data.name = "Tester"
	cs.character_data.level = 3
	cs.character_data.hp = 42
	cs.character_data.max_hp = 55
	cs.character_data.ap = 7
	cs.character_data.max_ap = 9
	cs.character_data.xp = 300
	cs.character_data.xp_to_next = 1200
	cs.character_data.special["might"] = 8
	cs.character_data.skills["small_guns"] = 77
	cs.character_data.tag_skills = ["small_guns", "speech"]
	cs.character_data.traits = ["fast_shot"]
	cs.character_data.perks = [{"perk_id": "toughness", "rank": 2}]
	cs.character_data["karma"] = 5
	var snapshot: Dictionary = cs.character_data.duplicate(true)
	ui.show_sheet()
	_check("sheet opens", ui.is_open())
	_check("name and level shown",
		ui._name_label.text.contains("Tester") and ui._name_label.text.contains("Level 3"))
	_check("HP/AP shown", ui._stats_label.text.contains("42 / 55") and ui._stats_label.text.contains("7 / 9"))
	_check("XP shown", ui._xp_label.text.contains("300") and ui._xp_label.text.contains("1500"))
	_check("SPECIAL value shown", ui._special_rows["might"].text == "8")
	_check("skill value with tag mark", ui._skill_rows["small_guns"].text == "77 *")
	_check("untagged skill has no mark", not ui._skill_rows["big_guns"].text.contains("*"))
	_check("trait listed", ui._trait_label.text.contains("fast_shot"))
	_check("perk with rank listed", ui._perk_label.text.contains("toughness (rank 2)"))
	_check("karma listed", ui._karma_label.text.contains("Karma: 5"))
	_check("sheet does not mutate the character", cs.character_data == snapshot)
	# --- refresh on reopen ---------------------------------------------------
	cs.character_data.skills["small_guns"] = 90
	ui.close()
	_check("close hides the sheet", not ui.is_open())
	ui.show_sheet()
	_check("reopen refreshes values", ui._skill_rows["small_guns"].text == "90 *")
	ui.close()
	# --- GameManager hook ----------------------------------------------------
	_check("GameManager has the sheet hook", gm.has_method("_show_character_sheet_ui"))
	gm.call("_show_character_sheet_ui")
	await process_frame
	var sheet_node: Node = null
	for child in gm.get_children():
		if child.get_script() == CharacterSheetScript:
			sheet_node = child
			break
	_check("hook opens a sheet instance", sheet_node != null and sheet_node.is_open())
	if sheet_node != null:
		sheet_node.close()
	print("\n=== TEST RESULTS ===")
	print("Passed: ", _passed)
	print("Failed: ", _failed)
	if _failed == 0:
		print("RESULT: ALL PASS (%d passed, 0 failed)" % _passed)
	else:
		print("RESULT: FAILURES (%d passed, %d failed)" % [_passed, _failed])
	quit(_failed)
