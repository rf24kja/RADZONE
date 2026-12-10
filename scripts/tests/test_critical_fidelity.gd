extends SceneTree

# Fallout 2 Critical Hit / Critical Failure Fidelity Tests
# Vanilla reference: fallout2-ce src/combat.cc
#   gCriticalHitTables            combat.cc:189-1786
#   gPlayerCriticalHitTable       combat.cc:1791-1864
#   _cf_table                     combat.cc:1875-1883
#   hit_location_penalty_default  combat.cc:172-182
#   attackComputeCriticalHit      combat.cc:4089-4159
#   attackComputeCriticalFailure  combat.cc:4178-4271
#   jinxed upgrade                combat.cc:3856-3862
#   randomTranslation base rule   random.cc:101-131
#   aimed shot AP                 item.cc:1706-1708

class_name CriticalFidelityTests

var _combat_system
var _item_database
var _test_results = []
var _last_result = {}

func _init():
	load_systems()
	run_all_tests()

func load_systems():
	var item_db_script = preload("res://scripts/systems/item_database.gd")
	_item_database = item_db_script.new()
	_item_database._load_all_data()
	var combat_script = preload("res://scripts/systems/combat_system.gd")
	_combat_system = combat_script.new()
	# Not added to the tree (headless SceneTree script): call the loader directly.
	_combat_system._load_critical_tables()
	_combat_system._item_database = _item_database
	_combat_system.action_performed.connect(_on_action_performed)

func _on_action_performed(_attacker_id, _action, _target_id, result):
	_last_result = result

func run_all_tests():
	print("=== FALLOUT 2 CRITICAL HIT FIDELITY TESTS (Vanilla Tables) ===\n")
	
	test_table_structure()
	test_man_table_spot_checks()
	test_non_man_table_differs()
	test_player_critical_table()
	test_critical_failure_table()
	test_massive_stat_check()
	test_called_shot_penalties()
	test_called_shot_ap_and_part_names()
	test_jinxed_player_scope()
	test_jinxed_npc_scope_ignored()
	test_critical_failure_row_mapping()
	
	print_results()

# ---------------------------------------------------------------- fixtures

func _make_fighter(id: String, team: String, extra: Dictionary = {}) -> Dictionary:
	var fighter = {
		"id": id,
		"name": id,
		"team": team,
		"hp": 100,
		"max_hp": 100,
		"ap": 40,
		"max_ap": 40,
		"stats": {
			"might": 5,
			"awareness": 5,
			"vigor": 5,
			"presence": 5,
			"intellect": 5,
			"dexterity": 5,
			"fortune": 5
		},
		"skills": {"small_guns": 0, "melee": 0},
		"armor": {"damage_resistance": {"0": 0}, "damage_threshold": {"0": 0}},
		"weapon": {},
		"position": Vector2.ZERO,
		"status_effects": [],
		"crippled_parts": []
	}
	for key in extra:
		fighter[key] = extra[key]
	return fighter

func _status_target() -> Dictionary:
	return {
		"id": "status_dummy",
		"hp": 50,
		"max_hp": 50,
		"ap": 10,
		"is_alive": true,
		"stats": {
			"might": 5,
			"awareness": 5,
			"vigor": 5,
			"presence": 5,
			"intellect": 5,
			"dexterity": 5,
			"fortune": 5
		},
		"status_effects": [],
		"crippled_parts": []
	}

func _test_weapon() -> Dictionary:
	return {
		"damage_min": 0,
		"damage_max": 0,
		"damage_type": 0,
		"ap_cost": 5,
		"range": 200,
		"skill": "small_guns",
		"skill_required": "small_guns",
		"crit_chance": 0,
		"ammo_type": ""
	}

# ---------------------------------------------------------------- tables

