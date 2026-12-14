extends SceneTree

## Verifies the Fallout 2 death flow: lethal damage, radiation death
## (critter.cc:598-612), the death overlay and its actions.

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
	_check("GameManager autoload exists", gm != null)
	if gm == null:
		print("RESULT: FAIL (", _passed, " passed, ", _failed, " failed)")
		quit(1)
		return

	# --- alive baseline
	gm.player_data["hp"] = 10
	_check("alive at positive hp", gm.check_player_death() == false)
	_check("no death overlay while alive", gm._death_overlay == null)

	# --- non-lethal damage
	gm.apply_player_damage(4)
	_check("hp reduced by 4", int(gm.player_data["hp"]) == 6)
	_check("still alive after 4 damage", gm.is_player_dead() == false)

	# --- lethal damage
	var died := [false]
	gm.player_died.connect(func() -> void: died[0] = true)
	gm.apply_player_damage(6)
	_check("hp clamped to 0", int(gm.player_data["hp"]) == 0)
	_check("dead after lethal damage", gm.is_player_dead() == true)
	_check("player_died signal emitted", died[0] == true)
	await process_frame
	var overlay = gm._death_overlay
	_check("death overlay created", overlay != null)
	if overlay != null:
		var title = overlay.find_child("DeathTitle", true, false)
		_check("death title", title != null and String(title.text) == "YOU HAVE DIED")
		_check("load button", overlay.find_child("LoadButton", true, false) != null)
		_check("menu button", overlay.find_child("MenuButton", true, false) != null)
	_check("game paused on death", paused == true)

	# --- death screen wiring + autosave file
	var ss = root.get_node_or_null("SaveSystem")
	_check("SaveSystem autoload exists", ss != null)
	if overlay != null:
		_check("autosave button", overlay.find_child("AutosaveButton", true, false) != null)
		_check("death screen load wired", overlay.load_requested.get_connections().size() > 0)
		_check("death screen autosave wired", overlay.autosave_requested.get_connections().size() > 0)
		_check("death screen menu wired", overlay.menu_requested.get_connections().size() > 0)
	_check("autosave handler exists", gm.has_method("_on_death_autosave_requested"))
	if ss != null:
		ss.delete_autosave()
		_check("no autosave initially", ss.has_autosave() == false)
		var payload := {"player": {"name": "Auto"}, "map": "test_map", "time": 12.5}
		_check("autosave writes", ss.autosave(payload) == true)
		_check("autosave exists", ss.has_autosave() == true)
		var loaded = ss.load_autosave()
		_check("autosave round-trip", loaded is Dictionary and str(loaded.get("map", "")) == "test_map" and float(loaded.get("time", 0.0)) == 12.5)
		_check("autosave overwrites", ss.autosave({"map": "other"}) == true)
		var reloaded = ss.load_autosave()
		_check("autosave overwritten content", reloaded is Dictionary and str(reloaded.get("map", "")) == "other")
		_check("autosave deletes", ss.delete_autosave() == true and ss.has_autosave() == false)
		_check("load missing autosave", ss.load_autosave() == null)

	# --- idempotent while dead
	gm.apply_player_damage(5)
	_check("no extra damage while dead", int(gm.player_data["hp"]) == 0)
	gm.check_player_death()
	_check("single death overlay", gm._death_overlay == overlay)

	# --- radiation death (critter.cc:598-612)
	gm._clear_death_state()
	gm.player_data["hp"] = 10
	var cs = root.get_node_or_null("CharacterSystem")
	_check("CharacterSystem autoload exists", cs != null)
	if cs != null:
		cs.character_data["radiation"] = 0
		cs.character_data["effective_special"] = {"might": 5, "awareness": 5, "vigor": 5, "presence": 5, "intellect": 5, "dexterity": 5, "fortune": 5}
		cs.add_radiation(1000)
		_check("radiation fatal at 1000 rads with might 5", cs.is_radiation_fatal() == true)
		_check("radiation death resolved", gm.is_player_dead() == true)
		gm._clear_death_state()
		cs.character_data["radiation"] = 0
		cs._recalculate_all()

	print("RESULT: ", "ALL PASS" if _failed == 0 else "FAIL", " (", _passed, " passed, ", _failed, " failed)")
	quit(0 if _failed == 0 else 1)
