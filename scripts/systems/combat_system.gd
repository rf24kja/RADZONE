class_name CombatSystem
extends Node

const CharacterCreationRules = preload("res://scripts/systems/character_creation.gd")

## Turn-based combat system (Fallout 1/2 style).
## Action Points, hit chance, damage types, critical hits, DT/DR, ammo, called shots.

signal combat_started(combat_data: Dictionary)
signal turn_changed(actor_id: String, ap: int)
signal action_performed(actor_id: String, action: String, target_id: String, result: Dictionary)
signal combat_ended(victor: String, rewards: Dictionary)

# Reference to cover system for line-of-fire checks
@onready var _cover_system = _autoload("CoverSystem")

enum DamageType {
	NORMAL = 0,
	LASER = 1,
	FIRE = 2,
	PLASMA = 3,
	ELECTRICAL = 4,
	EXPLOSIVE = 5,
	MELEE = 6
}

enum CombatResult {
	MISS = 0,
	HIT = 1,
	CRITICAL = 2,
	CRITICAL_FAILURE = 3
}

# Body parts for called shots
enum BodyPart {
	HEAD = 0,
	TORSO = 1,
	LEFT_ARM = 2,
	RIGHT_ARM = 3,
	LEFT_LEG = 4,
	RIGHT_LEG = 5,
	EYES = 6,
	GROIN = 7,
}

# Vanilla called-shot data. acc_mod = hit_location_penalty_default (combat.cc:172-182),
# mapped onto the PROJECT BodyPart enum order (project enum differs from HitLocation enum).
# Vanilla has no per-location damage multiplier and no AP multiplier:
#   - AP: aimed shot costs base AP + 1 (item.cc:1706-1708)
#   - damage: only the critical table multiplies damage (combat.cc:4089-4159)
# "effects" are LEGACY project behaviour for non-critical called shots (_apply_body_part_effect);
# they are NOT present in vanilla and are kept only for backwards compatibility.
const BODY_PART_DATA: Dictionary = {
	BodyPart.HEAD: {"acc_mod": -40, "dmg_mult": 1.0, "effects": ["stun", "concussion"]},
	BodyPart.TORSO: {"acc_mod": 0, "dmg_mult": 1.0, "effects": []},
	BodyPart.LEFT_ARM: {"acc_mod": -30, "dmg_mult": 1.0, "effects": ["disarm", "cripple_arm"]},
	BodyPart.RIGHT_ARM: {"acc_mod": -30, "dmg_mult": 1.0, "effects": ["disarm", "cripple_arm"]},
	BodyPart.LEFT_LEG: {"acc_mod": -20, "dmg_mult": 1.0, "effects": ["knockdown", "cripple_leg"]},
	BodyPart.RIGHT_LEG: {"acc_mod": -20, "dmg_mult": 1.0, "effects": ["knockdown", "cripple_leg"]},
	BodyPart.EYES: {"acc_mod": -60, "dmg_mult": 1.0, "effects": ["blind", "cripple_eyes"]},
	BodyPart.GROIN: {"acc_mod": -30, "dmg_mult": 1.0, "effects": ["stun", "cripple_groin"]},
}

# Critical hit effect flags (vanilla obj_types.h:126-154 values, informational only)
const CRIT_EFFECT_FLAGS: Dictionary = {
	"DAM_KNOCKED_OUT": 0x01,
	"DAM_KNOCKED_DOWN": 0x02,
	"DAM_CRIP_LEG_LEFT": 0x04,
	"DAM_CRIP_LEG_RIGHT": 0x08,
	"DAM_CRIP_ARM_LEFT": 0x10,
	"DAM_CRIP_ARM_RIGHT": 0x20,
	"DAM_BLIND": 0x40,
	"DAM_DEAD": 0x80,
	"DAM_HIT": 0x100,
	"DAM_CRITICAL": 0x200,
	"DAM_ON_FIRE": 0x400,
	"DAM_BYPASS": 0x800,
	"DAM_EXPLODE": 0x1000,
	"DAM_DESTROY": 0x2000,
	"DAM_DROP": 0x4000,
	"DAM_LOSE_TURN": 0x8000,
	"DAM_HIT_SELF": 0x10000,
	"DAM_LOSE_AMMO": 0x20000,
	"DAM_DUD": 0x40000,
	"DAM_HURT_SELF": 0x80000,
	"DAM_RANDOM_HIT": 0x100000,
	"DAM_CRIP_RANDOM": 0x200000,
}

# Critical hit table data loaded from JSON
var _crit_tables: Dictionary = {}
var _player_crit_table: Dictionary = {}
var _critical_failure_table: Array = []
var _kill_type_mapping: Dictionary = {}
## True when the last combatant death was rendered as a gory (Bloody Mess) kill.
var last_death_gory: bool = false

@export var base_ap: int = 5

@export var ap_per_agility: float = 0.5

var _participants: Array[Dictionary] = []
var _turn_order: Array[String] = []
var _current_turn_index: int = 0
var _combat_id: int = 0
var _is_active: bool = false
var _item_database

func _ready() -> void:
	set_process(false)
	_item_database = _autoload("ItemDatabase")
	_load_critical_tables()

func _load_critical_tables() -> void:
	"""Load critical hit tables from JSON data file."""
	var file = FileAccess.open("res://data/critical_hits.json", FileAccess.READ)
	if not file:
		push_error("Failed to load critical_hits.json")
		return
	
	var json_text = file.get_as_text()
	file.close()
	
	var data = JSON.parse_string(json_text)
	
	if data.has("critical_hit_tables") and data.critical_hit_tables.has("tables"):
		_crit_tables = data.critical_hit_tables.tables
	
	if data.has("player_critical_table"):
		_player_crit_table = data.player_critical_table
	
	if data.has("critical_failure_table"):
		_critical_failure_table = data.critical_failure_table
	
	if data.has("kill_type_mapping"):
		_kill_type_mapping = data.kill_type_mapping
	
	print("CombatSystem: Loaded critical hit tables for kill types: " + str(_crit_tables.keys()))

func start_combat(participants: Array) -> Dictionary:
	"""Start a new combat encounter.
	
	participants: Array of dicts with keys:
	- id: unique identifier
	- name: display name
	- team: "player" or "enemy"
	- hp, max_hp
	- ap, max_ap (optional, calculated from dexterity if not provided)
	- stats: {might, awareness, vigor, presence, intellect, dexterity, fortune}
	- skills: {small_guns, big_guns, energy_weapons, melee, unarmed, ...}
	- armor: {damage_resistance: {}, damage_threshold: {}}
	- weapon: {damage_min, damage_max, damage_type, ap_cost, range, skill, crit_chance, crit_multiplier, ammo_type, caliber, magazine_capacity, current_ammo}
	- position: Vector2 (for range calculations)
	"""
	_combat_id += 1
	_participants = []
	_turn_order = []
	
	for p in participants:
		var participant = p.duplicate(true)
		# Calculate derived stats if not provided
		if not participant.has("max_ap") or participant.max_ap <= 0:
			var agi = participant.stats.get("dexterity", 5)
			participant.max_ap = base_ap + int(agi * ap_per_agility)
		if not participant.has("ap"):
			participant.ap = participant.max_ap
		
		# Ensure required fields
		participant.id = participant.get("id", "combatant_" + str(_participants.size()))
		participant.team = participant.get("team", "enemy")
		participant.position = participant.get("position", Vector2.ZERO)
		participant.is_alive = true
		participant.status_effects = []
		participant.crippled_parts = []
		# Carried items: reloads draw from this, and it is looted on death.
		participant.inventory = participant.get("inventory", {}).duplicate(true)
		
		_participants.append(participant)
		_turn_order.append(participant.id)
	
	# Sort turn order by sequence (agility + perception for initiative)
	_turn_order.sort_custom(Callable(self, "_compare_initiative"))
	
	_current_turn_index = 0
	_is_active = true
	set_process(true)
	
	var combat_data = {
		"combat_id": _combat_id,
		"participants": _participants,
		"turn_order": _turn_order,
		"current_turn": _turn_order[_current_turn_index] if _turn_order.size() > 0 else ""
	}
	
	combat_started.emit(combat_data)
	_start_turn(_turn_order[_current_turn_index])
	
	return combat_data

func _compare_initiative(a: String, b: String) -> bool:
	var pa = _get_participant(a)
	var pb = _get_participant(b)
	if not pa or not pb:
		return false
	var init_a = pa.stats.get("dexterity", 5) + pa.stats.get("awareness", 5)
	var init_b = pb.stats.get("dexterity", 5) + pb.stats.get("awareness", 5)
	if init_a == init_b:
		return false
	# Higher initiative acts first
	return init_a > init_b

func _get_participant(id: String) -> Variant:
	for p in _participants:
		if p.id == id:
			return p
	return null

