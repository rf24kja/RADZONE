class_name GameManager
extends Node

const CharacterCreationRules = preload("res://scripts/systems/character_creation.gd")

signal player_died

## Central game state manager. Handles game flow, state persistence, and system coordination.

var save_system
var event_bus
var combat_system
var character_system

var current_state: int = 0  # MAIN_MENU = 0
var current_map: String = "test_map"
var player_data: Dictionary = {}
var world_state: Dictionary = {}
var quest_flags: Dictionary = {}
var game_time: float = 0.0  # In-game hours
var _death_active := false
var _death_overlay: CanvasLayer = null

func _ready() -> void:
	save_system = get_node_or_null("/root/SaveSystem")
	event_bus = get_node_or_null("/root/EventBus")
	combat_system = get_node_or_null("/root/CombatSystem")
	character_system = get_node_or_null("/root/CharacterSystem")
	_load_default_state()
	
	# Connect to EventBus if available, otherwise it will be connected later
	_refresh_eventbus_connections()
	
	# Connect to CombatSystem signals
	if combat_system:
		combat_system.combat_started.connect(_on_combat_started)
		combat_system.combat_ended.connect(_on_combat_ended)
	
	# Connect to CharacterSystem signals
	if character_system:
		character_system.level_up.connect(_on_level_up)
		character_system.xp_gained.connect(_on_xp_gained)
		if character_system.has_signal("radiation_changed"):
			character_system.radiation_changed.connect(_on_radiation_changed)

func _refresh_eventbus_connections() -> void:
	event_bus = get_node_or_null("/root/EventBus")
	if event_bus:
		event_bus.connect("save_requested", _on_save_requested.bind())
		event_bus.connect("load_requested", _on_load_requested.bind())
		event_bus.connect("scene_change_requested", _on_scene_change_requested.bind())

func _get_eventbus() -> Node:
	if not event_bus:
		event_bus = get_node_or_null("/root/EventBus")
	return event_bus

func _get_combat_system() -> Node:
	if not combat_system:
		combat_system = get_node_or_null("/root/CombatSystem")
	return combat_system

func _get_character_system() -> Node:
	if not character_system:
		character_system = get_node_or_null("/root/CharacterSystem")
	return character_system

func _load_default_state() -> void:
	player_data = {
		"name": "Vault Dweller",
		"level": 1,
		"xp": 0,
		"xp_to_next": 1000,
		"hp": 100,
		"max_hp": 100,
		"ap": 10,
		"max_ap": 10,
		"caps": 150,
		"special": {
			"might": 5,
			"awareness": 5,
			"vigor": 5,
			"presence": 5,
			"intellect": 5,
			"dexterity": 5,
			"fortune": 5
		},
		"skills": {
			"small_guns": 0,
			"big_guns": 0,
			"energy_weapons": 0,
			"unarmed": 0,
			"melee": 0,
			"throwing": 0,
			"first_aid": 0,
			"doctor": 0,
			"sneak": 0,
			"lockpick": 0,
			"steal": 0,
			"traps": 0,
			"science": 0,
			"repair": 0,
			"speech": 0,
			"barter": 0,
			"gambling": 0,
			"outdoorsman": 0
		},
		"tag_skills": ["small_guns", "speech", "lockpick"],
		"perks": [],
		"inventory": [],
		"equipment": {
			"weapon": null,
			"armor": null
		},
		"position": Vector2(200, 200)
	}
	world_state = {}
	quest_flags = {}
	game_time = 0.0