func test_table_structure():
	var tables = _combat_system._crit_tables
	_test_results.append({
		"name": "Kill types parsed from gCriticalHitTables",
		"expected": 19,
		"actual": tables.size(),
		"passed": tables.size() == 19,
		"note": "combat.cc:189 (KillType enum order, 19 vanilla types)"
	})
	
	var nine_locations = true
	var total_entries = 0
	for kill_type in tables:
		var locations = tables[kill_type]
		if locations.size() != 9:
			nine_locations = false
		for location in locations:
			total_entries += locations[location].size()
	_test_results.append({
		"name": "9 hit locations per kill type",
		"expected": true,
		"actual": nine_locations,
		"passed": nine_locations,
		"note": "combat_defs.h HitLocation: HEAD..UNCALLED"
	})
	_test_results.append({
		"name": "Total critical entries (19 x 9 x 6)",
		"expected": 1026,
		"actual": total_entries,
		"passed": total_entries == 1026,
		"note": "CRTICIAL_EFFECT_COUNT = 6 (combat_defs.h:8)"
	})

func test_man_table_spot_checks():
	var man_head = _combat_system._crit_tables["MAN"]["HEAD"]
	var e0 = man_head[0]
	var e0_ok = int(e0["damage_multiplier"]) == 4 and int(e0["effect_flags"]) == 0 \
		and int(e0["stat_check"]) == -1 and int(e0["message_id"]) == 5001 and int(e0["fail_message_id"]) == 5000
	_test_results.append({
		"name": "MAN HEAD[0] = {4, 0, -1, 0, 0, 5001, 5000}",
		"expected": "{4,0,-1,0,0,5001,5000}",
		"actual": str(e0),
		"passed": e0_ok,
		"note": "combat.cc gCriticalHitTables MAN HEAD entry 0"
	})
	
	var man_torso = _combat_system._crit_tables["MAN"]["TORSO"]
	var t5 = man_torso[5]
	var t5_ok = int(t5["damage_multiplier"]) == 6 and str(t5["effect_flags"]) == "DAM_DEAD" \
		and int(t5["message_id"]) == 5021
	_test_results.append({
		"name": "MAN TORSO[5] = {6, DAM_DEAD, -1, 0, 0, 5021, 5000}",
		"expected": "6/DAM_DEAD/5021",
		"actual": str(t5["damage_multiplier"]) + "/" + str(t5["effect_flags"]) + "/" + str(t5["message_id"]),
		"passed": t5_ok,
		"note": "combat.cc: TORSO mirrors UNCALLED block"
	})
	
	var e1 = man_head[1]
	var e1_ok = str(e1["effect_flags"]) == "DAM_BYPASS" and str(e1["stat_check"]) == "STAT_ENDURANCE" \
		and int(e1["stat_mod"]) == 0 and str(e1["failure_effect"]) == "DAM_KNOCKED_OUT"
	_test_results.append({
		"name": "MAN HEAD[1] bypass + ENDURANCE check",
		"expected": "DAM_BYPASS / STAT_ENDURANCE+0 / DAM_KNOCKED_OUT",
		"actual": str(e1["effect_flags"]) + " / " + str(e1["stat_check"]) + "+" + str(e1["stat_mod"]) + " / " + str(e1["failure_effect"]),
		"passed": e1_ok,
		"note": "combat.cc:4530-4532 bypass; massive check combat.cc:4134-4139"
	})