func _start_turn(actor_id: String) -> void:
	var actor = _get_participant(actor_id)
	if not actor or not actor.is_alive:
		_end_turn()
		return
	
	# Reset AP for new turn
	actor.ap = actor.max_ap
	
	turn_changed.emit(actor_id, actor.ap)
	
	# If AI-controlled, take action after a brief delay
	if actor.team == "enemy":
		call_deferred("_ai_take_turn", actor_id)

func _ai_take_turn(actor_id: String) -> void:
	if is_inside_tree():
		await get_tree().process_frame
		await get_tree().process_frame
	
	var actor = _get_participant(actor_id)
	if not actor or not actor.is_alive:
		_end_turn()
		return
	
	# Simple AI: find nearest enemy and attack
	var target_id = _find_nearest_enemy(actor_id)
	var acted := false
	if target_id:
		# AI occasionally uses called shots
		if randi() % 4 == 0:
			var body_parts = [BodyPart.HEAD, BodyPart.TORSO, BodyPart.LEFT_LEG, BodyPart.RIGHT_LEG]
			var part = body_parts[randi() % body_parts.size()]
			acted = _perform_called_shot(actor_id, target_id, part)
		else:
			acted = _perform_attack(actor_id, target_id, "aimed")
	# The turn must always advance: a failed/blocked attack would otherwise
	# stall combat forever, and _perform_attack only schedules _end_turn when
	# the actor has less than 5 AP left.
	if not acted:
		_end_turn()
		return
	var actor_after = _get_participant(actor_id)
	if _is_active and actor_after and int(actor_after.get("ap", 0)) >= 5:
		_end_turn()

func _find_nearest_enemy(actor_id: String) -> String:
	var actor = _get_participant(actor_id)
	if not actor:
		return ""
	
	var best_target = ""
	var best_dist = INF
	
	for p in _participants:
		if p.id == actor_id or not p.is_alive or p.team == actor.team:
			continue
		var dist = actor.position.distance_to(p.position)
		if dist < best_dist:
			best_dist = dist
			best_target = p.id
	
	return best_target

func perform_player_action(action: String, target_id: String = "", extra: Dictionary = {}) -> bool:
	"""Called by player UI to perform actions."""
	var actor_id = _turn_order[_current_turn_index] if _current_turn_index < _turn_order.size() else ""
	var actor = _get_participant(actor_id)
	
	if not actor or actor.team != "player" or not actor.is_alive:
		return false
	
	return _perform_player_action_internal(actor_id, action, target_id, extra)

func is_in_combat() -> bool:
	return _is_active

func current_actor_id() -> String:
	return _turn_order[_current_turn_index] if _current_turn_index < _turn_order.size() else ""

func perform_attack_direct(attacker_id: String, target_id: String, aim_mode: String = "normal") -> bool:
	"""Direct attack for testing - bypasses turn system."""
	return _perform_attack(attacker_id, target_id, aim_mode)

func perform_called_shot_direct(attacker_id: String, target_id: String, body_part: int) -> bool:
	"""Direct called shot for testing."""
	return _perform_called_shot(attacker_id, target_id, body_part)

func _perform_player_action_internal(actor_id: String, action: String, target_id: String, extra: Dictionary) -> bool:
	match action:
		"attack":
			# The mobile Attack button sends no target: default to the nearest enemy.
			var attack_target := target_id if target_id else _find_nearest_enemy(actor_id)
			if attack_target:
				return _perform_attack(actor_id, attack_target, extra.get("aim_mode", "normal"))
		"called_shot":
			var called_target := target_id if target_id else _find_nearest_enemy(actor_id)
			if called_target and extra.has("body_part"):
				return _perform_called_shot(actor_id, called_target, extra.body_part)
		"reload":
			return _perform_reload(actor_id)
		"use_item":
			return _perform_use_item(actor_id, extra.get("item_id", ""))
		"move":
			return _perform_move(actor_id, extra.get("position", Vector2.ZERO))
		"end_turn":
			_end_turn()
			return true
	
	return false


func _apply_body_part_effect(target: Dictionary, effect: String, body_part: int) -> void:
	"""Apply status effect from called shot."""
	var status_effects = target.get("status_effects", [])
	
	match effect:
		"stun":
			status_effects.append({"type": "stun", "duration": 1, "source_part": body_part})
		"concussion":
			status_effects.append({"type": "concussion", "duration": 3, "accuracy_penalty": -20})
		"disarm":
			# Drop weapon - would need inventory integration
			status_effects.append({"type": "disarmed", "duration": 1})
		"cripple_arm":
			if body_part not in target.crippled_parts:
				target.crippled_parts.append(body_part)
			status_effects.append({"type": "crippled_arm", "duration": -1, "part": body_part})
		"knockdown":
			status_effects.append({"type": "knockdown", "duration": 1})
		"cripple_leg":
			if body_part not in target.crippled_parts:
				target.crippled_parts.append(body_part)
			status_effects.append({"type": "crippled_leg", "duration": -1, "part": body_part})
		"blind":
			status_effects.append({"type": "blind", "duration": 3, "accuracy_penalty": -40})
		"cripple_eyes":
			if body_part not in target.crippled_parts:
				target.crippled_parts.append(body_part)
			status_effects.append({"type": "crippled_eyes", "duration": -1, "part": body_part})
		"cripple_groin":
			if body_part not in target.crippled_parts:
				target.crippled_parts.append(body_part)
			status_effects.append({"type": "crippled_groin", "duration": -1, "part": body_part})
	
	target.status_effects = status_effects

## Derived stats supplied by CharacterSystem/GameManager are authoritative;
## for legacy combatants we derive them from traits/SPECIAL with the shared
## vanilla rules engine (stat.cc:554-578, trait.cc:180-279).
func _combat_derived(participant: Dictionary) -> Dictionary:
	var derived: Dictionary = participant.get("derived", {})
	if not derived.is_empty():
		return derived
	var traits: Array = participant.get("traits", [])
	if traits.is_empty():
		return {}
	var stats: Dictionary = participant.get("stats", {})
	return CharacterCreationRules.derive_stats(stats, traits, int(participant.get("level", 1)), stats)

## Fists fallback for a weaponless actor. Vanilla unarmed damage is the fist
## weapon (1-2) plus the melee damage bonus (max(ST-5,1) + modifiers); the
## player's derived stat already carries the full bonus.
func _unarmed_weapon(attacker: Dictionary) -> Dictionary:
	var bonus := int(_combat_derived(attacker).get("melee_damage", 0))
	if bonus <= 0:
		var stats: Dictionary = attacker.get("stats", {})
		bonus = max(1, int(stats.get("might", 5)) - 5)
	return {
		"damage_min": 1 + bonus,
		"damage_max": 2 + bonus,
		"damage_type": 6,  # DamageType.MELEE
		"ap_cost": 3,
		"range": 1.5,
		"skill": "unarmed",
		"crit_chance": 0,
		"crit_multiplier": 1.0,
		"ammo_type": "",
		"caliber": "",
		"magazine_capacity": 0,
		"current_ammo": 0,
		"weapon_class": "unarmed",
	}

func _calculate_hit_chance(attacker: Dictionary, target: Dictionary, weapon: Dictionary, aim_mode: String) -> int:
	var base_chance = 50
	var skill_name = weapon.get("skill", "small_guns")
	var skill = attacker.skills.get(skill_name, 0)
	
	# Base from skill
	base_chance += skill
	
	# One Hander: -40 with two-handed weapons, +20 with one-handed (combat.cc:4404-4410).
	var derived := _combat_derived(attacker)
	var is_two_handed := str(weapon.get("equipment_slot", "")) == "WEAPON_TWO_HANDED" or bool(weapon.get("two_handed", false))
	if is_two_handed:
		base_chance += int(derived.get("two_handed_tohit_modifier", 0))
	else:
		base_chance += int(derived.get("one_handed_tohit_modifier", 0))
	
	# Distance penalty
	var dist = attacker.position.distance_to(target.position)
	var range = weapon.get("range", 200)
	if dist > range:
		base_chance -= int((dist - range) * 2)
	
	# Cover / Line of Fire check
	if _cover_system:
		var cover_level = _cover_system.check_combat_cover(attacker, target)
		base_chance += _cover_system.get_accuracy_penalty(cover_level)
		
		# Pierce cover weapon effect
		var special_effects = weapon.get("special_effects", [])
		for effect in special_effects:
			if effect == "pierce_cover":
				# Reduce cover penalty by half
				base_chance -= _cover_system.get_accuracy_penalty(cover_level) / 2
	
	# Aim mode bonus
	match aim_mode:
		"aimed": base_chance += 20
		"burst": base_chance -= 15
	
	# Target size/evasion (simplified)
	var target_agi = target.stats.get("dexterity", 5)
	base_chance -= target_agi * 2
	
	# Awareness bonus
	base_chance += attacker.stats.get("awareness", 5) * 2
	
	# Blind attacker: -25 (combat.cc:4470-4472). The old target-crippled-arm -20 was
	# invented and applied to the defender, which is inverted; vanilla has no
	# crippled-arm to-hit penalty at all.
	for effect in attacker.get("status_effects", []):
		if str(effect.get("type", "")) == "blind":
			base_chance -= 25
	# A knocked out / knocked down defender is easier to hit: +40 (combat.cc:4474-4476).
	for effect in target.get("status_effects", []):
		var effect_type := str(effect.get("type", ""))
		if effect_type == "knocked_out" or effect_type == "knockdown":
			base_chance += 40
			break
	
	# Clamp
	return clamp(base_chance, 5, 95)