## Apply a validated PHASE 1 character-creation config and enter the campaign.
## Returns false (leaving the current state untouched) when the config is invalid.
func apply_character_config(config: Dictionary) -> bool:
	# Legacy saves and imported configs may carry an age outside the vanilla
	# 16..35 range (character_editor.cc characterEditorEditAge()). Clamp it here
	# so an old save still loads; CharacterCreationRules.validate() stays strict
	# for the creation UI, which owns the real player input.
	var config_copy: Dictionary = config.duplicate(true)
	config_copy["age"] = clampi(int(config_copy.get("age", 25)),
		CharacterCreationRules.MIN_AGE, CharacterCreationRules.MAX_AGE)
	config = config_copy

	var validation: Dictionary = CharacterCreationRules.validate(config)
	if not bool(validation.get("ok", false)):
		print("GameManager: character config rejected: ", validation.get("errors", []))
		return false

	var calculated: Dictionary = CharacterCreationRules.calculate(config)
	var character_system = _get_character_system()
	if character_system and character_system.has_method("apply_created_character"):
		character_system.apply_created_character(config, calculated)

	var effective: Dictionary = calculated.get("special_effective", {}).duplicate(true)
	var skills: Dictionary = calculated.get("skills", {}).duplicate(true)
	var derived: Dictionary = calculated.get("derived", {})
	var caps := 150
	var max_hp := int(derived.get("max_hp", 15 + int(effective.get("might", 5)) + int(effective.get("vigor", 5)) * 2))
	var max_ap := int(derived.get("max_action_points", 5 + int(int(effective.get("dexterity", 5)) / 2)))

	player_data = {
		"name": str(config.get("name", "Vault Dweller")).strip_edges(),
		"gender": str(config.get("gender", "male")),
		"age": int(config.get("age", 25)),
		"level": 1,
		"xp": 0,
		"xp_to_next": 1000,
		"hp": max_hp,
		"max_hp": max_hp,
		"ap": max_ap,
		"max_ap": max_ap,
		"caps": caps,
		"special": (config.get("special", {}) as Dictionary).duplicate(true),
		"effective_special": effective,
		"traits": (config.get("traits", []) as Array).duplicate(),
		"skills": skills,
		"tag_skills": (config.get("tag_skills", []) as Array).duplicate(),
		"perks": [],
		"inventory": [],
		"equipment": {
			"weapon": null,
			"armor": null
		},
		"position": Vector2(200, 200)
	}

	# CharacterSystem is the single source of truth for the created character.
	var sheet: Dictionary = get_character_sheet()
	if not sheet.is_empty():
		player_data["hp"] = int(sheet.get("hp", max_hp))
		player_data["max_hp"] = int(sheet.get("max_hp", max_hp))
		player_data["ap"] = int(sheet.get("ap", max_ap))
		player_data["max_ap"] = int(sheet.get("max_ap", max_ap))
		player_data["skills"] = (sheet.get("skills", skills) as Dictionary).duplicate(true)

	world_state = {}
	quest_flags = {}
	game_time = 0.0
	var inventory = get_node_or_null("/root/Inventory")
	if inventory:
		# A new game must never inherit items/equipment from a previous session.
		# Clear equipment slots directly: unequip_item() puts items back into `items`.
		var equipment_slots = inventory.get("equipment")
		if equipment_slots is Dictionary:
			for slot in (equipment_slots as Dictionary).keys():
				equipment_slots[slot] = null
		if inventory.has_method("clear"):
			inventory.call("clear")
		if inventory.has_method("clear_chems"):
			inventory.call("clear_chems")
		inventory.caps = caps
	current_map = "campaign_root"
	change_state(1)
	var event_bus = _get_eventbus()
	if event_bus:
		event_bus.emit("stats_changed", ["special", effective])
	return true

func change_state(new_state: int) -> void:
	if current_state == new_state:
		return
	var old_state = current_state
	current_state = new_state
	_match_state(new_state)
	print("Game state: ", old_state, " -> ", new_state)

func _match_state(state: int) -> void:
	if state != 4:
		_hide_combat_ui()
	match state:
		0:  # MAIN_MENU
			Engine.set_time_scale(1.0)
		1:  # PLAYING
			Engine.set_time_scale(1.0)
		2:  # PAUSED
			Engine.set_time_scale(0.0)
		3:  # DIALOGUE
			Engine.set_time_scale(0.0)
		4:  # COMBAT
			Engine.set_time_scale(1.0)
			_show_combat_ui()
		5:  # INVENTORY
			Engine.set_time_scale(0.0)
		6:  # WORLD_MAP
			Engine.set_time_scale(1.0)
		7:  # GAME_OVER
			Engine.set_time_scale(0.0)

func _show_combat_ui() -> void:
	# CombatUI is a scene, not an autoload: create it on first combat so the
	# in-game combat interface is actually reachable in normal gameplay.
	var combat_ui = get_tree().root.get_node_or_null("CombatUI")
	if combat_ui == null:
		var combat_ui_scene = load("res://scenes/ui/combat_ui.tscn")
		if combat_ui_scene:
			combat_ui = combat_ui_scene.instantiate()
			combat_ui.name = "CombatUI"
			get_tree().root.add_child(combat_ui)
	if combat_ui:
		if combat_ui.has_method("show_combat"):
			combat_ui.call("show_combat")
		elif combat_ui.has_method("show"):
			combat_ui.call("show")

