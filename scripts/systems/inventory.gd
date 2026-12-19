class_name Inventory
extends Node

## Player inventory management.
## Handles adding, removing, stacking, and querying items.

signal inventory_changed
signal item_added(item_instance: Dictionary)
signal item_removed(item_id: String, amount: int)
signal capacity_exceeded(item_instance: Dictionary)
signal item_equipped(slot: String, item_instance: Dictionary)
signal item_unequipped(slot: String, item_instance: Dictionary)
signal chem_state_changed

@export var max_weight: float = 200.0  # Fallback only; see get_max_weight()
@export var max_slots: int = 30

## Effective carry limit. Legacy RADZONE derives it from Might:
## 25 + 25 * BASE_might (+ trait modifiers), exposed by CharacterSystem as
## derived.carry_weight. Falls back to the exported default without it.
func get_max_weight() -> float:
	var cs = get_node_or_null("/root/CharacterSystem")
	if cs:
		var data = cs.get("character_data")
		if data is Dictionary:
			var derived = data.get("derived", {})
			if derived is Dictionary and derived.has("carry_weight"):
				return float(derived["carry_weight"])
	return max_weight

var items: Array[Dictionary] = []  # Array of item instances
var _item_database

# Money (scrip) - stored here for quest system integration
var scrip: int = 0

# Equipment slots (RADZONE-style)
var equipment: Dictionary = {
	"weapon_primary": null,
	"weapon_secondary": null,
	"body": null,
	"head": null,
	"eyes": null,
	"hands": null,
	"feet": null,
	"accessory_1": null,
	"accessory_2": null,
}

# Slot-to-equipment-type mapping for validation
const EQUIPMENT_SLOT_TYPES: Dictionary = {
	"weapon_primary": ["WEAPON_PRIMARY", "WEAPON_TWO_HANDED"],
	"weapon_secondary": ["WEAPON_PRIMARY", "WEAPON_MELEE"],
	"body": ["ARMOR_BODY"],
	"head": ["ARMOR_HEAD"],
	"eyes": ["ARMOR_HEAD"],  # Glasses, goggles, gas mask
	"hands": ["ARMOR_BODY"],  # Gloves
	"feet": ["ARMOR_BODY"],   # Boots
	"accessory_1": ["ARMOR_BODY", "ARMOR_HEAD"],
	"accessory_2": ["ARMOR_BODY", "ARMOR_HEAD"],
}

# ---------------------------------------------------------------- chem system
# Legacy reference (radzone-ce src/item.cc):
#   :2623-2628 _insert_drug_effect(): int delay = 600 * duration; Chem Resistant -> delay /= 2
#   :2822-2845 _item_d_use(): addictionChance *= 2 (Chem Reliant), /= 2 (Chem Resistant);
#              randomBetween(1, 100) <= addictionChance -> withdrawal
#   :3044-3068 performWithdrawalStart(): int duration = 10080; Chem Reliant -> /= 2
# Project chem data lives in res://data/chems.json (ItemDefinition has no chem
# fields), so definitions are loaded from that file on first use.
const CHEM_DATA_PATH := "res://data/chems.json"
const WITHDRAWAL_BASE_DURATION := 10080.0

## Legacy uses the long stat names in some places and the short ones in
## addiction_effect strings ("int:-1;per:-1;chr:-1"); both collapse onto the
## project SPECIAL keys. hp/ap/dr are derived values, not SPECIAL.
const CHEM_STAT_ALIASES: Dictionary = {
	"strength": "might",
	"perception": "awareness",
	"endurance": "vigor",
	"charisma": "presence",
	"intelligence": "intellect",
	"agility": "dexterity",
	"luck": "fortune",
	"str": "might",
	"per": "awareness",
	"end": "vigor",
	"chr": "presence",
	"int": "intellect",
	"agi": "dexterity",
	"lck": "fortune",
	"hp": "hp",
	"ap": "action_points",
	"dr": "damage_resistance",
}

const CHEM_SPECIAL_KEYS: Array[String] = [
	"might", "awareness", "vigor", "presence", "intellect", "dexterity", "fortune"
]

## Currently active drug effects: {item_id, stat_modifiers, remaining,
## action_points_bonus, damage_resistance_bonus}
var active_chems: Array = []
## Addictions: {item_id: {withdrawal_remaining, withdrawal_active, addiction_effect}}
var chem_addictions: Dictionary = {}
var _chem_defs: Dictionary = {}
var _chem_defs_loaded: bool = false
var _chem_tick_accumulator: float = 0.0