func _calculate_damage(attacker: Dictionary, target: Dictionary, weapon: Dictionary, aim_mode: String) -> int:
	var dmg_min = weapon.get("damage_min", 10)
	var dmg_max = weapon.get("damage_max", 20)
	var base_damage = randi() % (dmg_max - dmg_min + 1) + dmg_min
	
	# Strength bonus for melee
	if weapon.get("damage_type") == DamageType.MELEE:
		base_damage += attacker.stats.get("might", 5) * 2
	
	# Burst fire: multiple shots, each with reduced accuracy
	if aim_mode == "burst":
		var burst_shots = weapon.get("burst_shots", 3)
		var burst_penalty = weapon.get("burst_accuracy_penalty", 0.15)
		# For simplicity, return single shot damage; actual burst handled in attack
	
	return base_damage

## Resolves the PLAYER's selected traits.
## Vanilla traitIsSelected() without a critter argument always answers for the player (gDude),
## see combat.cc:4541 and combat.cc:3857.
func _player_traits() -> Array:
	for p in _participants:
		if str(p.get("team", "")) == "player":
			var t = p.get("traits", [])
			if typeof(t) == TYPE_ARRAY:
				return t
			if typeof(t) == TYPE_DICTIONARY:
				var list: Array = []
				for k in t.keys():
					if bool(t[k]):
						list.append(str(k))
				return list
	var gm = null
	if is_inside_tree():
		gm = _autoload("GameManager")
	if gm != null and gm.get("player_data") != null:
		var t2 = gm.player_data.get("traits", [])
		if typeof(t2) == TYPE_ARRAY:
			return t2
		if typeof(t2) == TYPE_DICTIONARY:
			var list2: Array = []
			for k in t2.keys():
				if bool(t2[k]):
					list2.append(str(k))
			return list2
	return []

func _player_has_trait(trait_name: String) -> bool:
	var key = trait_name.to_lower()
	for t in _player_traits():
		if str(t).to_lower() == key:
			return true
	return false

## Vanilla jinxed is a PLAYER trait/perk and can upgrade ANY missing attacker's roll
## (combat.cc:3856-3862: traitIsSelected(TRAIT_JINXED) || perkHasRank(gDude, PERK_JINXED)).
## A non-player participant carrying "jinxed" in its own traits must NOT trigger it.
func _player_has_jinxed() -> bool:
	if _player_has_trait("jinxed"):
		return true
	for p in _participants:
		if str(p.get("team", "")) == "player":
			if bool(_combat_derived(p).get("jinxed", false)):
				return true
	var gm = null
	if is_inside_tree():
		gm = _autoload("GameManager")
	if gm != null and gm.get("player_data") != null:
		var derived = gm.player_data.get("derived", {})
		if typeof(derived) == TYPE_DICTIONARY and bool(derived.get("jinxed", false)):
			return true
	return false

func _is_player_attacker(attacker: Dictionary) -> bool:
	if attacker == null or attacker.is_empty():
		return false
	return str(attacker.get("team", "")) == "player"

## Vanilla combat.cc:4541: (attack->attacker == gDude && traitIsSelected(TRAIT_FINESSE)).
## The attacker must be the player AND the player must have selected Finesse; a NPC that
## carries the flag in its own trait dict never qualifies.
func _attacker_has_finesse(attacker: Dictionary) -> bool:
	if not _is_player_attacker(attacker):
		return false
	var t = attacker.get("traits", [])
	if typeof(t) == TYPE_ARRAY:
		for x in t:
			if str(x).to_lower() == "finesse":
				return true
	elif typeof(t) == TYPE_DICTIONARY and bool(t.get("finesse", false)):
		return true
	var derived = attacker.get("derived", {})
	if typeof(derived) == TYPE_DICTIONARY and bool(derived.get("finesse", false)):
		return true
	return _player_has_trait("finesse")

func _is_ranged_weapon(weapon: Dictionary) -> bool:
	## Vanilla: ATTACK_TYPE_RANGED / ATTACK_TYPE_THROWING count as ranged.
	var skill = str(weapon.get("skill_required", weapon.get("skill", ""))).to_lower()
	if skill == "melee" or skill == "unarmed" or skill == "throwing_melee":
		return false
	var wclass = str(weapon.get("weapon_class", "")).to_lower()
	if wclass == "melee" or wclass == "unarmed":
		return false
	return true

func _apply_damage(target: Dictionary, damage: int, damage_type: int, ammo_type: String, weapon: Dictionary = {}, attacker: Dictionary = {}, bypass_armor: bool = false) -> int:
	var armor = target.get("armor", {})
	
	# First, apply damage type override if ammo specifies it
	var final_damage_type = damage_type
	if ammo_type != "" and _item_database:
		var ammo_def = _item_database.get_item(ammo_type)
		if ammo_def and ammo_def.damage_type_override >= 0:
			final_damage_type = ammo_def.damage_type_override
	
	# Get base DT/DR for the final damage type
	var dr: int = armor.get("damage_resistance", {}).get(str(final_damage_type), 0)
	var dt: int = armor.get("damage_threshold", {}).get(str(final_damage_type), 0)
	
	# --- Vanilla attackComputeDamage() branch selection (combat.cc:4530-4543) ---
	if bypass_armor:
		# DAM_BYPASS: DT and DR are both scaled to 20%; finesse is NOT applied.
		# Vanilla excludes DAMAGE_TYPE_EMP from the bypass (the project has no EMP type).
		dt = int(dt * 20 / 100)
		dr = int(dr * 20 / 100)
	else:
		# Weapon "ignore_N" effect is the project's mapping of PERK_WEAPON_PENETRATE
		# (combat.cc:4535-4538): scales DT only, never DR.
		var special_effects = weapon.get("special_effects", [])
		for effect in special_effects:
			if effect.begins_with("ignore_"):
				var percent_str = effect.get_slice("_", 1)
				if percent_str.is_valid_int():
					var ignore_percent = percent_str.to_int()
					dt = int(dt * (100 - ignore_percent) / 100)
		# Finesse: PLAYER only, +30 DR (combat.cc:4540-4542)
		if _attacker_has_finesse(attacker):
			dr += 30
	
	# Ammo DR modifier is added AFTER the finesse bonus (combat.cc:4579), then clamped.
	if ammo_type != "" and _item_database:
		var ammo_def2 = _item_database.get_item(ammo_type)
		if ammo_def2:
			dr += ammo_def2.damage_resistance_modifier
	dr = clamp(dr, 0, 100)
	
	# Ammo damage multiplier / divisor and the vanilla "mystery halving".
	if ammo_type != "" and _item_database:
		var ammo_def3 = _item_database.get_item(ammo_type)
		if ammo_def3:
			damage = int(damage * ammo_def3.damage_multiplier)
			if ammo_def3.damage_divisor != 0:
				damage = int(damage / ammo_def3.damage_divisor)
			damage = int(damage / 2)
	
	# Fallout 2 vanilla order: DT first, then DR, never negative (combat.cc:4560-4590)
	var after_dt = damage - dt
	if after_dt > 0:
		return int(after_dt * (100 - dr) / 100)
	return 0