func _hide_combat_ui() -> void:
	var combat_ui = get_tree().root.get_node_or_null("CombatUI")
	if combat_ui:
		if combat_ui.has_method("hide_combat"):
			combat_ui.call("hide_combat")
		elif combat_ui.has_method("hide"):
			combat_ui.call("hide")

func get_player_stat(stat: String) -> int:
	return player_data.special.get(stat, 5)

func set_player_stat(stat: String, value: int) -> void:
	player_data.special[stat] = clamp(value, 1, 10)
	_get_eventbus().emit("stats_changed", [stat, player_data.special[stat]])
	_recalculate_derived_stats()

func modify_player_stat(stat: String, delta: int) -> void:
	set_player_stat(stat, get_player_stat(stat) + delta)

func _recalculate_derived_stats() -> void:
	# Mirror the shared vanilla calculation used at character creation. Traits
	# and level are included; HP/AP are clamped but other derived values are
	# exposed for combat, dialogue and inventory consumers.
	var base_special: Dictionary = player_data.get("special", {})
	var effective: Dictionary = player_data.get("effective_special", base_special)
	var traits: Array = player_data.get("traits", [])
	# Active chem bonuses (and withdrawal penalties) are layered on top of the
	# stored SPECIAL instead of mutating it, so a drug wearing off restores the
	# original values.
	var chem_mods: Dictionary = {}
	var inventory = get_node_or_null("/root/Inventory")
	if inventory and inventory.has_method("get_chem_stat_modifiers"):
		chem_mods = inventory.call("get_chem_stat_modifiers")
	var effective_with_chems: Dictionary = effective.duplicate(true)
	for stat in CharacterCreationRules.SPECIAL_KEYS:
		var chem_delta := int(chem_mods.get(stat, 0))
		if chem_delta != 0:
			effective_with_chems[stat] = int(effective_with_chems.get(stat, 5)) + chem_delta
	var derived: Dictionary = CharacterCreationRules.derive_stats(
		effective_with_chems, traits, int(player_data.get("level", 1)), base_special)
	var chem_ap := int(chem_mods.get("action_points", 0))
	if chem_ap != 0:
		derived["max_action_points"] = int(derived.get("max_action_points", 0)) + chem_ap
	player_data["derived"] = derived.duplicate(true)
	player_data.max_hp = int(derived.get("max_hp", player_data.max_hp))
	player_data.hp = min(int(player_data.hp), player_data.max_hp)
	player_data.max_ap = int(derived.get("max_action_points", player_data.max_ap))
	player_data.ap = min(int(player_data.ap), player_data.max_ap)

func add_xp(amount: int) -> void:
	player_data.xp += amount
	while player_data.xp >= player_data.xp_to_next:
		_level_up()

func _level_up() -> void:
	player_data.xp -= player_data.xp_to_next
	player_data.level += 1
	player_data.xp_to_next = int(player_data.xp_to_next * 1.5)
	_get_eventbus().emit("level_up", [player_data.level, 0, false])
	print("Level up! Now level ", player_data.level)

func add_quest_flag(quest_id: String, flag: String, value: Variant = true) -> void:
	if not quest_flags.has(quest_id):
		quest_flags[quest_id] = {}
	quest_flags[quest_id][flag] = value
	_get_eventbus().emit("quest_updated", [quest_id, flag])

func get_quest_flag(quest_id: String, flag: String, default: Variant = false) -> Variant:
	return quest_flags.get(quest_id, {}).get(flag, default)

func clear_quest_flag(quest_id: String) -> void:
	if quest_flags.has(quest_id):
		quest_flags.erase(quest_id)
		_get_eventbus().emit("quest_updated", [quest_id, "cleared"])

func set_world_state(key: String, value: Variant) -> void:
	world_state[key] = value

func get_world_state(key: String, default: Variant = null) -> Variant:
	return world_state.get(key, default)

func advance_time(hours: float) -> void:
	game_time += hours