func test_non_man_table_differs():
	# SUPER_MUTANT HEAD is the vanilla mutant row, not a MAN fallback:
	# {4,DAM_BYPASS,STAT_ENDURANCE,-1,DAM_KNOCKED_DOWN,5301} where MAN has stat_mod 0.
	var sm_head = _combat_system._crit_tables["SUPER_MUTANT"]["HEAD"]
	var man_head = _combat_system._crit_tables["MAN"]["HEAD"]
	var sm_ok = int(sm_head[1]["damage_multiplier"]) == 4 \
		and str(sm_head[1]["stat_check"]) == "STAT_ENDURANCE" \
		and int(sm_head[1]["stat_mod"]) == -1 \
		and str(sm_head[1]["failure_effect"]) == "DAM_KNOCKED_DOWN" \
		and int(sm_head[5]["damage_multiplier"]) == 6 \
		and str(sm_head[5]["effect_flags"]) == "DAM_DEAD"
	_test_results.append({
		"name": "SUPER_MUTANT HEAD differs from MAN (no fallback)",
		"expected": "HEAD[1] mult 4 / STAT_ENDURANCE-1 / DAM_KNOCKED_DOWN",
		"actual": "HEAD[1] mult " + str(sm_head[1]["damage_multiplier"]) + " / " + str(sm_head[1]["stat_check"]) + str(sm_head[1]["stat_mod"]) + " / " + str(sm_head[1]["failure_effect"]),
		"passed": sm_ok,
		"note": "combat.cc SUPER_MUTANT block; MAN stat_mod is 0 there"
	})
	_test_results.append({
		"name": "MAN and SUPER_MUTANT tables are distinct objects",
		"expected": true,
		"actual": man_head[1]["stat_mod"] != sm_head[1]["stat_mod"],
		"passed": int(man_head[1]["stat_mod"]) != int(sm_head[1]["stat_mod"]),
		"note": "guards against the old MAN-everywhere fallback"
	})

func test_player_critical_table():
	var head0 = _combat_system._player_crit_table["HEAD"][0]
	var ok = int(head0["damage_multiplier"]) == 3 and int(head0["effect_flags"]) == 0 \
		and int(head0["message_id"]) == 6500 and int(head0["fail_message_id"]) == 5000
	_test_results.append({
		"name": "Player table HEAD[0] = {3, 0, -1, 0, 0, 6500, 5000}",
		"expected": "3/0/6500",
		"actual": str(head0["damage_multiplier"]) + "/" + str(head0["effect_flags"]) + "/" + str(head0["message_id"]),
		"passed": ok,
		"note": "combat.cc:1791-1864 gPlayerCriticalHitTable"
	})
	
	var player_entry = _combat_system._get_critical_table_entry("MAN", "HEAD", 0, true)
	var npc_entry = _combat_system._get_critical_table_entry("MAN", "HEAD", 0, false)
	_test_results.append({
		"name": "Player target uses the player table (mult 3 vs 4)",
		"expected": "player 3, npc 4",
		"actual": "player " + str(player_entry["damage_multiplier"]) + ", npc " + str(npc_entry["damage_multiplier"]),
		"passed": int(player_entry["damage_multiplier"]) == 3 and int(npc_entry["damage_multiplier"]) == 4,
		"note": "combat.cc:4121-4126 defender == gDude selects the player table"
	})

func test_critical_failure_table():
	var cf = _combat_system._critical_failure_table
	_test_results.append({
		"name": "Critical failure table rows (weapon failure types)",
		"expected": 7,
		"actual": cf.size(),
		"passed": cf.size() == 7,
		"note": "combat.cc:1875-1883 _cf_table / WEAPON_CRITICAL_FAILURE_TYPE_COUNT"
	})
	
	var five_columns = true
	for row in cf:
		if row.size() != 5:
			five_columns = false
	_test_results.append({
		"name": "Critical failure effects per row (5)",
		"expected": true,
		"actual": five_columns,
		"passed": five_columns,
		"note": "effect index created from randomBetween(1,100) thresholds, combat.cc:4206-4215"
	})
	
	var row0 = cf[0]
	var row0_ok = int(row0[0]) == 0 and str(row0[1]) == "DAM_LOSE_TURN" and str(row0[2]) == "DAM_LOSE_TURN" \
		and str(row0[3]) == "DAM_HURT_SELF|DAM_KNOCKED_DOWN" and str(row0[4]) == "DAM_CRIP_RANDOM"
	_test_results.append({
		"name": "_cf_table row 0 values",
		"expected": "0 / LOSE_TURN / LOSE_TURN / HURT_SELF|KNOCKED_DOWN / CRIP_RANDOM",
		"actual": str(row0),
		"passed": row0_ok,
		"note": "combat.cc:1876"
	})