func _ready() -> void:
	_item_database = get_node_or_null("/root/ItemDatabase")

func add_item(item_instance: Dictionary) -> bool:
	if not _validate_instance(item_instance):
		push_error("Invalid item instance")
		return false
	
	var def = _item_database.get_item(item_instance.item_id)
	if not def:
		push_error("Unknown item: ", item_instance.item_id)
		return false
	
	# Check weight capacity
	var current_weight = get_total_weight()
	var added_weight = def.weight * item_instance.amount
	if current_weight + added_weight > get_max_weight():
		capacity_exceeded.emit(item_instance)
		return false
	
	# Try to stack
	if def.is_stackable:
		for existing in items:
			if existing.item_id == item_instance.item_id:
				var space = def.max_stack_size - existing.amount
				if space > 0:
					var add_amount = min(space, item_instance.amount)
					existing.amount += add_amount
					item_instance.amount -= add_amount
					inventory_changed.emit()
					item_added.emit(existing)
					if item_instance.amount <= 0:
						return true
	
	# Add as new stack
	if items.size() >= max_slots:
		capacity_exceeded.emit(item_instance)
		return false
	
	items.append(item_instance)
	inventory_changed.emit()
	item_added.emit(item_instance)
	return true

func remove_item(item_id: String, amount: int = 1) -> int:
	var removed = 0
	for i in range(items.size() - 1, -1, -1):
		var instance = items[i]
		if instance.item_id == item_id:
			var take = min(amount - removed, instance.amount)
			instance.amount -= take
			removed += take
			
			if instance.amount <= 0:
				items.remove_at(i)
			
			if removed >= amount:
				break
	
	if removed > 0:
		inventory_changed.emit()
		item_removed.emit(item_id, removed)
	
	return removed

func has_item(item_id: String, amount: int = 1) -> bool:
	var total = 0
	for instance in items:
		if instance.item_id == item_id:
			total += instance.amount
			if total >= amount:
				return true
	return false

func get_item_count(item_id: String) -> int:
	var total = 0
	for instance in items:
		if instance.item_id == item_id:
			total += instance.amount
	return total

func get_money() -> int:
	"""Get current scrip amount."""
	return scrip

func add_money(amount: int) -> void:
	"""Add scrip to player."""
	scrip += amount
	inventory_changed.emit()

func remove_money(amount: int) -> bool:
	"""Remove scrip from player. Returns true if successful."""
	if scrip >= amount:
		scrip -= amount
		inventory_changed.emit()
		return true
	return false

func get_item_instance(item_id: String) -> Variant:
	for instance in items:
		if instance.item_id == item_id:
			return instance
	return null

func get_items() -> Array[Dictionary]:
	return items.duplicate(true)

func get_total_weight() -> float:
	var total = 0.0
	for instance in items:
		var def = _item_database.get_item(instance.item_id)
		if def:
			total += def.weight * instance.amount
	# Add equipped items weight
	for slot in equipment:
		var equipped = equipment[slot]
		if equipped:
			var def = _item_database.get_item(equipped.item_id)
			if def:
				total += def.weight * equipped.amount
	return total

func get_used_slots() -> int:
	return items.size()

func get_available_weight() -> float:
	return get_max_weight() - get_total_weight()

func get_available_slots() -> int:
	return max_slots - items.size()

func clear() -> void:
	items.clear()
	inventory_changed.emit()

# Equipment System
func can_equip(slot: String, item_instance: Dictionary) -> bool:
	if not equipment.has(slot):
		push_error("Invalid equipment slot: ", slot)
		return false
	
	if not item_instance:
		return true  # Can always unequip
	
	var def = _item_database.get_item(item_instance.item_id)
	if not def:
		return false
	
	# Check slot compatibility
	var allowed_types = EQUIPMENT_SLOT_TYPES.get(slot, [])
	if allowed_types:
		var item_slot = ItemDefinition.equipment_slot_name(int(def.equipment_slot))
		if item_slot not in allowed_types:
			return false
	
	# Check if slot is already occupied
	if equipment[slot] and equipment[slot].item_id == item_instance.item_id:
		return false  # Already equipped this exact instance
	
	return true

func equip_item(slot: String, item_instance: Dictionary) -> bool:
	if not can_equip(slot, item_instance):
		return false
	
	# Remove from inventory first
	if item_instance:
		if not has_item(item_instance.item_id, item_instance.amount):
			return false
		remove_item(item_instance.item_id, item_instance.amount)
	
	# Unequip current item if any
	var old_item = equipment[slot]
	if old_item:
		# Add old item back to inventory
		add_item(old_item)
	
	# Equip new item
	equipment[slot] = item_instance.duplicate(true) if item_instance else null
	inventory_changed.emit()
	
	if item_instance:
		item_equipped.emit(slot, item_instance)
	else:
		item_unequipped.emit(slot, old_item)
	
	return true