func get_save_data() -> Dictionary:
	var inventory = get_node_or_null("/root/Inventory")
	var trade_system = get_node_or_null("/root/TradeSystem")
	return {
		"version": 2,
		"player": player_data,
		"inventory": inventory.get_save_data() if inventory else [],
		"merchants": trade_system.get_save_data() if trade_system else {},
		"world": world_state,
		"quests": quest_flags,
		"time": game_time,
		"map": current_map
	}

func _migrate_save_data(data: Dictionary) -> Dictionary:
	"""Migrate save data from older versions to current version."""
	var version = data.get("version", 1)
	var migrated = data.duplicate(true)
	
	# Migration from v1 to v2: SPECIAL attribute rename
	if version < 2:
		print("SaveSystem: Migrating save from v", version, " to v2")
		migrated = _migrate_v1_to_v2(migrated)
		migrated["version"] = 2
	
	return migrated

func _migrate_v1_to_v2(data: Dictionary) -> Dictionary:
	"""Migrate v1 saves with old SPECIAL names to v2 with new names."""
	var migrated = data.duplicate(true)
	
	# Mapping old SPECIAL keys to new keys
	var special_mapping = {
		"strength": "might",
		"perception": "awareness",
		"endurance": "vigor",
		"charisma": "presence",
		"intelligence": "intellect",
		"agility": "dexterity",
		"luck": "fortune"
	}
	
	# Migrate player.special
	var player = migrated.get("player", {})
	var old_special = player.get("special", {})
	var new_special = {}
	
	for old_key in old_special:
		var new_key = special_mapping.get(old_key, old_key)
		# Preserve value; if both old and new exist, prefer old (deterministic)
		if not new_special.has(new_key):
			new_special[new_key] = old_special[old_key]
	
	# Preserve all other player fields, only replace special
	player.special = new_special
	migrated.player = player
	
	# Note: CharacterSystem is the source of truth for derived stats
	# GameManager will recalculate derived stats on load
	return migrated

func load_save_data(data: Dictionary) -> void:
	_clear_death_state()
	# Migrate save data if needed
	var migrated_data = _migrate_save_data(data)
	
	player_data = migrated_data.get("player", player_data)
	# Legacy saves may store an age outside the vanilla 16..35 range; clamp on
	# load instead of failing so old characters stay playable.
	if typeof(player_data) == TYPE_DICTIONARY and player_data.has("age"):
		player_data["age"] = clampi(int(player_data["age"]),
			CharacterCreationRules.MIN_AGE, CharacterCreationRules.MAX_AGE)
	world_state = migrated_data.get("world", {})
	quest_flags = migrated_data.get("quests", {})
	game_time = migrated_data.get("time", 0.0)
	current_map = migrated_data.get("map", "test_map")
	
	var inventory = get_node_or_null("/root/Inventory")
	if inventory:
		inventory.load_save_data(migrated_data.get("inventory", []))
	
	# Restore merchant stock/caps. Older saves have no "merchants" key -> skip.
	var trade_system = get_node_or_null("/root/TradeSystem")
	if trade_system and migrated_data.has("merchants"):
		trade_system.load_save_data(migrated_data.get("merchants", {}))
	
	var cs = _get_character_system()
	if cs and cs.has_method("load_save_data"):
		cs.load_save_data(migrated_data.get("player", player_data))
	
	# Sync GameManager player_data with CharacterSystem after load
	if cs and cs.has_method("get_character_sheet"):
		var sheet = cs.get_character_sheet()
		if sheet and sheet.has("level"):
			player_data.level = sheet.level
		if sheet and sheet.has("xp"):
			player_data.xp = sheet.xp
		if sheet and sheet.has("xp_to_next"):
			player_data.xp_to_next = sheet.xp_to_next
	
	# Do NOT recalculate derived stats on load - preserve exact saved HP/AP values.
	# Recalculation happens on level up or when SPECIAL attributes change.

func add_to_inventory(item_instance: Dictionary) -> bool:
	var inventory = get_node_or_null("/root/Inventory")
	if inventory:
		return inventory.add_item(item_instance)
	return false

func get_item_count(item_id: String) -> int:
	var inventory = get_node_or_null("/root/Inventory")
	if inventory and inventory.has_method("get_item_count"):
		return inventory.get_item_count(item_id)
	return 0

func _on_save_requested(slot: int) -> void:
	save_system.save_game(slot, get_save_data())