func test_massive_stat_check():
	# MAN HEAD[1]: {4, DAM_BYPASS, STAT_ENDURANCE, 0, DAM_KNOCKED_OUT, ...}
	# Vanilla combat.cc:4134-4139: if massiveCriticalStat != -1 and the defender's
	# statRoll <= ROLL_FAILURE, the massive flags are added on top of the normal flags.
	var entry = _combat_system._crit_tables["MAN"]["HEAD"][1]
	var attacker = {"id": "crit_attacker", "hp": 50, "ap": 10, "stats": {}}
	var runs = 200
	var bypass_applied = 0
	var knockout_applied = 0
	seed(424242)
	for i in range(runs):
		var target = _status_target()
		var applied = _combat_system._apply_critical_effect(target, attacker, entry, 10)
		var has_bypass = false
		var has_ko = false
		for effect in applied:
			if str(effect.get("flag", "")) == "DAM_BYPASS":
				has_bypass = true
			if str(effect.get("flag", "")) == "DAM_KNOCKED_OUT":
				has_ko = true
		if has_bypass:
			bypass_applied += 1
		if has_ko:
			knockout_applied += 1
	
	_test_results.append({
		"name": "Massive check: base flags applied every run (DAM_BYPASS)",
		"expected": runs,
		"actual": bypass_applied,
		"passed": bypass_applied == runs,
		"note": "effect_flags are unconditional, combat.cc:4121-4133"
	})
	_test_results.append({
		"name": "Massive check: failure effect occurs on some runs only",
		"expected": "0 < ko < " + str(runs),
		"actual": knockout_applied,
		"passed": knockout_applied > 0 and knockout_applied < runs,
		"note": "STAT_ENDURANCE+0 vs roll 1-10 -> ~50%, combat.cc:4134-4139"
	})

# ---------------------------------------------------------------- called shots

func _fresh_called_shot_chance(body_part: int, melee: bool = false) -> int:
	"""Measure one called-shot hit chance in an isolated fight.

	Each measurement starts a fresh combat so that legacy _apply_body_part_effect
	status effects (stun / disarm / knockdown ...) from a previous shot cannot
	leak into the next measurement.
	"""
	var stats = {"might": 5, "awareness": 5, "vigor": 5, "presence": 5, "intellect": 5, "dexterity": 5, "fortune": 5}
	var weapon = _test_weapon()
	if melee:
		weapon["skill"] = "melee"
		weapon["skill_required"] = "melee"
	var attacker_fixture = _make_fighter("atk", "player", {"skills": {"small_guns": 40, "melee": 40}, "stats": stats})
	attacker_fixture["weapon"] = weapon
	var target_fixture = _make_fighter("tgt", "enemy")
	_combat_system.start_combat([attacker_fixture, target_fixture])
	_last_result = {}
	_combat_system.perform_called_shot_direct("atk", "tgt", body_part)
	return int(_last_result.get("hit_chance", 0))