func unequip_item(slot: String) -> Variant:
	if not equipment.has(slot):
		push_error("Invalid equipment slot: ", slot)
		return null
	
	var old_item = equipment[slot]
	if not old_item:
		return null
	
	# Try to add back to inventory
	if add_item(old_item):
		equipment[slot] = null
		inventory_changed.emit()
		item_unequipped.emit(slot, old_item)
		return old_item
	else:
		push_error("Cannot unequip: inventory full")
		return null

func get_equipped(slot: String) -> Variant:
	return equipment.get(slot, null)

func get_all_equipped() -> Dictionary:
	return equipment.duplicate(true)

## Canonical weapon slot accessor: primary hand first, then secondary.
## Consumers (combat HUD/UI, player combatant) must use this instead of
## guessing slot names like "weapon_right" or "weapon".
func get_equipped_weapon() -> Dictionary:
	for slot in ["weapon_primary", "weapon_secondary"]:
		var item: Variant = equipment.get(slot)
		if item is Dictionary:
			return item
	return {}

## Canonical body-armor accessor (the "body" slot).
func get_equipped_armor() -> Dictionary:
	var item: Variant = equipment.get("body")
	return item if item is Dictionary else {}

func get_equipped_bonuses() -> Dictionary:
	"""Calculate total stat bonuses from equipped items"""
	var bonuses = {
		"damage_threshold": 0,
		"damage_resistance": 0,
		"stealth_modifier": 0,
		"radiation_resistance": 0,
		"poison_resistance": 0,
		"energy_resistance": 0,
		"fire_resistance": 0,
		"explosive_resistance": 0,
		"might": 0,
		"awareness": 0,
		"vigor": 0,
		"presence": 0,
		"intellect": 0,
		"dexterity": 0,
		"fortune": 0,
		"action_points": 0,
		"carry_weight": 0,
		"special_properties": [],
	}
	
	for slot in equipment:
		var item_instance = equipment[slot]
		if item_instance:
			var def = _item_database.get_item(item_instance.item_id)
			if def:
				# Armor resistances
				bonuses.damage_threshold += def.damage_threshold
				bonuses.damage_resistance += def.damage_resistance
				bonuses.stealth_modifier += def.stealth_modifier
				bonuses.radiation_resistance += def.radiation_resistance
				bonuses.poison_resistance += def.poison_resistance
				bonuses.energy_resistance += def.energy_resistance
				bonuses.fire_resistance += def.fire_resistance
				bonuses.explosive_resistance += def.explosive_resistance
				
				# Special properties
				for prop in def.special_properties:
					if prop not in bonuses.special_properties:
						bonuses.special_properties.append(prop)
	
	return bonuses