func _on_load_requested(slot: int) -> void:
	var data = save_system.load_game(slot)
	if data:
		load_save_data(data)
		# Resolve current_map to a scene path: full res:// paths and the campaign
		# root are used directly; bare identifiers keep the legacy world/ layout.
		var scene_path := ""
		if current_map.begins_with("res://") or current_map.begins_with("user://"):
			scene_path = current_map
		elif current_map == "campaign_root":
			scene_path = "res://scenes/campaign/campaign_root.tscn"
		else:
			scene_path = "res://scenes/world/" + current_map + ".tscn"
		_get_eventbus().emit("scene_change_requested", [scene_path])

func _on_scene_change_requested(scene_path: String) -> void:
	get_tree().change_scene_to_file(scene_path)
	# Opt-in scene tree dump for debugging (disabled in release builds).
	if OS.is_debug_build() and bool(ProjectSettings.get_setting("radzone/debug_scene_tree", false)):
		await get_tree().create_timer(0.2).timeout
		_debug_scene_tree()

## Applies damage to the player and resolves death. Returns damage actually dealt.
func apply_player_damage(amount: int) -> int:
	if amount <= 0 or _death_active:
		return 0
	var hp := int(player_data.get("hp", 0))
	var dealt := mini(amount, maxi(hp, 0))
	player_data["hp"] = maxi(hp - amount, 0)
	check_player_death()
	return dealt

## Vanilla death resolution: HP depleted, or a SPECIAL stat driven below 1 by
## radiation (critter.cc:598-612). Idempotent; returns true while dead.
func check_player_death() -> bool:
	if _death_active:
		return true
	var fatal_radiation := false
	var cs = _get_character_system()
	if cs and cs.has_method("is_radiation_fatal"):
		fatal_radiation = cs.is_radiation_fatal()
	if int(player_data.get("hp", 1)) > 0 and not fatal_radiation:
		return false
	_death_active = true
	player_data["hp"] = 0
	player_died.emit()
	_show_death_screen()
	return true

func is_player_dead() -> bool:
	return _death_active

func _on_radiation_changed(_rads: int) -> void:
	check_player_death()

func _show_death_screen() -> void:
	if _death_overlay:
		return
	var screen := CanvasLayer.new()
	screen.name = "DeathScreen"
	screen.set_script(load("res://scripts/ui/death_screen.gd"))
	# The buttons only emit signals: connect them here or they do nothing.
	if screen.has_signal("load_requested"):
		screen.connect("load_requested", _on_death_load_requested)
	if screen.has_signal("autosave_requested"):
		screen.connect("autosave_requested", _on_death_autosave_requested)
	if screen.has_signal("menu_requested"):
		screen.connect("menu_requested", _on_death_menu_requested)
	get_tree().get_root().add_child(screen)
	_death_overlay = screen
	get_tree().paused = true

func _on_death_load_requested() -> void:
	load_last_save()

## Prefers the autosave written on travel; falls back to the newest manual save.
func _on_death_autosave_requested() -> void:
	var ss = get_node_or_null("/root/SaveSystem")
	if ss != null and ss.has_method("has_autosave") and bool(ss.call("has_autosave")):
		var data = ss.call("load_autosave")
		if data is Dictionary and not data.is_empty():
			_clear_death_state()
			load_save_data(data)
			return
	load_last_save()

func _on_death_menu_requested() -> void:
	_clear_death_state()
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")

## Loads the most recent save slot (list_saves is sorted newest first).
func load_last_save() -> bool:
	if not save_system:
		return false
	var saves: Array = save_system.list_saves()
	if saves.is_empty():
		return false
	var slot := int(saves[0].get("slot", 0))
	_clear_death_state()
	_on_load_requested(slot)
	return true

func _clear_death_state() -> void:
	_death_active = false
	if is_instance_valid(_death_overlay):
		_death_overlay.queue_free()
	_death_overlay = null
	get_tree().paused = false

func _debug_scene_tree() -> void:
	var root = get_tree().get_root()
	print("GameManager: Scene tree root children:")
	for i in range(root.get_child_count()):
		var child = root.get_child(i)
		print("  Child ", i, ": ", child.name, " (", child.get_class(), ") path=", child.get_path())
		# Print ALL descendants recursively
		_debug_print_tree(child, "    ")