func test_called_shot_penalties():
	# combat.cc:172-182 hit_location_penalty_default (HitLocation order) and
	# combat.cc:4437-4441: ranged -> + penalty, melee/unarmed -> + penalty / 2.
	var expectations = [
		{"part": 0, "name": "HEAD", "delta": -40},
		{"part": 2, "name": "LEFT_ARM", "delta": -30},
		{"part": 3, "name": "RIGHT_ARM", "delta": -30},
		{"part": 4, "name": "LEFT_LEG", "delta": -20},
		{"part": 5, "name": "RIGHT_LEG", "delta": -20},
		{"part": 6, "name": "EYES", "delta": -60},
		{"part": 7, "name": "GROIN", "delta": -30}
	]
	
	# BodyPart enum: HEAD 0, TORSO 1, LEFT_ARM 2, RIGHT_ARM 3, LEFT_LEG 4, RIGHT_LEG 5, EYES 6, GROIN 7
	for exp in expectations:
		var torso_chance = _fresh_called_shot_chance(1)
		var chance = _fresh_called_shot_chance(int(exp.part))
		var expected = torso_chance + int(exp.delta)
		_test_results.append({
			"name": "Called shot penalty (" + str(exp.name) + ")",
			"expected": expected,
			"actual": chance,
			"passed": chance == expected,
			"note": "fresh fight each measurement; torso " + str(torso_chance) + " " + str(exp.delta) + " (combat.cc:172-182, 4437-4441 ranged)"
		})
	
	# Melee weapons halve the location penalty (integer division).
	var melee_torso = _fresh_called_shot_chance(1, true)
	var melee_head = _fresh_called_shot_chance(0, true)
	_test_results.append({
		"name": "Called shot penalty (HEAD, melee = half)",
		"expected": melee_torso - 20,
		"actual": melee_head,
		"passed": melee_head == melee_torso - 20,
		"note": "-40/2 = -20 (integer division, combat.cc:4439-4441)"
	})

func test_called_shot_ap_and_part_names():
	var stats = {"might": 5, "awareness": 5, "vigor": 5, "presence": 5, "intellect": 5, "dexterity": 5, "fortune": 5}
	var attacker_fixture = _make_fighter("atk", "player", {"skills": {"small_guns": 40}, "stats": stats})
	attacker_fixture["weapon"] = _test_weapon()
	var target_fixture = _make_fighter("tgt", "enemy")
	_combat_system.start_combat([attacker_fixture, target_fixture])
	
	var actor = _combat_system._get_participant("atk")
	actor.ap = 40
	_combat_system.perform_called_shot_direct("atk", "tgt", 0)
	var ap_cost = int(_last_result.get("ap_cost", -1))
	_test_results.append({
		"name": "Called shot AP cost = base 5 + 1 (item.cc:1706-1708)",
		"expected": 6,
		"actual": ap_cost,
		"passed": ap_cost == 6,
		"note": "no per-location multiplier in vanilla"
	})
	
	var names = {0: "HEAD", 1: "TORSO", 2: "LEFT_ARM", 3: "RIGHT_ARM", 4: "LEFT_LEG", 5: "RIGHT_LEG", 6: "EYES", 7: "GROIN"}
	var names_ok = true
	var got = {}
	for part in names:
		actor.ap = 40
		_combat_system.perform_called_shot_direct("atk", "tgt", part)
		got[part] = str(_last_result.get("body_part_name", "?"))
		if got[part] != names[part]:
			names_ok = false
	_test_results.append({
		"name": "Called shot part names match the project BodyPart enum",
		"expected": str(names),
		"actual": str(got),
		"passed": names_ok,
		"note": "_get_hit_location_name maps BodyPart -> vanilla table key (old array was shifted)"
	})

# ---------------------------------------------------------------- jinxed scope