func _perform_reload(actor_id: String) -> bool:
	var actor = _get_participant(actor_id)
	if not actor or not actor.is_alive:
		return false
	
	var weapon = actor.weapon
	if not weapon:
		return false
	
	var ap_cost = weapon.get("reload_ap_cost", 3)
	if actor.ap < ap_cost:
		return false
	
	var magazine := int(weapon.get("magazine_capacity", 0))
	var current := int(weapon.get("current_ammo", 0))
	if magazine <= 0:
		print("Reload: weapon has no magazine")
		return false
	var needed := magazine - current
	if needed <= 0:
		print("Reload: magazine already full")
		return false
	
	var ammo_id := str(weapon.get("ammo_type", ""))
	# The player reloads from the real inventory (rounds are consumed).
	if actor_id == "player":
		var inventory = _autoload("Inventory")
		if ammo_id == "" or not inventory or not inventory.has_method("get_item_count"):
			print("Reload: no ammo in inventory")
			return false
		var available := int(inventory.get_item_count(ammo_id))
		if available <= 0:
			print("Reload: no ammo in inventory")
			return false
		var removed := int(inventory.remove_item(ammo_id, min(needed, available)))
		weapon.current_ammo = current + removed
	else:
		# NPC combatants reload from what they carry (npc.gd combat_inventory).
		var carried: Dictionary = actor.get("inventory", {})
		var carried_rounds := int(carried.get(ammo_id, 0))
		if ammo_id == "" or carried_rounds <= 0:
			print("Reload: NPC has no ammo")
			return false
		var npc_rounds: int = min(needed, carried_rounds)
		carried[ammo_id] = carried_rounds - npc_rounds
		if int(carried[ammo_id]) <= 0:
			carried.erase(ammo_id)
		weapon.current_ammo = current + npc_rounds
	
	actor.ap -= ap_cost
	action_performed.emit(actor_id, "reload", "", {"ap_cost": ap_cost, "ammo_type": ammo_id})
	
	if actor.ap < 5:
		call_deferred("_end_turn")
	return true

func _perform_use_item(actor_id: String, item_id: String) -> bool:
	var actor = _get_participant(actor_id)
	if not actor or not actor.is_alive:
		return false
	
	var ap_cost = 4
	if actor.ap < ap_cost:
		return false
	
	# Only the player has a real item inventory to draw from.
	if actor_id != "player":
		return false
	var inventory = _autoload("Inventory")
	if not inventory or not inventory.has_method("get_item_count"):
		return false
	if item_id == "" or int(inventory.get_item_count(item_id)) <= 0:
		print("Use item: item not in inventory")
		return false
	
	# Chems go through the Inventory chem system: it consumes the item,
	# applies the spell/timer and rolls for addiction.
	if inventory.has_method("use_chem") and bool(inventory.call("is_chem", item_id)):
		inventory.call("use_chem", item_id)
	else:
		var item_db = _autoload("ItemDatabase")
		var def = item_db.get_item(item_id) if item_db and item_db.has_method("get_item") else null
		if not def or not def.is_usable:
			print("Use item: item is not usable")
			return false
		_apply_item_use_effect(str(def.use_effect), actor)
		inventory.remove_item(item_id, 1)
	
	actor.ap -= ap_cost
	action_performed.emit(actor_id, "use_item", "", {"item_id": item_id, "ap_cost": ap_cost})
	
	if actor.ap < 5:
		call_deferred("_end_turn")
	return true

## Same effect grammar as inventory_ui._apply_use_effect (heal_hp:N, reduce_rad:N),
## but applied to the combatant so the combat HP stays authoritative.
func _apply_item_use_effect(effect: String, actor: Dictionary) -> void:
	var parts = effect.split(":")
	if parts.size() < 2:
		return
	match parts[0]:
		"heal_hp":
			actor.hp = min(int(actor.hp) + parts[1].to_int(), int(actor.max_hp))
			_sync_player_target_hp(actor)
		"reduce_rad":
			var cs = _autoload("CharacterSystem")
			if cs and cs.has_method("heal_radiation"):
				cs.heal_radiation(parts[1].to_int())

func _perform_move(actor_id: String, position: Vector2) -> bool:
	var actor = _get_participant(actor_id)
	if not actor or not actor.is_alive:
		return false
	
	# Fallout 2: Move 1 hex = 1 AP, crippled leg = 2 AP
	var ap_cost = 1
	if BodyPart.LEFT_LEG in actor.crippled_parts or BodyPart.RIGHT_LEG in actor.crippled_parts:
		ap_cost = 2
	
	if actor.ap < ap_cost:
		return false
	
	actor.ap -= ap_cost
	actor.position = position
	action_performed.emit(actor_id, "move", "", {"position": position, "ap_cost": ap_cost})
	
	if actor.ap < 5:
		call_deferred("_end_turn")
	return true

func _end_turn() -> void:
	if not _is_active:
		return
	
	_current_turn_index += 1
	
	# Skip dead participants
	while _current_turn_index < _turn_order.size():
		var next_id = _turn_order[_current_turn_index]
		var next_actor = _get_participant(next_id)
		if next_actor and next_actor.is_alive:
			break
		_current_turn_index += 1
	
	if _current_turn_index >= _turn_order.size():
		_current_turn_index = 0
		# New round - could add round-based effects here
		# Decay status effects
		for p in _participants:
			if p.is_alive:
				var new_effects = []
				for effect in p.status_effects:
					if effect.duration > 0:
						effect.duration -= 1
						if effect.duration > 0:
							new_effects.append(effect)
					elif effect.duration == -1:
						# Permanent effect (crippled)
						new_effects.append(effect)
				p.status_effects = new_effects
	
	_check_combat_end()
	
	if _is_active and _current_turn_index < _turn_order.size():
		_start_turn(_turn_order[_current_turn_index])

## The player's live HP lives in GameManager.player_data; combat participants
## are copies, so damage dealt to the player team must be written back.
## Returns an autoload node, or null when this instance is not inside the tree
## (headless test harnesses instantiate CombatSystem without adding it).
func _autoload(autoload_name: String) -> Node:
	if not is_inside_tree():
		return null
	return get_node_or_null("/root/" + autoload_name)

func _sync_player_target_hp(target: Dictionary) -> void:
	if str(target.get("team", "")) != "player":
		return
	var gm = _autoload("GameManager")
	if gm == null or gm.get("player_data") == null:
		return
	gm.player_data["hp"] = maxi(int(target.get("hp", 0)), 0)
	if gm.has_method("check_player_death"):
		gm.check_player_death()

func _on_combatant_death(dead_id: String, killer_id: String) -> void:
	last_death_gory = _player_has_bloody_mess()
	if last_death_gory:
		print("Combatant died (GORY): ", dead_id, " killed by: ", killer_id)
	else:
		print("Combatant died: ", dead_id, " killed by: ", killer_id)
	_check_combat_end()

## Bloody Mess is visual only (actions.cc:208-235): deaths are gorier, no
## numeric bonus. The UI reads this flag to pick the gory death presentation.
func _player_has_bloody_mess() -> bool:
	var gm = _autoload("GameManager")
	if gm == null or gm.get("player_data") == null:
		return false
	for trait_id in (gm.player_data.get("traits", []) as Array):
		if str(trait_id).to_lower().replace(" ", "_") == "bloody_mess":
			return true
	return false

func _check_combat_end() -> void:
	# Guard: combat_ended fires once, so rewards (XP, loot) are never granted twice.
	if not _is_active:
		return
	var player_alive = false
	var enemy_alive = false
	
	for p in _participants:
		if p.is_alive:
			if p.team == "player":
				player_alive = true
			else:
				enemy_alive = true
	
	if not player_alive or not enemy_alive:
		_is_active = false
		set_process(false)
		
		var victor = "enemy" if not player_alive else "player"
		var rewards = _calculate_rewards(victor)
		combat_ended.emit(victor, rewards)

func _calculate_rewards(victor: String) -> Dictionary:
	var xp_total = 0
	var loot = []
	
	for p in _participants:
		if not p.is_alive and p.team != victor:
			xp_total += p.get("xp_value", 50)
			# Loot the body only on a player victory: carried items, the
			# remaining magazine rounds and the weapon itself.
			if victor == "player":
				var carried: Dictionary = p.get("inventory", {})
				for item_id in carried:
					if str(item_id) != "" and int(carried[item_id]) > 0:
						loot.append({"item_id": str(item_id), "amount": int(carried[item_id]), "instance_id": ""})
				var weapon: Dictionary = p.get("weapon") if p.get("weapon") else {}
				if not weapon.is_empty():
					var ammo_id := str(weapon.get("ammo_type", ""))
					if ammo_id != "" and int(weapon.get("current_ammo", 0)) > 0:
						loot.append({"item_id": ammo_id, "amount": int(weapon.get("current_ammo", 0)), "instance_id": ""})
					var weapon_item := str(weapon.get("item_id", ""))
					if weapon_item != "":
						loot.append({"item_id": weapon_item, "amount": 1, "instance_id": ""})
	
	return {"xp": xp_total, "loot": loot}

func get_current_actor() -> Variant:
	if _current_turn_index < _turn_order.size():
		return _get_participant(_turn_order[_current_turn_index])
	return null

func get_combat_state() -> Dictionary:
	return {
		"is_active": _is_active,
		"combat_id": _combat_id,
		"participants": _participants,
		"turn_order": _turn_order,
		"current_turn_index": _current_turn_index,
		"current_actor_id": _turn_order[_current_turn_index] if _current_turn_index < _turn_order.size() else ""
	}

func get_participant_data(actor_id: String) -> Dictionary:
	var participant = _get_participant(actor_id)
	if participant:
		return participant.duplicate(true)
	return {}

func get_current_ap() -> int:
	var current_actor = get_current_actor()
	if current_actor:
		return current_actor.get("ap", 0)
	return 0

