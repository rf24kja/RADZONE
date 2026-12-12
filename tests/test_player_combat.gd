extends SceneTree

## Verifies that the player is registered as a combatant and that combat
## damage to the player is written back to GameManager.player_data (death flow).

var _passed := 0
var _failed := 0

func _check(label: String, ok: bool) -> void:
	if ok:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		print("FAIL: ", label)

func _initialize() -> void:
	await process_frame
	var gm = root.get_node_or_null("GameManager")
	var cs = root.get_node_or_null("CombatSystem")
	_check("GameManager autoload exists", gm != null)
	_check("CombatSystem autoload exists", cs != null)
	if gm == null or cs == null:
		print("RESULT: FAIL (", _passed, " passed, ", _failed, " failed)")
		quit(1)
		return

	gm.player_data["hp"] = 20
	gm.player_data["max_hp"] = 20
	gm.player_data["ap"] = 5
	gm.player_data["max_ap"] = 5
	gm.player_data["effective_special"] = {"might": 5, "awareness": 5, "vigor": 5, "presence": 5, "intellect": 5, "dexterity": 5, "fortune": 5}
	gm.player_data["skills"] = {"small_guns": 50}

	var foe := {"id": "foe", "name": "Foe", "team": "enemy", "hp": 10, "max_hp": 10, "ap": 5, "max_ap": 5, "stats": {"might": 5, "awareness": 5, "vigor": 5, "presence": 5, "intellect": 5, "dexterity": 5, "fortune": 5}, "skills": {}}
	var data: Dictionary = gm.start_combat([foe])
	_check("combat started", not data.is_empty())
	var player_entry = cs._get_participant("player")
	_check("player registered as combatant", player_entry != null)
	_check("player team", player_entry != null and str(player_entry.get("team")) == "player")
	_check("player hp from player_data", player_entry != null and int(player_entry.get("hp")) == 20)
	_check("foe kept", cs._get_participant("foe") != null)

	# Damage write-back: same helper used by _perform_attack/_perform_called_shot.
	player_entry["hp"] = 4
	cs._sync_player_target_hp(player_entry)
	_check("damage synced to player_data", int(gm.player_data["hp"]) == 4)
	_check("still alive at 4 hp", gm.is_player_dead() == false)

	# Overkill clamps at zero and resolves death.
	player_entry["hp"] = 0
	cs._sync_player_target_hp(player_entry)
	_check("lethal damage synced", int(gm.player_data["hp"]) == 0)
	_check("death resolved from combat", gm.is_player_dead() == true)
	gm._clear_death_state()
	cs.force_end_combat()

	print("RESULT: ", "ALL PASS" if _failed == 0 else "FAIL", " (", _passed, " passed, ", _failed, " failed)")
	quit(0 if _failed == 0 else 1)