func test_jinxed_player_scope():
	# combat.cc:3856-3862: on ROLL_FAILURE, IF the PLAYER selected Jinxed and
	# randomBetween(0,1) == 1, the roll upgrades to ROLL_CRITICAL_FAILURE.
	seed(9091)
	var stats = {"might": 5, "awareness": 0, "vigor": 5, "presence": 5, "intellect": 5, "dexterity": 5, "fortune": 1}
	var player_fixture = _make_fighter("player1", "player", {"traits": ["jinxed"]})
	var npc_weapon = _test_weapon()
	npc_weapon["ap_cost"] = 0
	var npc_fixture = _make_fighter("npc1", "enemy", {"stats": stats, "weapon": npc_weapon, "skills": {"small_guns": 0}, "hp": 5000, "max_hp": 5000})
	var target_fixture = _make_fighter("tgt", "player", {"hp": 100000, "max_hp": 100000, "stats": {"might": 5, "awareness": 5, "vigor": 5, "presence": 5, "intellect": 5, "dexterity": 10, "fortune": 5}})
	_combat_system.start_combat([player_fixture, npc_fixture, target_fixture])
	
	var attempts = 300
	var critical_failures = 0
	var jinxed_failures = 0
	for i in range(attempts):
		var npc = _combat_system._get_participant("npc1")
		npc.ap = 40
		npc.is_alive = true
		_last_result = {}
		_combat_system.perform_attack_direct("npc1", "tgt", "normal")
		if int(_last_result.get("result", -1)) == 3:  # CombatResult.CRITICAL_FAILURE
			critical_failures += 1
			if str(_last_result.get("critical_failure_source", "")) == "jinxed":
				jinxed_failures += 1
	
	print("  [probe] jinxed scope: ", jinxed_failures, " jinxed / ", critical_failures, " total CF over ", attempts, " attacks")
	_test_results.append({
		"name": "Jinxed (player selected): NPC misses upgrade to critical failure",
		"expected": "> 20 of " + str(attempts),
		"actual": str(jinxed_failures) + " jinxed / " + str(critical_failures) + " total CF",
		"passed": jinxed_failures > 20,
		"note": "combat.cc:3856-3862 applies to the player's trait, not the attacker's"
	})

func test_jinxed_npc_scope_ignored():
	# A non-player participant carrying "jinxed" in its own trait dict must not upgrade.
	# (The vanilla margin rule from random.cc:101-131 still applies, so the assertion is
	# that NO critical failure has source == "jinxed".)
	seed(31337)
	var stats = {"might": 5, "awareness": 0, "vigor": 5, "presence": 5, "intellect": 5, "dexterity": 5, "fortune": 1}
	var player_fixture = _make_fighter("player2", "player", {"traits": []})
	var npc_weapon = _test_weapon()
	npc_weapon["ap_cost"] = 0
	var npc_fixture = _make_fighter("npc2", "enemy", {"stats": stats, "weapon": npc_weapon, "skills": {"small_guns": 0}, "traits": ["jinxed"], "hp": 5000, "max_hp": 5000, "derived": {"jinxed": true}})
	var target_fixture = _make_fighter("tgt2", "player", {"hp": 100000, "max_hp": 100000, "stats": {"might": 5, "awareness": 5, "vigor": 5, "presence": 5, "intellect": 5, "dexterity": 10, "fortune": 5}})
	_combat_system.start_combat([player_fixture, npc_fixture, target_fixture])
	
	var attempts = 300
	var jinxed_failures = 0
	var margin_failures = 0
	for i in range(attempts):
		var npc = _combat_system._get_participant("npc2")
		npc.ap = 40
		npc.is_alive = true
		_last_result = {}
		_combat_system.perform_attack_direct("npc2", "tgt2", "normal")
		if int(_last_result.get("result", -1)) == 3:
			if str(_last_result.get("critical_failure_source", "")) == "jinxed":
				jinxed_failures += 1
			else:
				margin_failures += 1
	
	print("  [probe] npc-only jinxed: ", jinxed_failures, " jinxed / ", margin_failures, " margin CF")
	_test_results.append({
		"name": "Jinxed held only by an NPC: no jinxed upgrade",
		"expected": 0,
		"actual": jinxed_failures,
		"passed": jinxed_failures == 0,
		"note": "base margin rule still produces " + str(margin_failures) + " CF (random.cc:101-131)"
	})