func force_end_combat() -> void:
	_is_active = false
	set_process(false)

# Test helper: calculate_damage with all parameters for unit testing
func calculate_damage_test(raw_damage: int, ammo_type: String, target_armor: Dictionary, damage_type: int = DamageType.NORMAL, weapon: Dictionary = {}, attacker: Dictionary = {}, bypass_armor: bool = false) -> int:
	"""Test helper for DT/DR calculation with ammo modifiers - vanilla algorithm.

	Delegates to _apply_damage() so tests exercise the production code path.
	attacker: optional, used for the vanilla Finesse (+30 DR) rule.
	bypass_armor: optional DAM_BYPASS critical flag (DT/DR -> 20%, no finesse).
	"""
	return _apply_damage({"armor": target_armor}, raw_damage, damage_type, ammo_type, weapon, attacker, bypass_armor)

## Critical Hit System (vanilla Fallout 2)

func _get_kill_type(target: Dictionary) -> String:
	"""Determine kill type from target's race/type for critical table lookup.

	Mapping comes from data/critical_hits.json -> kill_type_mapping (regenerated from the
	vanilla KillType enum, proto_types.h:106-132). Vanilla has no BRAIN_BOT kill type,
	so brain_bot falls back to ROBOT here.
	"""
	var race = str(target.get("race", "human")).to_lower()
	var kill_type_mapping = _kill_type_mapping
	if kill_type_mapping.is_empty():
		kill_type_mapping = {
			"human": "MAN",
			"super_mutant": "SUPER_MUTANT",
			"ghoul": "GHOUL",
			"robot": "ROBOT",
			"brain_bot": "ROBOT",
			"dog": "DOG",
			"mantis": "MANTIS",
			"rat": "RAT",
			"radscorpion": "RADSCORPION",
			"plant": "PLANT",
			"deathclaw": "DEATH_CLAW",
			"wanamingo": "BIG_BAD_BOSS"
		}
	var kill_type = str(kill_type_mapping.get(race, "MAN"))
	# Only accept kill types actually present in the loaded table (else fall back to MAN).
	if not _crit_tables.is_empty() and not _crit_tables.has(kill_type):
		kill_type = "MAN"
	return kill_type

func _get_hit_location_name(body_part: int) -> String:
	"""Convert PROJECT BodyPart enum to the vanilla HitLocation table key.

	Project enum (lines 35-44) is: HEAD 0, TORSO 1, LEFT_ARM 2, RIGHT_ARM 3,
	LEFT_LEG 4, RIGHT_LEG 5, EYES 6, GROIN 7.
	Vanilla HitLocation order (combat_defs.h) is: HEAD 0, LEFT_ARM 1, RIGHT_ARM 2,
	TORSO 3, RIGHT_LEG 4, LEFT_LEG 5, EYES 6, GROIN 7, UNCALLED 8.
	"""
	match body_part:
		BodyPart.HEAD:
			return "HEAD"
		BodyPart.TORSO:
			return "TORSO"
		BodyPart.LEFT_ARM:
			return "LEFT_ARM"
		BodyPart.RIGHT_ARM:
			return "RIGHT_ARM"
		BodyPart.LEFT_LEG:
			return "LEFT_LEG"
		BodyPart.RIGHT_LEG:
			return "RIGHT_LEG"
		BodyPart.EYES:
			return "EYES"
		BodyPart.GROIN:
			return "GROIN"
	return "UNCALLED"

func _get_critical_table_entry(kill_type: String, hit_location: String, roll: int, is_player: bool) -> Dictionary:
	"""Get critical hit table entry based on roll (0-5 for 6 effects per location).

	Vanilla combat.cc:4121-4126: the player is resolved against
	gPlayerCriticalHitTable[hitLocation][effect] (a 9 x 6 table, NOT keyed by
	kill type), every other critter against
	gCriticalHitTables[killType][hitLocation][effect].
	"""
	if is_player and _player_crit_table.size() > 0:
		var player_entries: Array = _player_crit_table.get(hit_location, [])
		if player_entries.size() > 0:
			return player_entries[clamp(roll, 0, player_entries.size() - 1)]
	
	var table: Dictionary = _crit_tables
	if not table.has(kill_type):
		kill_type = "MAN"  # fallback
	
	var entries: Array = []
	if table.has(kill_type):
		entries = table[kill_type].get(hit_location, [])
	if entries.size() == 0 and table.has("MAN"):
		# Fallback to the uncalled torso row (vanilla has no such fallback but the
		# project may query a kill type that the data file does not carry).
		entries = table["MAN"].get("UNCALLED", [])
	if entries.size() == 0:
		return {}
	
	# Roll is 0-5 for 6 effects
	return entries[clamp(roll, 0, entries.size() - 1)]

func _check_stat(target: Dictionary, stat_name: Variant, stat_mod: int) -> bool:
	"""Check if target passes a stat check (vanilla: stat + mod >= roll)."""
	# Guard by type: comparing a String with an int using == raises
	# "Invalid operands 'String' and 'int' in operator '=='" in GDScript 4.7.
	if typeof(stat_name) == TYPE_STRING:
		if stat_name == "" or stat_name == "-1":
			return true  # No stat check = auto pass
	elif typeof(stat_name) == TYPE_INT and stat_name == -1:
		return true  # No stat check = auto pass
	
	var stat_map = {
		"STAT_STRENGTH": "might",
		"STAT_PERCEPTION": "awareness",
		"STAT_ENDURANCE": "vigor",
		"STAT_CHARISMA": "presence",
		"STAT_INTELLIGENCE": "intellect",
		"STAT_AGILITY": "dexterity",
		"STAT_LUCK": "fortune"
	}
	
	var stat_key = stat_map.get(stat_name)
	if not stat_key:
		return true
	
	var stat_value = target.stats.get(stat_key, 5) + stat_mod
	# Vanilla: roll 1-10 against stat (higher stat = better chance)
	# Actually in Fallout 2 it's more complex, but simplified here
	var roll = randi() % 10 + 1
	return roll <= stat_value

func _apply_critical_effect(target: Dictionary, attacker: Dictionary, entry: Dictionary, damage: int) -> Array:
	"""Apply critical hit effect from table entry. Returns array of applied effects."""
	var applied = []
	var effect_flags = entry.get("effect_flags", 0)
	var failure_effect = entry.get("failure_effect", 0)
	var stat_check = entry.get("stat_check", -1)
	var stat_mod = entry.get("stat_mod", 0)
	
	# Convert effect_flags string to flags if needed
	if effect_flags is String:
		var flags = effect_flags.split("|")
		for flag in flags:
			applied.append(_apply_single_effect(target, attacker, flag.strip_edges(), damage))
	else:
		# Single flag or integer
		applied.append(_apply_single_effect(target, attacker, str(effect_flags), damage))
	
	# Check for stat check failure (type-guarded: String!=int comparison is invalid in GDScript 4.7)
	var has_stat_check = true
	if typeof(stat_check) == TYPE_INT:
		has_stat_check = (stat_check != -1)
	elif typeof(stat_check) == TYPE_STRING:
		has_stat_check = (stat_check != "" and stat_check != "-1")
	if has_stat_check:
		var passed = _check_stat(target, stat_check, stat_mod)
		var has_failure = true
		if typeof(failure_effect) == TYPE_INT:
			has_failure = (failure_effect != 0)
		elif typeof(failure_effect) == TYPE_STRING:
			has_failure = (failure_effect != "" and failure_effect != "0")
		if not passed and has_failure:
			if failure_effect is String:
				var fail_flags = failure_effect.split("|")
				for flag in fail_flags:
					applied.append(_apply_single_effect(target, attacker, flag.strip_edges(), damage))
			else:
				applied.append(_apply_single_effect(target, attacker, str(failure_effect), damage))
	
	return applied