func _debug_print_tree(node: Node, indent: String) -> void:
	for j in range(node.get_child_count()):
		var child = node.get_child(j)
		print(indent, "Child ", j, ": ", child.name, " (", child.get_class(), ") path=", child.get_path())
		if child.name == "TestNPC" or child.name.contains("NPC"):
			print(indent, "  ^^^ FOUND NPC! ^^^")
			print(indent, "  NPC script = ", child.get_script())
			if child.has_method("_ready"):
				print(indent, "  NPC HAS _ready method")
			else:
				print(indent, "  NPC MISSING _ready method!")
			# Check Interactable child
			for k in range(child.get_child_count()):
				var greatgrand = child.get_child(k)
				print(indent, "  NPC child ", k, ": ", greatgrand.name, " (", greatgrand.get_class(), ")")
				if greatgrand.name == "Interactable":
					print(indent, "    ^^^ FOUND INTERACTABLE! ^^^")
					print(indent, "    Interactable script = ", greatgrand.get_script())
					if greatgrand.has_method("_ready"):
						print(indent, "    Interactable HAS _ready method")
					else:
						print(indent, "    Interactable MISSING _ready method!")
		if child.name == "Player":
			print(indent, "  ^^^ FOUND PLAYER! ^^^")
			print(indent, "  Player script = ", child.get_script())
		# Recurse
		_debug_print_tree(child, indent + "  ")

func _on_combat_started(combat_data: Dictionary) -> void:
	change_state(4)  # COMBAT state
	print("Combat started via GameManager")

func _on_combat_ended(victor: String, rewards: Dictionary) -> void:
	change_state(1)  # Return to PLAYING
	
	if rewards.has("xp") and rewards.xp > 0:
		var cs = _get_character_system()
		if cs:
			cs.add_xp(rewards.xp)
	
	# Give loot
	if rewards.has("loot"):
		for item in rewards.loot:
			add_to_inventory(item)
	
	var combat_ui = get_tree().root.get_node_or_null("CombatUI")
	if combat_ui and combat_ui.has_method("hide_combat"):
		combat_ui.call("hide_combat")

func _on_level_up(new_level: int, skill_points: int, perk_available: bool) -> void:
	# Sync with local player_data
	player_data.level = new_level
	var cs = _get_character_system()
	if cs:
		player_data.xp_to_next = cs.xp_for_level(new_level + 1) - player_data.xp
	_get_eventbus().emit("level_up", [new_level, skill_points, perk_available])
	if skill_points > 0 or perk_available:
		_show_level_up_ui()
	print("Level up synced to GameManager: level ", new_level)

var _level_up_ui = null

## Opens the level-up screen (skill points + perk picks). The screen reads and
## spends through CharacterSystem, so nothing is duplicated here.
func _show_level_up_ui() -> void:
	if _level_up_ui == null:
		var ui_script = load("res://scripts/ui/level_up_ui.gd")
		if ui_script == null:
			return
		_level_up_ui = ui_script.new()
		add_child(_level_up_ui)
	_level_up_ui.show_level_up()

var _character_sheet_ui = null

## Opens the read-only character sheet. It only reads CharacterSystem state.
func _show_character_sheet_ui() -> void:
	if _character_sheet_ui == null:
		var ui_script = load("res://scripts/ui/character_sheet_ui.gd")
		if ui_script == null:
			return
		_character_sheet_ui = ui_script.new()
		add_child(_character_sheet_ui)
	_character_sheet_ui.show_sheet()

func _on_xp_gained(amount: int, total_xp: int) -> void:
	player_data.xp = total_xp
	var cs = _get_character_system()
	if cs:
		player_data.level = cs.character_data.level
		player_data.xp_to_next = cs.character_data.xp_to_next
	_get_eventbus().emit("xp_gained", [amount, total_xp])

func start_combat(participants: Array) -> Dictionary:
	var cs = _get_combat_system()
	if cs:
		var roster: Array = participants.duplicate(true)
		var has_player := false
		for p in roster:
			if typeof(p) == TYPE_DICTIONARY and str(p.get("team", "")) == "player":
				has_player = true
				break
		if not has_player:
			roster.push_front(build_player_combatant())
		return cs.start_combat(roster)
	return {}

