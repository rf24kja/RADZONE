extends SceneTree

## PHASE B — chem (drug) system tests.
## Verifies the vanilla-verified drug rules against the project implementation:
##   - item.cc:2623-2628 drug duration (Chem Resistant halves it)
##   - item.cc:2822-2845 addiction roll (Reliant x2, Resistant /2, integer math)
##   - item.cc:3044-3068 withdrawal duration 10080 (Reliant /2)
##   - chem effects/withdrawal penalties land on the project SPECIAL keys
##   - chem state survives a save/load round trip
##
## Run: godot --headless --path . --script scripts/tests/test_chems.gd --quit-after 150

var _passed: int = 0
var _failed: int = 0

var _gm: Node = null
var _inv: Node = null
var _cs: Node = null
var _db: Node = null

var _gm_backup: Dictionary = {}
var _cs_backup: Dictionary = {}
var _inv_backup: Dictionary = {}

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	print("=== CHEM SYSTEM TESTS ===")
	_gm = root.get_node_or_null("GameManager")
	_inv = root.get_node_or_null("Inventory")
	_cs = root.get_node_or_null("CharacterSystem")
	_db = root.get_node_or_null("ItemDatabase")

	_expect("autoloads_available", _gm != null and _inv != null and _db != null,
		"GameManager=%s Inventory=%s ItemDatabase=%s" % [str(_gm), str(_inv), str(_db)])
	if _gm == null or _inv == null or _db == null:
		_finish()
		return

	_backup_state()
	# Manual time steps only: the autoload tick would perturb the exact numbers.
	_inv.set_process(false)

	await _run_tests()

	_restore_state()
	_finish()