# ------------------------------------------------------------- chem functions
func _ensure_chem_defs() -> void:
	if _chem_defs_loaded:
		return
	_chem_defs_loaded = true
	var file := FileAccess.open(CHEM_DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("Inventory: cannot open ", CHEM_DATA_PATH)
		return
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Inventory: invalid chem data in ", CHEM_DATA_PATH)
		return
	for entry in (parsed as Dictionary).get("chems", []):
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		if not bool((entry as Dictionary).get("is_chem", false)):
			continue
		var item_id := str((entry as Dictionary).get("item_id", ""))
		if item_id.is_empty():
			continue
		_chem_defs[item_id] = (entry as Dictionary).duplicate(true)

## Return the raw chem definition from res://data/chems.json, or {} for non-chems.
func get_chem_def(item_id: String) -> Dictionary:
	_ensure_chem_defs()
	return (_chem_defs.get(item_id, {}) as Dictionary).duplicate(true)

func is_chem(item_id: String) -> bool:
	_ensure_chem_defs()
	return _chem_defs.has(item_id)

## Legacy trait multipliers for the current player. Traits are authoritative
## (derive_stats may be stale in a fresh session); derived stats are the
## fallback when the traits array is unavailable.
func _player_chem_multipliers() -> Dictionary:
	var mults := {
		"addiction_chance": 1.0,
		"drug_duration": 1.0,
		"withdrawal_duration": 1.0,
	}
	var game_manager = get_node_or_null("/root/GameManager")
	if game_manager == null:
		return mults
	var player_data = game_manager.get("player_data")
	if typeof(player_data) != TYPE_DICTIONARY:
		return mults
	var pd: Dictionary = player_data
	var traits: Array = pd.get("traits", [])
	if not traits.is_empty():
		if traits.has("chem_reliant"):
			mults["addiction_chance"] *= 2.0
			mults["withdrawal_duration"] *= 0.5
		if traits.has("chem_resistant"):
			mults["addiction_chance"] *= 0.5
			mults["drug_duration"] *= 0.5
		return mults
	var derived = pd.get("derived", {})
	if typeof(derived) == TYPE_DICTIONARY:
		var d: Dictionary = derived
		mults["addiction_chance"] = float(d.get("addiction_chance_multiplier", 1.0))
		mults["drug_duration"] = float(d.get("drug_duration_multiplier", 1.0))
		mults["withdrawal_duration"] = float(d.get("withdrawal_duration_multiplier", 1.0))
	return mults

## Consume one chem and apply its effect. `forced_roll` (1..100) bypasses the
## addiction roll for tests.
func use_chem(item_id: String, forced_roll: int = -1) -> bool:
	var chem_def := get_chem_def(item_id)
	if chem_def.is_empty():
		return false
	if not has_item(item_id, 1):
		return false
	var mults := _player_chem_multipliers()
	if remove_item(item_id, 1) <= 0:
		return false

	# item.cc:2623-2628 -> drug delay (Chem Resistant halves it).
	var duration := float(chem_def.get("duration", 0)) * float(mults["drug_duration"])
	var refreshed := false
	for entry in active_chems:
		if str((entry as Dictionary).get("item_id", "")) == item_id:
			# Re-using the same drug refreshes the timer instead of stacking.
			(entry as Dictionary)["remaining"] = duration
			refreshed = true
			break
	if not refreshed:
		active_chems.append({
			"item_id": item_id,
			"stat_modifiers": ((chem_def.get("stat_modifiers", {}) as Dictionary).duplicate(true)),
			"remaining": duration,
			"action_points_bonus": int(chem_def.get("action_points_bonus", 0)),
			"damage_resistance_bonus": int(chem_def.get("damage_resistance_bonus", 0)),
		})

	# item.cc:2822-2845 -> addiction roll (integer arithmetic, so /2 truncates).
	var chance_base := int(chem_def.get("addiction_chance", 0))
	if chance_base > 0 and not chem_addictions.has(item_id):
		var chance := int(float(chance_base) * float(mults["addiction_chance"]))
		var roll := forced_roll if forced_roll > 0 else (randi() % 100 + 1)
		if roll <= chance:
			chem_addictions[item_id] = {
				"withdrawal_remaining": WITHDRAWAL_BASE_DURATION * float(mults["withdrawal_duration"]),
				"withdrawal_active": false,
				"addiction_effect": str(chem_def.get("addiction_effect", "")),
			}
	chem_state_changed.emit()
	return true

## Advance chem timers. Expired drugs start their withdrawal; expired
## withdrawals clear the addiction.
func advance_chem_time(seconds: float) -> void:
	if seconds <= 0.0:
		return
	var changed := false
	var just_started: Array = []
	for i in range(active_chems.size() - 1, -1, -1):
		var entry: Dictionary = active_chems[i]
		entry["remaining"] = float(entry.get("remaining", 0.0)) - seconds
		if float(entry["remaining"]) > 0.0:
			continue
		var expired_id := str(entry.get("item_id", ""))
		active_chems.remove_at(i)
		changed = true
		if chem_addictions.has(expired_id):
			var addiction: Dictionary = chem_addictions[expired_id]
			if not bool(addiction.get("withdrawal_active", false)):
				addiction["withdrawal_active"] = true
				chem_addictions[expired_id] = addiction
				just_started.append(expired_id)
	for item_id in chem_addictions.keys():
		if just_started.has(item_id):
			continue
		var addiction: Dictionary = chem_addictions[item_id]
		if not bool(addiction.get("withdrawal_active", false)):
			continue
		addiction["withdrawal_remaining"] = float(addiction.get("withdrawal_remaining", 0.0)) - seconds
		changed = true
		if float(addiction["withdrawal_remaining"]) <= 0.0:
			chem_addictions.erase(item_id)
		else:
			chem_addictions[item_id] = addiction
	if changed:
		chem_state_changed.emit()

func _process(delta: float) -> void:
	if active_chems.is_empty() and chem_addictions.is_empty():
		_chem_tick_accumulator = 0.0
		return
	_chem_tick_accumulator += delta
	if _chem_tick_accumulator < 0.1:
		return
	var step := _chem_tick_accumulator
	_chem_tick_accumulator = 0.0
	advance_chem_time(step)

## Aggregate active drug bonuses plus active withdrawal penalties onto the
## project SPECIAL/derived keys (summed as integers).
func get_chem_stat_modifiers() -> Dictionary:
	var totals: Dictionary = {}
	for entry in active_chems:
		var mods = (entry as Dictionary).get("stat_modifiers", {})
		if typeof(mods) == TYPE_DICTIONARY:
			_add_chem_modifiers(totals, mods)
		var ap_bonus := int((entry as Dictionary).get("action_points_bonus", 0))
		if ap_bonus != 0:
			totals["action_points"] = int(totals.get("action_points", 0)) + ap_bonus
		var dr_bonus := int((entry as Dictionary).get("damage_resistance_bonus", 0))
		if dr_bonus != 0:
			totals["damage_resistance"] = int(totals.get("damage_resistance", 0)) + dr_bonus
	for item_id in chem_addictions:
		var addiction: Dictionary = chem_addictions[item_id]
		if bool(addiction.get("withdrawal_active", false)):
			_add_chem_effect_string(totals, str(addiction.get("addiction_effect", "")))
	return totals

func get_active_chem_effects() -> Array:
	return active_chems.duplicate(true)

func get_chem_addictions() -> Dictionary:
	return chem_addictions.duplicate(true)

func clear_chems() -> void:
	active_chems.clear()
	chem_addictions.clear()
	_chem_tick_accumulator = 0.0
	chem_state_changed.emit()

func _chem_stat_key(raw: String) -> String:
	var key := raw.strip_edges().to_lower()
	if CHEM_STAT_ALIASES.has(key):
		return str(CHEM_STAT_ALIASES[key])
	if CHEM_SPECIAL_KEYS.has(key):
		return key
	return ""

func _add_chem_modifiers(totals: Dictionary, mods: Dictionary) -> void:
	for raw_key in mods.keys():
		var key := _chem_stat_key(str(raw_key))
		if key.is_empty():
			continue
		totals[key] = int(totals.get(key, 0)) + int(mods[raw_key])

## Parses legacy withdrawal strings such as "str:-2;end:-2;hp:-20".
func _add_chem_effect_string(totals: Dictionary, effect: String) -> void:
	for part in effect.split(";", false):
		var kv := str(part).split(":", false)
		if kv.size() != 2:
			continue
		var key := _chem_stat_key(kv[0])
		if key.is_empty():
			continue
		totals[key] = int(totals.get(key, 0)) + int(str(kv[1]).strip_edges())

func get_save_data() -> Dictionary:
	var data = {
		"inventory": items.duplicate(true),
		"equipment": {},
		"scrip": scrip,
		"active_chems": active_chems.duplicate(true),
		"chem_addictions": chem_addictions.duplicate(true),
	}
	for slot in equipment:
		if equipment[slot]:
			data.equipment[slot] = equipment[slot].duplicate(true)
	return data

func load_save_data(data) -> void:
	items.clear()
	if typeof(data) == TYPE_DICTIONARY:
		# New format with equipment
		for instance in data.get("inventory", []):
			if _validate_instance(instance):
				items.append(instance)
		var equipment_data = data.get("equipment", {})
		for slot in equipment_data:
			if equipment.has(slot) and equipment_data[slot]:
				equipment[slot] = equipment_data[slot].duplicate(true)
		scrip = data.get("scrip", 0)
	else:
		# Old format - just inventory array
		for instance in data:
			if _validate_instance(instance):
				items.append(instance)
	# Chem state: older saves have no chem keys -> start clean, no error.
	active_chems.clear()
	chem_addictions.clear()
	if typeof(data) == TYPE_DICTIONARY:
		var saved_chems = data.get("active_chems", [])
		if typeof(saved_chems) == TYPE_ARRAY:
			for entry in saved_chems:
				if typeof(entry) == TYPE_DICTIONARY and entry.has("item_id"):
					active_chems.append((entry as Dictionary).duplicate(true))
		var saved_addictions = data.get("chem_addictions", {})
		if typeof(saved_addictions) == TYPE_DICTIONARY:
			for item_id in (saved_addictions as Dictionary).keys():
				var addiction = saved_addictions[item_id]
				if typeof(addiction) == TYPE_DICTIONARY:
					chem_addictions[str(item_id)] = (addiction as Dictionary).duplicate(true)
	chem_state_changed.emit()
	inventory_changed.emit()

func _validate_instance(instance: Dictionary) -> bool:
	return instance.has("item_id") and instance.has("amount") and instance.item_id != ""