func test_critical_failure_row_mapping():
	# _cf_table row 3 (item.cc criticalFailureType 3) = {DAM_LOSE_TURN,
	# DAM_LOSE_TURN|DAM_LOSE_AMMO, DAM_DROP|DAM_LOSE_TURN, DAM_RANDOM_HIT,
	# DAM_EXPLODE|DAM_LOSE_TURN} (combat.cc:1878), so 4 of its 5 columns cost the
	# attacker its turn. Effect index distribution with LUCK 5 (chance =
	# randomBetween(1,100) - 5*(luck-5), thresholds <=20/50/75/95/else:
	# combat.cc:4203-4215) is 20/30/25/20/5 %, so the LOSE_TURN rate is
	# 0.20 + 0.30 + 0.25 + 0.05 = 0.80. The expectation is derived from the loaded
	# table itself instead of the hard-coded 40/40 the previous version asserted.
	var row: Array = _combat_system._critical_failure_table[3]
	var lose_turn_columns = 0
	for cell in row:
		if _flag_list_has(str(cell), "DAM_LOSE_TURN"):
			lose_turn_columns += 1
	var weights = [20, 30, 25, 20, 5]
	var expected_rate = 0.0
	for i in range(weights.size()):
		if _flag_list_has(str(row[i]), "DAM_LOSE_TURN"):
			expected_rate += float(weights[i]) / 100.0
	seed(555)
	var weapon = {
		"critical_failure_type": 3,
		"damage_min": 1,
		"damage_max": 1,
		"damage_type": 0,
		"skill_required": "small_guns"
	}
	var lost_turn = 0
	var runs = 400
	for i in range(runs):
		var attacker = _status_target()
		attacker["id"] = "cf_attacker"
		attacker["hp"] = 50
		attacker["ap"] = 10
		_combat_system._apply_critical_failure(attacker, weapon)
		if int(attacker["ap"]) == 0:
			lost_turn += 1
	var observed_rate = float(lost_turn) / float(runs)
	var tolerance = 0.10
	_test_results.append({
		"name": "Critical failure type 3 loses turn at the row-3 rate",
		"expected": "%.2f +- %.2f" % [expected_rate, tolerance],
		"actual": "%.3f (%d/%d)" % [observed_rate, lost_turn, runs],
		"passed": lose_turn_columns == 4 and abs(observed_rate - expected_rate) <= tolerance,
		"note": "combat.cc:1878 row 3, DAM_LOSE_TURN in %d/5 columns; AP zeroed at :4235-4237" % lose_turn_columns
	})
	
	# Effect index 0 of row 0 is a plain 0 (no effect) - a weapon with failure type 0 can fail
	# without any consequence depending on the roll.
	_test_results.append({
		"name": "Critical failure table effect index 0 of row 0 is empty",
		"expected": 0,
		"actual": int(_combat_system._critical_failure_table[0][0]),
		"passed": int(_combat_system._critical_failure_table[0][0]) == 0,
		"note": "combat.cc:1876 first cell = 0 -> no flags, attackComputeCriticalFailure returns 0"
	})

# ---------------------------------------------------------------- reporting

func _flag_list_has(flags_value: String, flag: String) -> bool:
	"""True when a "DAM_A|DAM_B" string (or "0") contains the given flag."""
	if flags_value == "" or flags_value == "0":
		return false
	for part in flags_value.split("|"):
		if part.strip_edges() == flag:
			return true
	return false

func print_results():
	print("\n=== SUMMARY ===")
	var passed = 0
	var failed = 0
	for result in _test_results:
		if bool(result.passed):
			passed += 1
			print("✅ PASS | " + str(result.name))
		else:
			failed += 1
			print("❌ FAIL | " + str(result.name))
			print("     Expected: " + str(result.expected))
			print("     Actual:   " + str(result.actual))
		if result.has("note"):
			print("     Note: " + str(result.note))
	
	print("\nPassed: " + str(passed))
	print("Failed: " + str(failed))
	print("Total:  " + str(passed + failed))
	
	if failed == 0:
		print("\n🎉 ALL CRITICAL FIDELITY TESTS PASSED")
		quit(0)
	else:
		print("\n⚠️  " + str(failed) + " test(s) failed - critical system needs correction")
		quit(1)
