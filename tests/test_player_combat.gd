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

	print("RESULT: ", "ALL PASS" if _failed == 0 else "FAIL", " (", _passed, " passed, ", _failed, " failed)")
	quit(0 if _failed == 0 else 1)