func _apply_single_effect(target: Dictionary, attacker: Dictionary, flag: String, damage: int) -> Dictionary:
	"""Apply a single critical effect flag."""
	var status_effects = target.get("status_effects", [])
	var applied_effect = {"flag": flag, "success": true}
	
	match flag:
		"DAM_BYPASS":
			# Armor bypass handled in damage calculation (ignore_80)
			applied_effect["description"] = "Armor bypass (20% DT/DR remains)"
		
		"DAM_KNOCKED_DOWN":
			var has_knockdown = false
			for e in status_effects:
				if e.type == "knockdown":
					has_knockdown = true
					break
			if not has_knockdown:
				status_effects.append({"type": "knockdown", "duration": 1})
				target.status_effects = status_effects
			applied_effect["description"] = "Knocked down"
		
		"DAM_KNOCKED_OUT":
			var has_ko = false
			for e in status_effects:
				if e.type == "knocked_out":
					has_ko = true
					break
			if not has_ko:
				status_effects.append({"type": "knocked_out", "duration": 2})
				target.status_effects = status_effects
			applied_effect["description"] = "Knocked unconscious"
		
		"DAM_CRIP_ARM_LEFT":
			if BodyPart.LEFT_ARM not in target.crippled_parts:
				target.crippled_parts.append(BodyPart.LEFT_ARM)
				status_effects.append({"type": "crippled_arm", "duration": -1, "part": BodyPart.LEFT_ARM})
				target.status_effects = status_effects
			applied_effect["description"] = "Left arm crippled"
		
		"DAM_CRIP_ARM_RIGHT":
			if BodyPart.RIGHT_ARM not in target.crippled_parts:
				target.crippled_parts.append(BodyPart.RIGHT_ARM)
				status_effects.append({"type": "crippled_arm", "duration": -1, "part": BodyPart.RIGHT_ARM})
				target.status_effects = status_effects
			applied_effect["description"] = "Right arm crippled"
		
		"DAM_CRIP_LEG_LEFT":
			if BodyPart.LEFT_LEG not in target.crippled_parts:
				target.crippled_parts.append(BodyPart.LEFT_LEG)
				status_effects.append({"type": "crippled_leg", "duration": -1, "part": BodyPart.LEFT_LEG})
				target.status_effects = status_effects
			applied_effect["description"] = "Left leg crippled"
		
		"DAM_CRIP_LEG_RIGHT":
			if BodyPart.RIGHT_LEG not in target.crippled_parts:
				target.crippled_parts.append(BodyPart.RIGHT_LEG)
				status_effects.append({"type": "crippled_leg", "duration": -1, "part": BodyPart.RIGHT_LEG})
				target.status_effects = status_effects
			applied_effect["description"] = "Right leg crippled"
		
		"DAM_BLIND":
			var has_blind = false
			for e in status_effects:
				if e.type == "blind":
					has_blind = true
					break
			if not has_blind:
				status_effects.append({"type": "blind", "duration": 3, "accuracy_penalty": -40})
				target.status_effects = status_effects
			applied_effect["description"] = "Blinded"
		
		"DAM_LOSE_TURN":
			# Target loses next turn (AP = 0)
			target.ap = 0
			applied_effect["description"] = "Loses next turn"
		
		"DAM_DEAD":
			# Instant death
			target.hp = 0
			target.is_alive = false
			_on_combatant_death(target.id, attacker.id)
			applied_effect["description"] = "Instant death"
		
		"DAM_CRIP_RANDOM":
			# Vanilla _do_random_cripple (combat.cc:4274-4292): randomBetween(0,3) picks
			# one of the four limbs only - eyes are NOT in the vanilla table.
			var parts = [BodyPart.LEFT_LEG, BodyPart.RIGHT_LEG, BodyPart.LEFT_ARM, BodyPart.RIGHT_ARM]
			var part = parts[randi() % parts.size()]
			if part not in target.crippled_parts:
				target.crippled_parts.append(part)
				status_effects.append({"type": "crippled", "duration": -1, "part": part})
				target.status_effects = status_effects
			applied_effect["description"] = "Random limb crippled"
	
	return applied_effect

func _resolve_critical_hit(attacker: Dictionary, target: Dictionary, weapon: Dictionary, hit_location: int, damage: int) -> Dictionary:
	"""Resolve critical hit using vanilla tables.

	Returns {damage, effects, message_id, bypass_armor, effect_index}.
	"""
	var is_player_target = target.team == "player"
	var kill_type = _get_kill_type(target)
	var hit_location_name = _get_hit_location_name(hit_location)
	
	# Vanilla critical effect index (combat.cc:4102-4118):
	#   chance = randomBetween(1,100) + critterGetStat(attacker, STAT_BETTER_CRITICALS)
	#   <=20 -> 0, <=45 -> 1, <=70 -> 2, <=90 -> 3, <=100 -> 4, else 5
	# The project has no STAT_BETTER_CRITICALS; an explicit "better_criticals" derived
	# value is honoured when present, otherwise the bonus is 0.
	var better_criticals := int(_combat_derived(attacker).get("better_criticals", 0))
	var chance = randi() % 100 + 1 + better_criticals
	var crit_roll = 5
	if chance <= 20:
		crit_roll = 0
	elif chance <= 45:
		crit_roll = 1
	elif chance <= 70:
		crit_roll = 2
	elif chance <= 90:
		crit_roll = 3
	elif chance <= 100:
		crit_roll = 4
	
	var entry = _get_critical_table_entry(kill_type, hit_location_name, crit_roll, is_player_target)
	if entry.size() == 0:
		return {"damage": damage, "effects": [], "message_id": 0, "bypass_armor": false, "effect_index": crit_roll}
	
	# Apply damage multiplier from table
	var dmg_mult = entry.get("damage_multiplier", 1)
	var final_damage = int(damage * dmg_mult)
	
	# Apply critical effects
	var effects = _apply_critical_effect(target, attacker, entry, final_damage)
	
	var message_id = entry.get("message_id", 0)
	# DAM_BYPASS (combat.cc:4530-4532): DT and DR both dropped to 20%, finesse skipped.
	var bypass_armor := _entry_has_flag(entry, "DAM_BYPASS")
	
	return {
		"damage": final_damage,
		"effects": effects,
		"message_id": message_id,
		"bypass_armor": bypass_armor,
		"effect_index": crit_roll
	}

## True when a table entry's effect_flags / failure_effect contain the given DAM_* flag.
func _entry_has_flag(entry: Dictionary, flag: String) -> bool:
	for key in ["effect_flags", "failure_effect"]:
		var raw = entry.get(key, 0)
		if typeof(raw) == TYPE_STRING:
			for part in str(raw).split("|", false):
				if part.strip_edges() == flag:
					return true
	return false

## Vanilla critical-failure roll and effects (combat.cc:4178-4271).
## Returns an Array of effect dicts; each entry also carries the flag that caused it.
## PARTIAL: DAM_DROP / DAM_DESTROY / DAM_DUD / DAM_ON_FIRE / DAM_HURT_SELF are not
## resolved inside vanilla attackComputeCriticalFailure either (they are consumed later by
## the action code), so the project records them as flags + status entries only.
func _apply_critical_failure(attacker: Dictionary, weapon: Dictionary) -> Array:
	var effects: Array = []
	if _critical_failure_table.is_empty():
		return effects
	if attacker.is_empty():
		return effects
	
	# weaponGetCriticalFailureType() (item.cc:1731-1741); -1 is clamped to 0 (combat.cc:4198-4201).
	# data/weapons.json carries no critical_failure_type yet, so the default table is row 0.
	var cf_type := int(weapon.get("critical_failure_type", -1))
	if cf_type < 0 or cf_type >= _critical_failure_table.size():
		cf_type = 0
	
	# chance = randomBetween(1,100) - 5 * (LUCK - 5)  (combat.cc:4203)
	var stats = attacker.get("stats", {})
	var luck := int(stats.get("fortune", 5))
	var chance := (randi() % 100 + 1) - 5 * (luck - 5)
	var effect_index := 4
	if chance <= 20:
		effect_index = 0
	elif chance <= 50:
		effect_index = 1
	elif chance <= 75:
		effect_index = 2
	elif chance <= 95:
		effect_index = 3
	
	var row = _critical_failure_table[cf_type]
	if typeof(row) != TYPE_ARRAY or effect_index >= row.size():
		return effects
	var raw_flags = row[effect_index]
	# flags == 0 means "nothing happens" (combat.cc:4217-4219)
	if typeof(raw_flags) == TYPE_INT and int(raw_flags) == 0:
		return effects
	
	var flag_names: Array = []
	if typeof(raw_flags) == TYPE_STRING:
		for part in str(raw_flags).split("|", false):
			flag_names.append(part.strip_edges())
	for flag in flag_names:
		match flag:
			"DAM_LOSE_TURN":
				attacker["ap"] = 0
				effects.append({"flag": flag, "description": "Loses next turn"})
			
			"DAM_KNOCKED_DOWN", "DAM_KNOCKED_OUT", "DAM_BLIND", "DAM_CRIP_LEG_LEFT", "DAM_CRIP_LEG_RIGHT", "DAM_CRIP_ARM_LEFT", "DAM_CRIP_ARM_RIGHT", "DAM_CRIP_RANDOM":
				effects.append(_apply_single_effect(attacker, attacker, flag, 0))
			
			"DAM_HIT_SELF", "DAM_HURT_SELF":
				# Vanilla: attackComputeDamage(attack, ammoQuantity, 2) - weapon damage on self.
				var self_damage := _critical_failure_self_damage(attacker, weapon)
				attacker["hp"] = max(0, int(attacker.get("hp", 0)) - self_damage)
				if int(attacker["hp"]) <= 0:
					attacker["is_alive"] = false
				effects.append({"flag": flag, "description": "Weapon hits self", "damage": self_damage})
			
			"DAM_EXPLODE":
				# Vanilla: attackComputeDamage(attack, 1, 2) - one round of damage on self.
				var explode_damage := _critical_failure_self_damage(attacker, weapon)
				attacker["hp"] = max(0, int(attacker.get("hp", 0)) - explode_damage)
				if int(attacker["hp"]) <= 0:
					attacker["is_alive"] = false
				effects.append({"flag": flag, "description": "Weapon explodes", "damage": explode_damage})
			
			"DAM_LOSE_AMMO":
				if _is_ranged_weapon(weapon):
					# Vanilla: ammoQuantity = ammoGetQuantity(weapon) - the whole magazine is lost.
					var before := int(weapon.get("ammo_count", weapon.get("current_ammo", 0)))
					weapon["ammo_count"] = 0
					weapon["current_ammo"] = 0
					effects.append({"flag": flag, "description": "All loaded ammo lost", "ammo_lost": before})
				else:
					# Melee weapons have no ammo; vanilla clears the flag.
					effects.append({"flag": flag, "description": "Ignored (melee weapon)", "applied": false})
			
			"DAM_DROP":
				_add_status_flag(attacker, {"type": "weapon_dropped"})
				attacker["weapon"] = {}
				effects.append({"flag": flag, "description": "Weapon dropped"})
			
			"DAM_DESTROY":
				_add_status_flag(attacker, {"type": "weapon_destroyed"})
				attacker["weapon"] = {}
				effects.append({"flag": flag, "description": "Weapon destroyed"})
			
			"DAM_DUD":
				_add_status_flag(attacker, {"type": "weapon_dud"})
				effects.append({"flag": flag, "description": "Weapon dud"})
			
			"DAM_ON_FIRE":
				_add_status_flag(attacker, {"type": "on_fire", "duration": 2})
				effects.append({"flag": flag, "description": "Catch fire"})
			
			_:
				effects.append({"flag": flag, "description": "Unhandled vanilla flag", "applied": false})
	
	return effects

