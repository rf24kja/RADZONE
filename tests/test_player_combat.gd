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

	# Weapon data mapping (D-4): item database fields -> combat fields.
	var weapons_file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/weapons.json"))
	_check("weapons.json loads", weapons_file != null and weapons_file.has("weapons"))
	var knife: Dictionary = weapons_file["weapons"][0]
	var mapped: Dictionary = gm.build_combat_weapon(knife)
	_check("mapped damage_min", int(mapped.get("damage_min", -1)) == int(knife.get("damage_min", 0)))
	_check("mapped damage_max", int(mapped.get("damage_max", -1)) == int(knife.get("damage_max", 0)))
	_check("mapped damage_type enum (MELEE=6)", int(mapped.get("damage_type", -1)) == 6)
	_check("mapped skill from skill_required", str(mapped.get("skill", "")) == str(knife.get("skill_required", "")))
	_check("mapped ap_cost", int(mapped.get("ap_cost", -1)) == int(knife.get("ap_cost", 0)))
	_check("empty weapon maps to empty", gm.build_combat_weapon({}).is_empty())

	# Mobile attack path: no explicit target -> nearest enemy, player's turn.
	var foe2 := {"id": "foe2", "name": "Foe2", "team": "enemy", "hp": 30, "max_hp": 30, "ap": 5, "max_ap": 5, "stats": {"might": 5, "awareness": 5, "vigor": 5, "presence": 5, "intellect": 5, "dexterity": 5, "fortune": 5}, "skills": {}}
	gm.start_combat([foe2])
	var me = cs._get_participant("player")
	var other = cs._get_participant("foe2")
	_check("participants get default positions", me != null and me.has("position") and other != null and other.has("position"))
	me["weapon"] = {"damage_min": 5, "damage_max": 5, "damage_type": 0, "ap_cost": 3, "range": 100.0, "skill": "small_guns", "crit_chance": 0, "crit_multiplier": 1.0, "ammo_type": "", "caliber": "", "magazine_capacity": 0, "current_ammo": 0}
	me["ap"] = 10
	cs._current_turn_index = cs._turn_order.find("player")
	_check("default attack target is nearest enemy", cs._find_nearest_enemy("player") == "foe2")
	_check("mobile attack without target executes", cs.perform_player_action("attack") == true)
	cs.force_end_combat()

	# Ammo economy: firing consumes rounds, an empty magazine blocks the shot,
	# and the player reloads from the real inventory.
	var foe3 := {"id": "foe3", "name": "Foe3", "team": "enemy", "hp": 50, "max_hp": 50, "ap": 5, "max_ap": 5, "stats": {"might": 5, "awareness": 5, "vigor": 5, "presence": 5, "intellect": 5, "dexterity": 5, "fortune": 5}, "skills": {}}
	gm.start_combat([foe3])
	var gunner = cs._get_participant("player")
	gunner["weapon"] = {"damage_min": 3, "damage_max": 3, "damage_type": 0, "ap_cost": 2, "range": 100.0, "skill": "small_guns", "crit_chance": 0, "crit_multiplier": 1.0, "ammo_type": "10mm_standard", "magazine_capacity": 2, "current_ammo": 2, "reload_ap_cost": 1}
	gunner["ap"] = 10
	cs._current_turn_index = cs._turn_order.find("player")
	_check("shot consumes one round", cs.perform_player_action("attack") == true and int(gunner["weapon"]["current_ammo"]) == 1)
	_check("second shot consumes last round", cs.perform_player_action("attack") == true and int(gunner["weapon"]["current_ammo"]) == 0)
	var ap_before := int(gunner["ap"])
	_check("empty magazine blocks the shot", cs._perform_attack("player", "foe3", "normal") == false)
	_check("blocked shot costs no AP", int(gunner["ap"]) == ap_before)
	_check("reload without ammo fails", cs._perform_reload("player") == false)
	_check("failed reload costs no AP", int(gunner["ap"]) == ap_before)
	var inv = root.get_node_or_null("Inventory")
	_check("Inventory autoload exists", inv != null)
	if inv:
		inv.add_item({"item_id": "10mm_standard", "amount": 5})
		var have_before := int(inv.get_item_count("10mm_standard"))
		_check("reload with ammo succeeds", cs._perform_reload("player") == true)
		_check("magazine refilled from inventory", int(gunner["weapon"]["current_ammo"]) == 2)
		_check("inventory ammo consumed", int(inv.get_item_count("10mm_standard")) == have_before - 2)
	cs.force_end_combat()

	# Burst fires every loaded round in one action (not one shot for the price of three).
	var foe6 := {"id": "foe6", "name": "Foe6", "team": "enemy", "hp": 500, "max_hp": 500, "ap": 5, "max_ap": 5, "stats": {"might": 5, "awareness": 5, "vigor": 5, "presence": 5, "intellect": 5, "dexterity": 5, "fortune": 5}, "skills": {}}
	gm.start_combat([foe6])
	var burst_gunner = cs._get_participant("player")
	burst_gunner["weapon"] = {"damage_min": 2, "damage_max": 2, "damage_type": 0, "ap_cost": 2, "range": 100.0, "skill": "small_guns", "crit_chance": 0, "crit_multiplier": 1.0, "ammo_type": "", "magazine_capacity": 10, "current_ammo": 5, "burst_shots": 3}
	burst_gunner["ap"] = 10
	cs._current_turn_index = cs._turn_order.find("player")
	var burst_target = cs._get_participant("foe6")
	var events: Array = []
	var collect = func(_attacker_id: String, action: String, _target_id: String, data: Dictionary) -> void:
		if action == "attack":
			events.append(data)
	cs.action_performed.connect(collect)
	_check("burst attack executes", cs._perform_attack("player", "foe6", "burst") == true)
	_check("burst consumed burst_shots rounds", int(burst_gunner["weapon"]["current_ammo"]) == 2)
	var burst_damage := 0
	for e in events:
		burst_damage += int(e.get("damage", 0))
	_check("burst damage is the sum of all resolved rounds", 500 - int(burst_target["hp"]) == burst_damage)
	burst_gunner["weapon"]["current_ammo"] = 1
	cs._perform_attack("player", "foe6", "burst")
	_check("burst drains only loaded rounds", int(burst_gunner["weapon"]["current_ammo"]) == 0)
	cs.action_performed.disconnect(collect)
	cs.force_end_combat()
	# Let any deferred _end_turn from the low-AP burst run while combat is
	# inactive (its guard drops it) so it cannot advance the next combat.
	await process_frame
	await process_frame

	# Item use in combat costs AP and applies the effect to the combatant.
	gm.start_combat([{"id": "foe7", "name": "Foe7", "team": "enemy", "hp": 50, "max_hp": 50, "ap": 5, "max_ap": 5, "stats": {}, "skills": {}}])
	var item_db = root.get_node_or_null("ItemDatabase")
	var heal_def := ItemDefinition.new()
	heal_def.item_id = "combat_test_heal"
	heal_def.is_usable = true
	heal_def.use_effect = "heal_hp:10"
	item_db.register_item(heal_def)
	inv.add_item({"item_id": "combat_test_heal", "amount": 1, "instance_id": ""})
	var user = cs._get_participant("player")
	cs._current_turn_index = cs._turn_order.find("player")
	user["hp"] = 20
	user["max_hp"] = 100
	user["ap"] = 10
	gm.player_data["hp"] = 20
	gm.player_data["max_hp"] = 100
	var used: bool = cs.perform_player_action("use_item", "", {"item_id": "combat_test_heal"})
	_check("combat item use heals the combatant", used and int(user["hp"]) == 30 and int(gm.player_data["hp"]) == 30)
	_check("combat item use costs AP and consumes the item", int(user["ap"]) == 6 and int(inv.get_item_count("combat_test_heal")) == 0)
	var ap_before_use := int(user["ap"])
	_check("using a missing item fails without spending AP", cs.perform_player_action("use_item", "", {"item_id": "combat_test_heal"}) == false and int(user["ap"]) == ap_before_use)
	cs.force_end_combat()

	# NPC combat inventory: reloads draw from it and the rest is looted on death.
	gm.start_combat([{"id": "foe9", "name": "Foe9", "team": "enemy", "hp": 10, "max_hp": 10, "ap": 10, "max_ap": 10, "stats": {}, "skills": {}, "weapon": {"magazine_capacity": 12, "current_ammo": 10, "ammo_type": "10mm_standard", "reload_ap_cost": 3, "item_id": "scrap_pistol"}, "inventory": {"10mm_standard": 5}}])
	var rifleman = cs._get_participant("foe9")
	_check("NPC reload draws from carried inventory", cs._perform_reload("foe9") == true and int(rifleman["weapon"]["current_ammo"]) == 12 and int(rifleman["inventory"].get("10mm_standard", 0)) == 3)
	rifleman["ap"] = 10
	rifleman["weapon"]["current_ammo"] = 0
	rifleman["inventory"] = {}
	_check("NPC without ammo cannot reload", cs._perform_reload("foe9") == false and int(rifleman["weapon"]["current_ammo"]) == 0)
	var ammo_before_loot := int(inv.get_item_count("10mm_standard"))
	var pistol_before_loot := int(inv.get_item_count("scrap_pistol"))
	rifleman["inventory"] = {"10mm_standard": 4}
	rifleman["weapon"]["current_ammo"] = 2
	rifleman["hp"] = 0
	rifleman["is_alive"] = false
	cs._check_combat_end()
	_check("defeated NPC drops carried ammo", int(inv.get_item_count("10mm_standard")) == ammo_before_loot + 6)
	_check("defeated NPC drops the weapon", int(inv.get_item_count("scrap_pistol")) == pistol_before_loot + 1)
	cs._check_combat_end()
	_check("rewards are granted once", int(inv.get_item_count("10mm_standard")) == ammo_before_loot + 6)

	# Unarmed fallback: a weaponless actor punches instead of failing.
	var foe5 := {"id": "foe5", "name": "Foe5", "team": "enemy", "hp": 30, "max_hp": 30, "ap": 100, "max_ap": 100, "stats": {"might": 5, "awareness": 5, "vigor": 5, "presence": 5, "intellect": 5, "dexterity": 5, "fortune": 5}, "skills": {"unarmed": 300}}
	gm.start_combat([foe5])
	var brawler = cs._get_participant("foe5")
	brawler["weapon"] = {}
	brawler["ap"] = 100
	cs._get_participant("player")["hp"] = 100
	gm.player_data["hp"] = 100
	var hp_before := int(cs._get_participant("player")["hp"])
	var any_hit := false
	for i in range(10):
		cs._perform_attack("foe5", "player", "aimed")
		if int(cs._get_participant("player")["hp"]) < hp_before:
			any_hit = true
			break
	_check("weaponless actor attacks unarmed (damage applied)", any_hit)

	# The AI turn must always advance, even when the actor cannot act.
	gm.player_data["hp"] = 100
	cs._get_participant("player")["hp"] = 100
	brawler["ap"] = 10
	cs._current_turn_index = cs._turn_order.find("foe5")
	await cs._ai_take_turn("foe5")
	await process_frame
	await process_frame
	_check("AI turn advances instead of stalling", cs._current_turn_index != cs._turn_order.find("foe5") or not cs._is_active)
	cs.force_end_combat()
	gm.player_data["hp"] = 20

	# World attack: the mobile Attack button outside combat targets the nearest NPC.
	var world = load("res://scenes/world/test_map.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var world_player = world.get_node_or_null("Player")
	var world_npc = world.get_node_or_null("TestNPC")
	_check("world scene has Player and TestNPC", world_player != null and world_npc != null)
	_check("NPC joins the npcs group", world_npc.is_in_group("npcs"))
	var npc_combatant: Dictionary = world_npc.build_combatant()
	_check("NPC combatant id", str(npc_combatant.get("id", "")) == world_npc.get_combat_id())
	_check("NPC combatant is enemy team", str(npc_combatant.get("team", "")) == "enemy")
	_check("NPC combatant has stats and skills", npc_combatant.has("stats") and npc_combatant.has("skills"))
	_check("NPC in attack range", world_player.global_position.distance_to(world_npc.global_position) <= world_player.WORLD_ATTACK_RANGE)

	gm.player_data["hp"] = 20
	gm.player_data["max_hp"] = 20
	var ended_victor := {"value": ""}
	cs.combat_ended.connect(func(victor: String, _rewards: Dictionary): ended_victor["value"] = victor)
	world_player._on_mobile_attack()
	await process_frame
	var world_state: Dictionary = cs.get_combat_state()
	_check("world attack starts combat", bool(world_state.get("is_active", false)))
	_check("world combat has player + NPC", (world_state.get("participants", []) as Array).size() == 2)
	var world_enemy = cs._get_participant(world_npc.get_combat_id())
	_check("world NPC is a combat participant", world_enemy != null)
	if world_enemy != null:
		world_enemy.hp = 0
		world_enemy.is_alive = false
		cs._check_combat_end()
		await process_frame
	_check("victor is player", str(ended_victor["value"]) == "player")
	_check("defeated world NPC is removed", not is_instance_valid(world_npc) or world_npc.is_queued_for_deletion())
	world.queue_free()

	# Bloody Mess trait marks deaths as gory for the UI (visual only).
	gm.player_data["traits"] = ["bloody_mess"]
	cs._on_combatant_death("foe5", "player")
	_check("Bloody Mess marks the death as gory", cs.last_death_gory)
	gm.player_data["traits"] = []
	cs._on_combatant_death("foe5", "player")
	_check("no Bloody Mess means a normal death", not cs.last_death_gory)

	print("RESULT: ", "ALL PASS" if _failed == 0 else "FAIL", " (", _passed, " passed, ", _failed, " failed)")
	quit(0 if _failed == 0 else 1)