## Combatant entry for the player, backed by the live player_data. Combat keeps
## copies, so damage dealt to this entry is written back by CombatSystem.
func build_player_combatant() -> Dictionary:
	var stats: Dictionary = player_data.get("effective_special", player_data.get("special", {}))
	var combatant := {
		"id": "player",
		"name": str(player_data.get("name", "Player")),
		"team": "player",
		"hp": int(player_data.get("hp", 10)),
		"max_hp": int(player_data.get("max_hp", 10)),
		"ap": int(player_data.get("ap", 5)),
		"max_ap": int(player_data.get("max_ap", 5)),
		"stats": stats.duplicate(true),
		"skills": (player_data.get("skills", {}) as Dictionary).duplicate(true),
		"traits": (player_data.get("traits", []) as Array).duplicate(true)
	}
	var item_db = get_node_or_null("/root/ItemDatabase")
	var inventory = get_node_or_null("/root/Inventory")
	if inventory and item_db:
		# Equipment lives in the Inventory's canonical slots (weapon_primary,
		# body, ...) as instances; resolve them to definitions for combat data.
		var weapon_instance: Dictionary = inventory.get_equipped_weapon()
		var weapon_def = item_db.get_item(str(weapon_instance.get("item_id", ""))) if not weapon_instance.is_empty() else null
		if weapon_def:
			combatant["weapon"] = build_combat_weapon(weapon_def)
		var armor_instance: Dictionary = inventory.get_equipped_armor()
		var armor_def = item_db.get_item(str(armor_instance.get("item_id", ""))) if not armor_instance.is_empty() else null
		if armor_def:
			combatant["armor"] = {
				"damage_resistance": armor_def.damage_resistance,
				"damage_threshold": armor_def.damage_threshold
			}
	return combatant

# DamageType enum values of CombatSystem (combat_system.gd:17-25), keyed by
# the string used in data/weapons.json.
const COMBAT_DAMAGE_TYPES := {
	"NORMAL": 0, "LASER": 1, "FIRE": 2, "PLASMA": 3,
	"ELECTRICAL": 4, "EXPLOSIVE": 5, "MELEE": 6
}

## Maps item-database weapon data onto the fields CombatSystem reads from a
## participant's weapon dictionary (skill_required -> skill, etc.).
## Accepts an ItemDefinition or a plain Dictionary with the same keys.
func build_combat_weapon(item) -> Dictionary:
	var data: Dictionary = {}
	if item is Dictionary:
		data = item
	elif item is Object:
		for prop in (item as Object).get_property_list():
			if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				data[prop.name] = (item as Object).get(prop.name)
	if data.is_empty():
		return {}
	var skill := str(data.get("skill_required", "small_guns"))
	var magazine := int(data.get("magazine_capacity", 0))
	return {
		"item_id": str(data.get("item_id", "")),
		"damage_min": int(data.get("damage_min", 0)),
		"damage_max": int(data.get("damage_max", 0)),
		"damage_type": COMBAT_DAMAGE_TYPES.get(str(data.get("damage_type", "NORMAL")).to_upper(), 0),
		"ap_cost": int(data.get("ap_cost", 1)),
		"range": float(data.get("range", 1.0)),
		"skill": skill,
		"skill_required": skill,
		"crit_chance": int(data.get("crit_chance_bonus", 0)),
		"crit_multiplier": float(data.get("crit_multiplier", 1.0)),
		"ammo_type": str(data.get("default_ammo", "")),
		"caliber": "",
		"ammo_count": magazine,
		"current_ammo": magazine,
		"magazine_capacity": magazine,
		"reload_ap_cost": int(data.get("reload_ap_cost", 0)),
		"burst_shots": int(data.get("burst_shots", 1)),
		"burst_accuracy_penalty": int(data.get("burst_accuracy_penalty", 0)),
		"weapon_class": str(data.get("weapon_class", "")),
		"equipment_slot": ItemDefinition.equipment_slot_name(int(data.get("equipment_slot", 0))),
		"special_effects": data.get("special_effects", [])
	}

func get_character_sheet() -> Dictionary:
	var cs = _get_character_system()
	if cs:
		return cs.get_character_sheet()
	return {}

func get_equipped_items() -> Dictionary:
	"""Get currently equipped items for paperdoll visualization"""
	var inventory = get_node_or_null("/root/Inventory")
	if inventory and inventory.has_method("get_all_equipped"):
		return inventory.get_all_equipped()
	return {}