func _run_tests() -> void:
	# ------------------------------------------------- 1 mentats, no traits
	_reset_state([])
	_give("mentats", 1)
	var used := bool(_inv.call("use_chem", "mentats", 100))
	var active: Array = _inv.call("get_active_chem_effects")
	var mods: Dictionary = _inv.call("get_chem_stat_modifiers")
	var remaining := float(active[0].get("remaining", -1.0)) if active.size() > 0 else -1.0
	_expect("mentats_use_no_traits",
		used and active.size() == 1 and is_equal_approx(remaining, 600.0)
			and int(mods.get("intellect", 0)) == 2 and int(mods.get("awareness", 0)) == 1
			and int(_inv.call("get_item_count", "mentats")) == 0
			and (_inv.call("get_chem_addictions") as Dictionary).is_empty(),
		"used=%s active=%d remaining=%.1f mods=%s mentats_left=%d addictions=%s" % [
			str(used), active.size(), remaining, str(mods),
			int(_inv.call("get_item_count", "mentats")), str(_inv.call("get_chem_addictions"))])

	# ------------------------------------------------- 2 Chem Resistant
	_reset_state(["chem_resistant"])
	_give("buffout", 2)
	var used_neutral := bool(_inv.call("use_chem", "buffout", 7))
	active = _inv.call("get_active_chem_effects")
	var resistant_remaining := float(active[0].get("remaining", -1.0)) if active.size() > 0 else -1.0
	var addicted_low_roll := not (_inv.call("get_chem_addictions") as Dictionary).is_empty()
	var used_lucky := bool(_inv.call("use_chem", "buffout", 5))
	var addictions: Dictionary = _inv.call("get_chem_addictions")
	var buffout_addiction: Dictionary = addictions.get("buffout", {})
	_expect("chem_resistant_duration_and_chance",
		used_neutral and used_lucky and is_equal_approx(resistant_remaining, 300.0)
			and not addicted_low_roll and addictions.has("buffout")
			and is_equal_approx(float(buffout_addiction.get("withdrawal_remaining", -1.0)), 10080.0),
		"remaining=%.1f roll7_addicted=%s roll5_addictions=%s withdrawal=%.1f" % [
			resistant_remaining, str(addicted_low_roll), str(addictions.keys()),
			float(buffout_addiction.get("withdrawal_remaining", -1.0))])

	# ------------------------------------------------- 3 Chem Reliant
	_reset_state(["chem_reliant"])
	_give("mentats", 1)
	var used_reliant := bool(_inv.call("use_chem", "mentats", 15))
	addictions = _inv.call("get_chem_addictions")
	var reliant_addiction: Dictionary = addictions.get("mentats", {})
	active = _inv.call("get_active_chem_effects")
	var reliant_remaining := float(active[0].get("remaining", -1.0)) if active.size() > 0 else -1.0
	_expect("chem_reliant_chance_and_withdrawal",
		used_reliant and addictions.has("mentats")
			and is_equal_approx(float(reliant_addiction.get("withdrawal_remaining", -1.0)), 5040.0)
			and is_equal_approx(reliant_remaining, 600.0)
			and not bool(reliant_addiction.get("withdrawal_active", true)),
		"used=%s addictions=%s withdrawal=%.1f remaining=%.1f" % [
			str(used_reliant), str(addictions.keys()),
			float(reliant_addiction.get("withdrawal_remaining", -1.0)), reliant_remaining])

	# ------------------------------------------- 4 expiry -> withdrawal -> cure
	_inv.call("advance_chem_time", 600.0)
	active = _inv.call("get_active_chem_effects")
	addictions = _inv.call("get_chem_addictions")
	var withdrawal: Dictionary = addictions.get("mentats", {})
	mods = _inv.call("get_chem_stat_modifiers")
	var withdrawal_started := bool(withdrawal.get("withdrawal_active", false))
	_expect("expiry_starts_withdrawal",
		active.is_empty() and withdrawal_started
			and int(mods.get("intellect", 0)) == -1 and int(mods.get("awareness", 0)) == -1
			and int(mods.get("presence", 0)) == -1,
		"active=%d withdrawal_active=%s mods=%s" % [
			active.size(), str(withdrawal_started), str(mods)])

	_inv.call("advance_chem_time", 5040.0)
	addictions = _inv.call("get_chem_addictions")
	mods = _inv.call("get_chem_stat_modifiers")
	_expect("withdrawal_expires",
		addictions.is_empty() and mods.is_empty(),
		"addictions=%s mods=%s" % [str(addictions), str(mods)])

	# ------------------------------------------------ 5 save/load: active drug
	_reset_state([])
	_give("psycho", 1)
	_inv.call("use_chem", "psycho", 100)
	_inv.call("advance_chem_time", 100.0)
	active = _inv.call("get_active_chem_effects")
	var before_save_remaining := float(active[0].get("remaining", -1.0)) if active.size() > 0 else -1.0
	var psycho_count_before := int(_inv.call("get_item_count", "psycho"))
	var saved: Dictionary = _inv.call("get_save_data")
	_inv.call("clear_chems")
	var cleared: bool = (_inv.call("get_active_chem_effects") as Array).is_empty()
	_inv.call("load_save_data", saved)
	active = _inv.call("get_active_chem_effects")
	var loaded_remaining := float(active[0].get("remaining", -1.0)) if active.size() > 0 else -1.0
	var psycho_count_after := int(_inv.call("get_item_count", "psycho"))
	_expect("save_load_active_chem",
		cleared and active.size() == 1
			and is_equal_approx(before_save_remaining, 500.0)
			and is_equal_approx(loaded_remaining, 500.0)
			and psycho_count_before == psycho_count_after,
		"before=%.1f loaded=%.1f active=%d psycho_count=%d/%d" % [
			before_save_remaining, loaded_remaining, active.size(),
			psycho_count_before, psycho_count_after])

	_inv.call("advance_chem_time", 500.0)
	active = _inv.call("get_active_chem_effects")
	_expect("saved_chem_still_expires", active.is_empty(), "active=%d" % active.size())

	# ------------------------------------- 6 save/load: withdrawal round trip
	_reset_state([])
	_give("daytripper", 1)
	_inv.call("use_chem", "daytripper", 1)
	_inv.call("advance_chem_time", 900.0)
	_inv.call("advance_chem_time", 100.0)
	addictions = _inv.call("get_chem_addictions")
	var before_wd := float((addictions.get("daytripper", {}) as Dictionary).get("withdrawal_remaining", -1.0))
	var saved_wd: Dictionary = _inv.call("get_save_data")
	_inv.call("clear_chems")
	_inv.call("load_save_data", saved_wd)
	addictions = _inv.call("get_chem_addictions")
	var wd_entry: Dictionary = addictions.get("daytripper", {})
	var after_wd := float(wd_entry.get("withdrawal_remaining", -1.0))
	_expect("save_load_withdrawal",
		addictions.has("daytripper") and bool(wd_entry.get("withdrawal_active", false))
			and is_equal_approx(before_wd, 9980.0) and is_equal_approx(after_wd, 9980.0),
		"withdrawal_active=%s before=%.1f after=%.1f" % [
			str(wd_entry.get("withdrawal_active", false)), before_wd, after_wd])

	# ------------------------------------------------------- 7 candy is food
	_reset_state([])
	_give("candy", 1)
	var candy_used := bool(_inv.call("use_chem", "candy", 1))
	_expect("candy_is_not_a_chem",
		not candy_used
			and (_inv.call("get_active_chem_effects") as Array).is_empty()
			and (_inv.call("get_chem_addictions") as Dictionary).is_empty()
			and int(_inv.call("get_item_count", "candy")) == 1,
		"used=%s active=%d addictions=%d candy=%d" % [
			str(candy_used), (_inv.call("get_active_chem_effects") as Array).size(),
			(_inv.call("get_chem_addictions") as Dictionary).size(),
			int(_inv.call("get_item_count", "candy"))])