## Self-inflicted critical-failure damage.
## Vanilla calls attackComputeDamage(attack, ammoQuantity, 2) (combat.cc:4228-4233); the
## project has no ammo-quantity plumbing in the CF path, so the damage is a single weapon
## roll scaled by the same 2x multiplier the vanilla call passes in.
func _critical_failure_self_damage(attacker: Dictionary, weapon: Dictionary) -> int:
	var dmg_min := int(weapon.get("damage_min", 1))
	var dmg_max := int(weapon.get("damage_max", dmg_min))
	if dmg_max < dmg_min:
		dmg_max = dmg_min
	var roll := randi() % (dmg_max - dmg_min + 1) + dmg_min
	# Vanilla: damage /= 2 inside attackComputeDamage, so a 2x multiplier cancels out.
	return max(1, roll * 2 / 2)

func _add_status_flag(target: Dictionary, status: Dictionary) -> void:
	var status_effects = target.get("status_effects", [])
	for e in status_effects:
		if typeof(e) == TYPE_DICTIONARY and str(e.get("type", "")) == str(status.get("type", "")):
			return
	status_effects.append(status)
	target["status_effects"] = status_effects

## Vanilla aimed-shot AP cost: base AP + 1 flat (item.cc:1706-1708), minimum 1
## (item.cc:1710-1712). Fast Shot / perk reductions happen before the +1 in vanilla.
func _attack_ap_cost(attacker: Dictionary, weapon: Dictionary, aim_mode: String) -> int:
	var ap_cost := int(weapon.get("ap_cost", 5))
	var derived := _combat_derived(attacker)
	if aim_mode == "burst":
		ap_cost = int(ap_cost * 2)
	# Fast Shot: ranged attacks costing more than 2 AP cost 1 AP less (trait.cc:216-220).
	if _is_ranged_weapon(weapon):
		var ranged_ap_delta := int(derived.get("ranged_ap_modifier", 0))
		if ranged_ap_delta != 0 and ap_cost > int(derived.get("ranged_ap_threshold", 2)):
			ap_cost += ranged_ap_delta
	if aim_mode == "aimed":
		ap_cost += 1
	return max(1, ap_cost)

## Vanilla called shot AP cost: same cost as a normal shot, +1 for aiming (item.cc:1706-1708).
func _called_shot_ap_cost(attacker: Dictionary, weapon: Dictionary) -> int:
	return _attack_ap_cost(attacker, weapon, "aimed")

## Test helper: expose the called-shot AP rule.
func calculate_called_shot_ap_cost_test(attacker: Dictionary, weapon: Dictionary) -> int:
	return _called_shot_ap_cost(attacker, weapon)

## Test helper: expose the normal/aimed/burst AP rule.
func calculate_attack_ap_cost_test(attacker: Dictionary, weapon: Dictionary, aim_mode: String) -> int:
	return _attack_ap_cost(attacker, weapon, aim_mode)

## Test helper: expose the vanilla hit-location penalty for a body part.
func get_body_part_accuracy_modifier(body_part: int) -> int:
	if BODY_PART_DATA.has(body_part):
		return int(BODY_PART_DATA[body_part].acc_mod)
	return 0

## Vanilla miss outcome.
## random.cc:101-131 (randomTranslateRoll): on failure (delta < 0) there is a
## randomBetween(1,100) <= -delta / 10 chance of a CRITICAL_FAILURE.
## combat.cc:3856-3862 then upgrades a plain failure to CRITICAL_FAILURE when the
## PLAYER selected the Jinxed trait/perk and randomBetween(0,1) == 1.
## The project already rolled `roll` against `hit_chance`, so delta maps to
## (hit_chance - roll) for the miss case.
func _resolve_miss_outcome(hit_chance: int, roll: int) -> Dictionary:
	var failure_margin := hit_chance - roll
	if failure_margin > 0:
		failure_margin = 0
	# Base margin rule: -delta / 10 percent (integer division), only on a real miss.
	var crit_percent := int(-failure_margin / 10)
	if crit_percent > 0 and (randi() % 100 + 1) <= crit_percent:
		return {"result": CombatResult.CRITICAL_FAILURE, "source": "margin"}
	# Jinxed upgrade: player-scoped, 50% of remaining misses.
	if _player_has_jinxed() and randi() % 2 == 1:
		return {"result": CombatResult.CRITICAL_FAILURE, "source": "jinxed"}
	return {"result": CombatResult.MISS, "source": ""}

## Test helper: expose the vanilla miss / critical-failure rule.
func resolve_miss_outcome_test(hit_chance: int, roll: int) -> int:
	return int(_resolve_miss_outcome(hit_chance, roll).get("result", CombatResult.MISS))

## Test helper: same rule, but keeps the source label ("margin" / "jinxed" / "").
func resolve_miss_outcome_full_test(hit_chance: int, roll: int) -> Dictionary:
	return _resolve_miss_outcome(hit_chance, roll)

