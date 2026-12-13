extends SceneTree

## Equipment integration: the Inventory's canonical slots (weapon_primary,
## weapon_secondary, body, ...) feed the player combatant, and equip/unequip
## keeps items and slots consistent.

const InventoryUIScript = preload("res://scripts/ui/inventory_ui.gd")

var passed := 0
var failed := 0

func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		print("FAIL: ", label, (" (" + detail + ")") if detail != "" else "")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var inv = root.get_node("Inventory")
	var gm = root.get_node("GameManager")
	var item_db = root.get_node("ItemDatabase")
	inv.clear()
	for slot in inv.get_all_equipped():
		inv.unequip_item(slot)

	# --- pick equipment from the real database ---------------------------
	var weapon_id := ""
	var two_handed_id := ""
	var armor_id := ""
	var helmet_id := ""
	for item in item_db.get_weapons():
		if ItemDefinition.equipment_slot_name(int(item.equipment_slot)) == "WEAPON_PRIMARY" and weapon_id == "":
			weapon_id = item.item_id
		if ItemDefinition.equipment_slot_name(int(item.equipment_slot)) == "WEAPON_TWO_HANDED" and two_handed_id == "":
			two_handed_id = item.item_id
	for item in item_db.get_armor():
		if ItemDefinition.equipment_slot_name(int(item.equipment_slot)) == "ARMOR_BODY" and armor_id == "":
			armor_id = item.item_id
		if ItemDefinition.equipment_slot_name(int(item.equipment_slot)) == "ARMOR_HEAD" and helmet_id == "":
			helmet_id = item.item_id
	_check("database has weapon/armor samples", weapon_id != "" and armor_id != "")

	# --- slot choice ------------------------------------------------------
	_check("weapon prefers the primary hand",
		InventoryUIScript.pick_equip_slot("WEAPON_PRIMARY", {}) == "weapon_primary")
	_check("second one-handed weapon goes to the secondary hand",
		InventoryUIScript.pick_equip_slot("WEAPON_PRIMARY", {"weapon_primary": {"item_id": "x"}}) == "weapon_secondary")
	_check("two-handed weapon only fits the primary hand",
		InventoryUIScript.pick_equip_slot("WEAPON_TWO_HANDED", {"weapon_primary": {"item_id": "x"}}) == "weapon_primary")
	_check("body armor goes to the body slot",
		InventoryUIScript.pick_equip_slot("ARMOR_BODY", {}) == "body")
	_check("second head item goes to the eyes slot",
		InventoryUIScript.pick_equip_slot("ARMOR_HEAD", {"head": {"item_id": "x"}}) == "eyes")

	# --- equipping a weapon ----------------------------------------------
	inv.add_item({"item_id": weapon_id, "amount": 1})
	var weapon_def = item_db.get_item(weapon_id)
	var slot := InventoryUIScript.pick_equip_slot(ItemDefinition.equipment_slot_name(int(weapon_def.equipment_slot)), inv.get_all_equipped())
	_check("equip succeeds", inv.equip_item(slot, {"item_id": weapon_id, "amount": 1}))
	_check("weapon left the carried inventory", not inv.has_item(weapon_id))
	_check("get_equipped_weapon returns it",
		str(inv.get_equipped_weapon().get("item_id", "")) == weapon_id)

	var combatant: Dictionary = gm.build_player_combatant()
	_check("combatant carries the equipped weapon",
		str(combatant.get("weapon", {}).get("item_id", "")) == weapon_id,
		str(combatant.get("weapon", {})))

	# --- equipping armor --------------------------------------------------
	inv.add_item({"item_id": armor_id, "amount": 1})
	var armor_def = item_db.get_item(armor_id)
	var armor_slot := InventoryUIScript.pick_equip_slot(ItemDefinition.equipment_slot_name(int(armor_def.equipment_slot)), inv.get_all_equipped())
	_check("armor equips into the body slot", armor_slot == "body" and inv.equip_item(armor_slot, {"item_id": armor_id, "amount": 1}))
	_check("get_equipped_armor returns it",
		str(inv.get_equipped_armor().get("item_id", "")) == armor_id)
	combatant = gm.build_player_combatant()
	var armor_entry: Dictionary = combatant.get("armor", {})
	_check("combatant armor has DT/DR keys",
		armor_entry.has("damage_threshold") and armor_entry.has("damage_resistance"))

	# --- stack safety: a stack must not move wholesale --------------------
	inv.add_item({"item_id": weapon_id, "amount": 3})
	var one := {"item_id": weapon_id, "amount": 1}
	_check("equipping from a stack succeeds", inv.equip_item("weapon_secondary", one))
	_check("only one unit left the stack", inv.has_item(weapon_id, 2))

	# --- swapping returns the old item ------------------------------------
	inv.add_item({"item_id": two_handed_id, "amount": 1})
	_check("swapping the primary hand succeeds", inv.equip_item("weapon_primary", {"item_id": two_handed_id, "amount": 1}))
	_check("the swapped-out weapon is back in the inventory", inv.has_item(weapon_id, 3))
	_check("primary hand holds the two-handed weapon",
		str(inv.get_equipped("weapon_primary").get("item_id", "")) == two_handed_id)

	# --- unequipping ------------------------------------------------------
	_check("unequip returns the item", inv.unequip_item("weapon_primary") != null)
	_check("inventory has it again", inv.has_item(two_handed_id, 1))
	_check("primary hand is empty", inv.get_equipped("weapon_primary") == null)

	# --- empty combatant --------------------------------------------------
	inv.unequip_item("weapon_secondary")
	inv.unequip_item("body")
	combatant = gm.build_player_combatant()
	_check("no weapon key without equipment", not combatant.has("weapon"))
	_check("no armor key without equipment", not combatant.has("armor"))

	# --- comparison text (details panel) ----------------------------------
	var weak := ItemDefinition.new()
	weak.item_id = "test_weak"
	weak.damage_min = 2
	weak.damage_max = 4
	weak.ap_cost = 4
	weak.range = 1.0
	var strong := ItemDefinition.new()
	strong.item_id = "test_strong"
	strong.damage_min = 10
	strong.damage_max = 20
	strong.ap_cost = 5
	strong.range = 12.0
	var comparison: String = InventoryUIScript.build_comparison_text(strong, weak)
	_check("comparison reports damage", comparison.contains("Damage 3 → 15 (+12)"), comparison)
	_check("comparison reports AP", comparison.contains("AP 4 → 5"), comparison)
	_check("comparison reports range", comparison.contains("Range 1.0 → 12.0"), comparison)
	_check("no comparison without an equipped item", InventoryUIScript.build_comparison_text(strong, null) == "")
	_check("no comparison for the same item", InventoryUIScript.build_comparison_text(strong, strong) == "")
	var light_armor := ItemDefinition.new()
	light_armor.item_id = "light_armor"
	light_armor.damage_resistance = {0: 5}
	var heavy_armor := ItemDefinition.new()
	heavy_armor.item_id = "heavy_armor"
	heavy_armor.damage_resistance = {0: 10, 2: 20}
	heavy_armor.damage_threshold = {0: 3}
	var armor_comparison: String = InventoryUIScript.build_comparison_text(heavy_armor, light_armor)
	_check("comparison reports DR", armor_comparison.contains("DR 5% → 30% (+25)"), armor_comparison)
	_check("comparison reports DT", armor_comparison.contains("DT 0 → 3 (+3)"), armor_comparison)

	if failed == 0:
		print("RESULT: ALL PASS (%d passed, %d failed)" % [passed, failed])
	else:
		print("RESULT: %d FAILED (%d passed)" % [failed, passed])
	quit()