## Clears chem state + inventory and forces the requested traits on the player.
func _reset_state(traits: Array) -> void:
	_inv.call("clear_chems")
	_inv.call("clear")
	var player_data: Dictionary = _gm.get("player_data")
	player_data["traits"] = traits.duplicate()
	var chance_mult := 1.0
	var drug_mult := 1.0
	var withdrawal_mult := 1.0
	if traits.has("chem_reliant"):
		chance_mult *= 2.0
		withdrawal_mult *= 0.5
	if traits.has("chem_resistant"):
		chance_mult *= 0.5
		drug_mult *= 0.5
	var derived = player_data.get("derived", {})
	if typeof(derived) == TYPE_DICTIONARY:
		(derived as Dictionary)["addiction_chance_multiplier"] = chance_mult
		(derived as Dictionary)["drug_duration_multiplier"] = drug_mult
		(derived as Dictionary)["withdrawal_duration_multiplier"] = withdrawal_mult

func _give(item_id: String, amount: int) -> void:
	var def = _db.call("get_item", item_id)
	if def == null:
		push_error("test_chems: unknown item " + item_id)
		return
	_inv.call("add_item", def.create_instance(amount))

func _backup_state() -> void:
	_gm_backup = (_gm.get("player_data") as Dictionary).duplicate(true)
	if _cs:
		_cs_backup = (_cs.get("character_data") as Dictionary).duplicate(true)
	_inv_backup = (_inv.call("get_save_data") as Dictionary).duplicate(true)

func _restore_state() -> void:
	_inv.call("load_save_data", _inv_backup)
	_gm.set("player_data", _gm_backup)
	if _cs:
		_cs.set("character_data", _cs_backup)
	_inv.set_process(true)

func _finish() -> void:
	print("=== SUMMARY ===")
	print("Passed: ", _passed)
	print("Failed: ", _failed)
	print("Total: ", _passed + _failed)
	if _failed > 0:
		print("RESULT: FAIL")
		quit(1)
	else:
		print("RESULT: ALL PASS")
		quit(0)

# ------------------------------------------------------------------- helpers

func _expect(name: String, condition: bool, detail: String = "") -> void:
	if condition:
		_passed += 1
		print("TEST %s: PASS" % name)
	else:
		_failed += 1
		print("TEST %s: FAIL (%s)" % [name, detail])