func _perform_attack(attacker_id: String, target_id: String, aim_mode: String) -> bool:
	var attacker = _get_participant(attacker_id)
	var target = _get_participant(target_id)
	
	if not attacker or not target or not attacker.is_alive or not target.is_alive:
		return false
	
	var weapon = attacker.weapon
	if not weapon or weapon.size() == 0:
		weapon = _unarmed_weapon(attacker)
	
	# Vanilla rejects the shot before AP is spent when the magazine is empty
	# (ranged weapons only; melee/unarmed have no magazine).
	var magazine := int(weapon.get("magazine_capacity", 0))
	if magazine > 0 and int(weapon.get("current_ammo", 0)) <= 0:
		print("Out of ammo")
		return false
	
	var derived := _combat_derived(attacker)
	if aim_mode == "aimed" and not bool(derived.get("aimed_shots_allowed", true)):
		print("Aimed shots unavailable (Fast Shot)")
		return false
	
	var ap_cost := _attack_ap_cost(attacker, weapon, aim_mode)
	
	if attacker.ap < ap_cost:
		print("Not enough AP")
		return false
	
	attacker.ap -= ap_cost
	# Rounds are consumed even on a miss: a single shot fires one, a burst
	# fires min(burst_shots, loaded) rounds, each resolved separately below.
	var burst_rounds := 1
	if aim_mode == "burst":
		burst_rounds = int(weapon.get("burst_shots", 3))
		if magazine > 0:
			burst_rounds = min(burst_rounds, int(weapon.get("current_ammo", 0)))
	if magazine > 0:
		weapon.current_ammo = max(0, int(weapon.get("current_ammo", 0)) - burst_rounds)
	var audio_manager = _autoload("AudioManager") if is_inside_tree() else null
	if audio_manager:
		audio_manager.play("gunshot")
	
	# Calculate hit chance
	var hit_chance = _calculate_hit_chance(attacker, target, weapon, aim_mode)
	# Vanilla jinxed is a PLAYER trait/perk that upgrades ANY attacker's failure,
	# so it must be resolved from the player, never from the acting critter
	# (combat.cc:3856-3862) - handled inside _resolve_miss_outcome().
	var is_critical = false
	var damage = 0
	var actual_damage = 0
	var result_type = CombatResult.MISS
	var critical_data = {}
	var cf_effects: Array = []
	var any_hit := false
	var any_crit := false
	var miss_result := CombatResult.MISS
	var roll := 0
	for burst_index in range(burst_rounds):
		if not target.is_alive:
			break
		roll = randi() % 100
		if roll < hit_chance:
			# Hit!
			any_hit = true
			var round_damage = _calculate_damage(attacker, target, weapon, aim_mode)
			var bypass_armor := false
			
			# Critical check
			var crit_chance = weapon.get("crit_chance", 5) + int(_combat_derived(attacker).get("critical_chance", attacker.stats.get("fortune", 5)))
			if roll < crit_chance:
				any_crit = true
				is_critical = true
				# Use vanilla critical hit tables instead of simple multiplier
				# For normal attacks, use UNCALLED hit location
				var hit_location = BodyPart.TORSO  # Default torso for non-called shots
				critical_data = _resolve_critical_hit(attacker, target, weapon, hit_location, round_damage)
				round_damage = critical_data.damage
				bypass_armor = bool(critical_data.get("bypass_armor", false))
			
			# Apply damage with ammo modifiers
			var ammo_type = weapon.get("ammo_type", "")
			var round_actual = _apply_damage(target, round_damage, weapon.get("damage_type", DamageType.NORMAL), ammo_type, weapon, attacker, bypass_armor)
			damage += round_damage
			actual_damage += round_actual
			target.hp = max(0, target.hp - round_actual)
			_sync_player_target_hp(target)
			
			if target.hp <= 0:
				target.is_alive = false
				_on_combatant_death(target_id, attacker_id)
				break
		elif burst_index == 0:
			# Vanilla miss handling: base critical-failure margin rule (random.cc:101-131)
			# followed by the player-scoped jinxed upgrade (combat.cc:3856-3862).
			var miss_outcome = _resolve_miss_outcome(hit_chance, roll)
			miss_result = miss_outcome.result
			if miss_result == CombatResult.CRITICAL_FAILURE:
				critical_data = {
					"critical_failure": true,
					"source": miss_outcome.source
				}
				cf_effects = _apply_critical_failure(attacker, weapon)
	if any_hit:
		result_type = CombatResult.CRITICAL if any_crit else CombatResult.HIT
	else:
		result_type = miss_result
	
	var result = {
		"attacker": attacker_id,
		"target": target_id,
		"result": result_type,
		"damage": actual_damage,
		"hit_chance": hit_chance,
		"roll": roll,
		"bloody_mess_visual": bool(_combat_derived(attacker).get("bloody_mess_visual", false)),
		"ap_cost": ap_cost,
		"is_critical": is_critical,
		"aim_mode": aim_mode
	}
	
	if is_critical:
		result["critical_effects"] = critical_data.get("effects", [])
		result["critical_message_id"] = critical_data.get("message_id", 0)
		result["bypass_armor"] = bool(critical_data.get("bypass_armor", false))
	
	if result_type == CombatResult.CRITICAL_FAILURE:
		result["critical_failure_effects"] = cf_effects
		result["critical_failure_source"] = str(critical_data.get("source", ""))
	
	action_performed.emit(attacker_id, "attack", target_id, result)
	
	# Check combat end
	_check_combat_end()
	
	if attacker.ap < 5:  # Minimum AP for any action
		call_deferred("_end_turn")
	
	return true

func _perform_called_shot(attacker_id: String, target_id: String, body_part: int) -> bool:
	var attacker = _get_participant(attacker_id)
	var target = _get_participant(target_id)
	
	if not attacker or not target or not attacker.is_alive or not target.is_alive:
		return false
	
	var weapon = attacker.weapon
	if not weapon or weapon.size() == 0:
		weapon = _unarmed_weapon(attacker)
	
	# Empty magazine blocks the shot before AP is spent (same rule as _perform_attack).
	var magazine := int(weapon.get("magazine_capacity", 0))
	if magazine > 0 and int(weapon.get("current_ammo", 0)) <= 0:
		print("Out of ammo")
		return false
	
	# Validate body part
	if not BODY_PART_DATA.has(body_part):
		return false
	
	var part_data = BODY_PART_DATA[body_part]
	# Vanilla aimed shot = base AP + 1 flat (item.cc:1706-1708), not a multiplier.
	var ap_cost := _called_shot_ap_cost(attacker, weapon)
	
	if attacker.ap < ap_cost:
		return false
	
	attacker.ap -= ap_cost
	if magazine > 0:
		weapon.current_ammo = max(0, int(weapon.get("current_ammo", 0)) - 1)
	var audio_manager = _autoload("AudioManager") if is_inside_tree() else null
	if audio_manager:
		audio_manager.play("gunshot")
	
	# Vanilla called-shot to-hit (combat.cc:4437-4441): the look-up is a normal attack
	# plus the hit-location penalty, halved (integer division) for melee/unarmed.
	var location_penalty := int(part_data.acc_mod)
	if not _is_ranged_weapon(weapon):
		location_penalty = int(location_penalty / 2)
	var hit_chance = _calculate_hit_chance(attacker, target, weapon, "normal")
	hit_chance += location_penalty
	hit_chance = clamp(hit_chance, 5, 95)
	
	var roll = randi() % 100
	# Jinxed is a PLAYER trait/perk affecting any attacker (combat.cc:3856-3862).
	var is_critical = false
	var damage = 0
	var actual_damage = 0
	var result_type = CombatResult.MISS
	var applied_effects = []
	var critical_data = {}
	var cf_effects: Array = []
	
	if roll < hit_chance:
		# Hit!
		result_type = CombatResult.HIT
		damage = _calculate_damage(attacker, target, weapon, "aimed")
		# Vanilla called shots have no location damage multiplier; dmg_mult stays 1.0.
		damage = int(damage * part_data.dmg_mult)
		var bypass_armor := false
		
		# Critical check
		var crit_chance = weapon.get("crit_chance", 5) + int(_combat_derived(attacker).get("critical_chance", attacker.stats.get("fortune", 5)))
		if roll < crit_chance:
			result_type = CombatResult.CRITICAL
			is_critical = true
			# Use vanilla critical hit tables for called shots
			critical_data = _resolve_critical_hit(attacker, target, weapon, body_part, damage)
			damage = critical_data.damage
			bypass_armor = bool(critical_data.get("bypass_armor", false))
		
		# Apply damage with ammo modifiers
		var ammo_type = weapon.get("ammo_type", "")
		actual_damage = _apply_damage(target, damage, weapon.get("damage_type", DamageType.NORMAL), ammo_type, weapon, attacker, bypass_armor)
		target.hp = max(0, target.hp - actual_damage)
		_sync_player_target_hp(target)
		
		# Apply body part effects (legacy - for non-critical or additional effects)
		if not is_critical:
			for effect in part_data.effects:
				_apply_body_part_effect(target, effect, body_part)
				applied_effects.append(effect)
		
		if target.hp <= 0:
			target.is_alive = false
			_on_combatant_death(target_id, attacker_id)
	
	else:
		# Vanilla miss handling: margin-based base rule then the jinxed upgrade.
		var miss_outcome = _resolve_miss_outcome(hit_chance, roll)
		result_type = miss_outcome.result
		if result_type == CombatResult.CRITICAL_FAILURE:
			critical_data = {
				"critical_failure": true,
				"source": miss_outcome.source
			}
			cf_effects = _apply_critical_failure(attacker, weapon)
	
	var part_name := _get_hit_location_name(body_part)
	
	var result = {
		"attacker": attacker_id,
		"target": target_id,
		"result": result_type,
		"damage": actual_damage,
		"hit_chance": hit_chance,
		"roll": roll,
		"bloody_mess_visual": bool(_combat_derived(attacker).get("bloody_mess_visual", false)),
		"ap_cost": ap_cost,
		"is_critical": is_critical,
		"body_part": body_part,
		"body_part_name": part_name,
		"effects_applied": applied_effects
	}
	
	if is_critical:
		result["critical_effects"] = critical_data.get("effects", [])
		result["critical_message_id"] = critical_data.get("message_id", 0)
		result["bypass_armor"] = bool(critical_data.get("bypass_armor", false))
	
	if result_type == CombatResult.CRITICAL_FAILURE:
		result["critical_failure_effects"] = cf_effects
		result["critical_failure_source"] = str(critical_data.get("source", ""))
	
	action_performed.emit(attacker_id, "called_shot", target_id, result)
	
	_check_combat_end()
	
	if attacker.ap < 5:
		call_deferred("_end_turn")
	
	return true