class_name InventoryUI
extends CanvasLayer

## Mobile-friendly inventory interface.

signal inventory_closed

var panel: Panel
var items_container: GridContainer
var details_panel: Panel
var item_name_label: Label
var item_description_label: Label
var item_weight_label: Label
var item_value_label: Label
var item_amount_label: Label
var use_button: Button
var drop_button: Button
var equip_button: Button
var comparison_label: Label
var close_button: Button
var weight_label: Label
var scrip_label: Label

var _inventory
var _item_database
var _selected_item: Dictionary = {}

func _ready() -> void:
	# Resolve node references manually to avoid @onready timing issues
	print("InventoryUI _ready: name = ", name, " children:")
	for child in get_children():
		print("  child: ", child.name, " (", child.get_class(), ")")
		if child.get_class() == "Panel":
			for gc in child.get_children():
				print("    grandchild: ", gc.name, " (", gc.get_class(), ")")
				if gc.get_class() == "ScrollContainer":
					for ggc in gc.get_children():
						print("      great-grandchild: ", ggc.name, " (", ggc.get_class(), ")")
	
	panel = get_node_or_null("InventoryPanel")
	items_container = get_node_or_null("InventoryPanel/ScrollContainer/ItemsContainer")
	details_panel = get_node_or_null("InventoryPanel/DetailsPanel")
	item_name_label = get_node_or_null("InventoryPanel/DetailsPanel/ItemName")
	item_description_label = get_node_or_null("InventoryPanel/DetailsPanel/ItemDescription")
	item_weight_label = get_node_or_null("InventoryPanel/DetailsPanel/ItemWeight")
	item_value_label = get_node_or_null("InventoryPanel/DetailsPanel/ItemValue")
	item_amount_label = get_node_or_null("InventoryPanel/DetailsPanel/ItemAmount")
	use_button = get_node_or_null("InventoryPanel/DetailsPanel/UseButton")
	drop_button = get_node_or_null("InventoryPanel/DetailsPanel/DropButton")
	equip_button = get_node_or_null("InventoryPanel/DetailsPanel/EquipButton")
	close_button = get_node_or_null("InventoryPanel/CloseButton")
	weight_label = get_node_or_null("InventoryPanel/WeightLabel")
	scrip_label = get_node_or_null("InventoryPanel/ScripLabel")
	
	# Fallback: search all descendants for mangled names
	if not items_container:
		items_container = _find_node_by_name("ItemsContainer")
		if not items_container:
			items_container = _find_node_by_name("InventoryPanel_ScrollContainer#ItemsContainer")
	if not details_panel:
		details_panel = _find_node_by_name("DetailsPanel")
	if not item_name_label:
		item_name_label = _find_node_by_name("ItemName")
	if not item_description_label:
		item_description_label = _find_node_by_name("ItemDescription")
	if not item_weight_label:
		item_weight_label = _find_node_by_name("ItemWeight")
	if not item_value_label:
		item_value_label = _find_node_by_name("ItemValue")
	if not item_amount_label:
		item_amount_label = _find_node_by_name("ItemAmount")
	if not use_button:
		use_button = _find_node_by_name("UseButton")
	if not drop_button:
		drop_button = _find_node_by_name("DropButton")
	if not equip_button and details_panel:
		# The scene predates equipping; add the button in code so the inventory
		# can actually put items into the equipment slots.
		equip_button = Button.new()
		equip_button.name = "EquipButton"
		equip_button.text = "Equip"
		equip_button.custom_minimum_size = Vector2(120, 56)
		details_panel.add_child(equip_button)
	if not comparison_label and details_panel:
		# The scene predates item comparison; add the label in code.
		comparison_label = Label.new()
		comparison_label.name = "ItemComparison"
		comparison_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		comparison_label.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0))
		details_panel.add_child(comparison_label)
	if not close_button:
		close_button = _find_node_by_name("CloseButton")
	if not weight_label:
		weight_label = _find_node_by_name("WeightLabel")
	if not scrip_label:
		scrip_label = _find_node_by_name("ScripLabel")
	
	print("InventoryUI _ready: panel=", panel, " items_container=", items_container, " details_panel=", details_panel)
	
	if panel:
		panel.visible = false
	if details_panel:
		details_panel.visible = false
	
	_inventory = get_node_or_null("/root/Inventory")
	_item_database = get_node_or_null("/root/ItemDatabase")
	
	if _inventory:
		_inventory.inventory_changed.connect(_refresh_inventory.bind())
	
	var eb = get_node_or_null("/root/EventBus")
	if eb:
		# Events handled via signals, not direct emit
		pass
	
	if close_button:
		close_button.pressed.connect(_on_close_pressed.bind())
	if use_button:
		use_button.pressed.connect(_on_use_pressed.bind())
	if drop_button:
		drop_button.pressed.connect(_on_drop_pressed.bind())
	if equip_button:
		equip_button.pressed.connect(_on_equip_pressed.bind())

func _find_node_by_name(target_name: String) -> Node:
	for child in get_children():
		if child.name == target_name:
			return child
		var found = _find_node_recursive(child, target_name)
		if found:
			return found
	return null

func _find_node_recursive(node: Node, target_name: String) -> Node:
	for child in node.get_children():
		if child.name == target_name:
			return child
		var found = _find_node_recursive(child, target_name)
		if found:
			return found
	return null

func _refresh_inventory() -> void:
	_clear_items()
	
	if not _inventory or not items_container:
		return
	
	for instance in _inventory.items:
		var def = _item_database.get_item(instance.item_id)
		if not def:
			continue
		
		var btn = TextureButton.new()
		btn.custom_minimum_size = Vector2(64, 64)
		btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		# Ignore the source texture size so custom_minimum_size (64x64) is the button size.
		# Without this, TextureButton derives its minimum size from the texture and the icon
		# renders at native resolution, overflowing the inventory grid cell.
		btn.ignore_texture_size = true
		
		if def.icon_path != "":
			var tex = null
			if ResourceLoader.exists(def.icon_path):
				tex = load(def.icon_path)
			if tex:
				btn.texture_normal = tex
			else:
				# Fallback: create a colored rectangle
				btn.texture_normal = _create_placeholder_texture(Color(0.5, 0.5, 0.8))
		
		btn.tooltip_text = def.display_name
		btn.pressed.connect(_on_item_selected.bind(instance))
		items_container.add_child(btn)
		
		# Amount label for stacked items
		if instance.amount > 1:
			var amount_label = Label.new()
			amount_label.text = "x" + str(instance.amount)
			amount_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			amount_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			amount_label.add_theme_font_size_override("font_size", 12)
			amount_label.add_theme_color_override("font_color", Color(1, 1, 1))
			btn.add_child(amount_label)
			# Anchor to the button's bottom-right corner with a 4px inset. Setting the
			# preset first and then assigning offsets put the label outside the button
			# (offsets are relative to the anchor, so positive values moved it past
			# the right/bottom edge); set_anchors_and_offsets_preset keeps the label's
			# minimum size and applies the margin in one step.
			amount_label.set_anchors_and_offsets_preset(
				Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 4
			)
	
	var all_equipped: Dictionary = _inventory.get_all_equipped()
	for slot in all_equipped:
		var equipped = all_equipped[slot]
		if typeof(equipped) == TYPE_DICTIONARY and not (equipped as Dictionary).is_empty():
			_add_equipped_entry(str(slot), equipped as Dictionary)
	
	_update_weight_display()

func _add_equipped_entry(slot: String, instance: Dictionary) -> void:
	# Equipped items are hidden from _inventory.items, so list them too (marked
	# [E]) - otherwise an equipped weapon or armor could never be selected and
	# unequipped again.
	var def = _item_database.get_item(instance.item_id) if _item_database else null
	if not def:
		return
	var btn = TextureButton.new()
	btn.custom_minimum_size = Vector2(64, 64)
	btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	btn.ignore_texture_size = true
	if def.icon_path != "" and ResourceLoader.exists(def.icon_path):
		btn.texture_normal = load(def.icon_path)
	if not btn.texture_normal:
		btn.texture_normal = _create_placeholder_texture(Color(0.5, 0.5, 0.8))
	var entry: Dictionary = instance.duplicate(true)
	entry["equipped_slot"] = slot
	btn.tooltip_text = "[Equipped] " + def.display_name
	btn.pressed.connect(_on_item_selected.bind(entry))
	items_container.add_child(btn)
	var eq_label = Label.new()
	eq_label.text = "E"
	eq_label.add_theme_font_size_override("font_size", 12)
	eq_label.add_theme_color_override("font_color", Color(1, 0.85, 0.2))
	btn.add_child(eq_label)
	eq_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 2)

func _create_placeholder_texture(color: Color) -> ImageTexture:
	var img = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(color)
	var tex = ImageTexture.create_from_image(img)
	return tex

func _clear_items() -> void:
	if not items_container:
		print("_clear_items: items_container is null, attempting to find it")
		items_container = _find_node_by_name("ItemsContainer")
		if not items_container:
			items_container = _find_node_by_name("InventoryPanel_ScrollContainer#ItemsContainer")
	if not items_container:
		print("_clear_items: items_container still null, skipping clear")
		return
	for child in items_container.get_children():
		child.queue_free()

func _on_item_selected(instance: Dictionary) -> void:
	_selected_item = instance
	var def = _item_database.get_item(instance.item_id)
	
	if not def:
		return
	
	item_name_label.text = def.display_name
	item_description_label.text = def.description
	item_weight_label.text = "Weight: " + str(def.weight * instance.amount)
	item_value_label.text = "Value: " + str(def.value * instance.amount)
	item_amount_label.text = "Amount: " + str(instance.amount)
	
	use_button.visible = def.is_usable
	use_button.disabled = not def.is_usable
	drop_button.visible = true
	if equip_button:
		var equipped_slot := str(instance.get("equipped_slot", ""))
		equip_button.visible = equipped_slot != "" or ItemDefinition.equipment_slot_name(int(def.equipment_slot)) != ""
		equip_button.text = "Unequip" if equipped_slot != "" else "Equip"
	if comparison_label:
		comparison_label.text = _comparison_for(def)
	
	details_panel.visible = true

func _comparison_for(def) -> String:
	if not _inventory:
		return ""
	var equipped_instance: Dictionary = _inventory.get_equipped_armor() if def is ArmorDefinition else _inventory.get_equipped_weapon()
	if equipped_instance.is_empty():
		return ""
	var equipped_def = _item_database.get_item(str(equipped_instance.get("item_id", ""))) if _item_database else null
	return build_comparison_text(def, equipped_def)

func _on_use_pressed() -> void:
	if not _selected_item or not _item_database:
		return
	
	var def = _item_database.get_item(_selected_item.item_id)
	if not def or not def.is_usable:
		return
	
	# In combat, item use costs AP: route it through the combat action so the
	# turn economy and the inventory stay in sync (it also handles chems).
	var combat = get_node_or_null("/root/CombatSystem")
	if combat and combat.has_method("is_in_combat") and combat.is_in_combat() \
			and combat.current_actor_id() == "player":
		combat.perform_player_action("use_item", "", {"item_id": _selected_item.item_id})
		details_panel.visible = false
		return
	
	# Chems go through the Inventory chem system: it consumes the item, applies
	# the spell/timer and rolls for addiction, so no remove_item() here.
	if _inventory and _inventory.has_method("use_chem") \
			and bool(_inventory.call("is_chem", _selected_item.item_id)):
		_inventory.call("use_chem", _selected_item.item_id)
		details_panel.visible = false
		return
	
	# Apply use effect
	_apply_use_effect(def.use_effect)
	
	# Remove one from inventory
	_inventory.remove_item(_selected_item.item_id, 1)
	details_panel.visible = false

func _apply_use_effect(effect: String) -> void:
	var parts = effect.split(":")
	if parts.size() < 2:
		return
	
	var gm = get_node_or_null("/root/GameManager")
	if not gm:
		return
	
	match parts[0]:
		"heal_hp":
			var amount = parts[1].to_int()
			gm.player_data.hp = min(gm.player_data.hp + amount, gm.player_data.max_hp)
		"reduce_rad":
			var amount = parts[1].to_int()
			var cs = get_node_or_null("/root/CharacterSystem")
			if cs and cs.has_method("heal_radiation"):
				cs.heal_radiation(amount)

func _on_equip_pressed() -> void:
	if not _inventory or _selected_item.is_empty():
		return
	var equipped_slot := str(_selected_item.get("equipped_slot", ""))
	if equipped_slot != "":
		_inventory.unequip_item(equipped_slot)
		details_panel.visible = false
		return
	var def = _item_database.get_item(_selected_item.item_id) if _item_database else null
	if not def:
		return
	var slot := pick_equip_slot(str(def.equipment_slot), _inventory.get_all_equipped())
	if slot == "":
		return
	# Equip exactly one unit: _selected_item may be a stack, and a stack must
	# not move into an equipment slot wholesale.
	var one: Dictionary = _selected_item.duplicate(true)
	one["amount"] = 1
	if _inventory.equip_item(slot, one):
		details_panel.visible = false

## Chooses the equipment slot for an item type. Weapons prefer the primary
## hand, then the secondary; two-handed weapons only fit the primary. Armor goes
## to body/head/eyes in order of preference.
static func pick_equip_slot(equipment_slot: String, equipment: Dictionary) -> String:
	match equipment_slot:
		"WEAPON_PRIMARY", "WEAPON_MELEE":
			if not equipment.get("weapon_primary"):
				return "weapon_primary"
			if not equipment.get("weapon_secondary"):
				return "weapon_secondary"
			return "weapon_primary"
		"WEAPON_TWO_HANDED":
			return "weapon_primary"
		"ARMOR_BODY":
			return "body"
		"ARMOR_HEAD":
			if not equipment.get("head"):
				return "head"
			if not equipment.get("eyes"):
				return "eyes"
			return "head"
	return ""

## Reads a property from an ItemDefinition-like object or a Dictionary.
static func _field(source, key: String, fallback: Variant = null) -> Variant:
	if source is Dictionary:
		return (source as Dictionary).get(key, fallback)
	if source is Object:
		var value: Variant = (source as Object).get(key)
		return fallback if value == null else value
	return fallback

static func _average_damage(source) -> int:
	var low: int = int(_field(source, "damage_min", 0))
	var high: int = int(_field(source, "damage_max", 0))
	return int(round((low + high) / 2.0))

static func _sum_values(source, key: String) -> int:
	var values: Variant = _field(source, key, {})
	var total := 0
	if values is Dictionary:
		for value in (values as Dictionary).values():
			total += int(value)
	return total

## Compact stat comparison shown under the item details: what changes if the
## player equips the selected item instead of the currently equipped one.
## Arguments are ItemDefinition-like objects (or dictionaries with the same
## keys); returns "" when there is nothing to compare.
static func build_comparison_text(selected, equipped) -> String:
	if selected == null or equipped == null:
		return ""
	var selected_id := str(_field(selected, "item_id", ""))
	if selected_id == "" or selected_id == str(_field(equipped, "item_id", "")):
		return ""
	var lines: Array[String] = []
	var selected_damage := _average_damage(selected)
	var equipped_damage := _average_damage(equipped)
	if selected_damage > 0 and equipped_damage > 0 and selected_damage != equipped_damage:
		lines.append("Damage %d → %d (%+d)" % [equipped_damage, selected_damage, selected_damage - equipped_damage])
	var selected_ap := int(_field(selected, "ap_cost", 0))
	var equipped_ap := int(_field(equipped, "ap_cost", 0))
	if selected_ap > 0 and equipped_ap > 0 and selected_ap != equipped_ap:
		lines.append("AP %d → %d" % [equipped_ap, selected_ap])
	var selected_range := float(_field(selected, "range", 0.0))
	var equipped_range := float(_field(equipped, "range", 0.0))
	if selected_range > 0.0 and equipped_range > 0.0 and not is_equal_approx(selected_range, equipped_range):
		lines.append("Range %.1f → %.1f" % [equipped_range, selected_range])
	var selected_dr := _sum_values(selected, "damage_resistance")
	var equipped_dr := _sum_values(equipped, "damage_resistance")
	if selected_dr != equipped_dr:
		lines.append("DR %d%% → %d%% (%+d)" % [equipped_dr, selected_dr, selected_dr - equipped_dr])
	var selected_dt := _sum_values(selected, "damage_threshold")
	var equipped_dt := _sum_values(equipped, "damage_threshold")
	if selected_dt != equipped_dt:
		lines.append("DT %d → %d (%+d)" % [equipped_dt, selected_dt, selected_dt - equipped_dt])
	return "\n".join(lines)

func _on_drop_pressed() -> void:
	if not _selected_item:
		return
	
	# Drop one item at player position
	var player = get_node_or_null("/root/TestMap/Player")
	if player:
		var world_item = _spawn_world_item(_selected_item.item_id, 1, player.global_position)
		_inventory.remove_item(_selected_item.item_id, 1)
		details_panel.visible = false

func _spawn_world_item(item_id: String, amount: int, position: Vector2) -> Node:
	var scene = load("res://scenes/entities/world_item.tscn").instantiate()
	if scene:
		get_tree().root.add_child(scene)
		if scene.has_method("set_item"):
			scene.set_item(item_id, amount)
		scene.global_position = position
	return scene

func _on_close_pressed() -> void:
	panel.visible = false
	details_panel.visible = false
	inventory_closed.emit()

func _update_weight_display() -> void:
	if _inventory and weight_label:
		var current = _inventory.get_total_weight()
		var max_w = _inventory.get_max_weight() if _inventory.has_method("get_max_weight") else _inventory.max_weight
		weight_label.text = "Weight: " + str(current) + " / " + str(max_w)
	
	var gm = get_node_or_null("/root/GameManager")
	if gm and scrip_label:
		scrip_label.text = "Scrip: " + str(gm.player_data.get("scrip", 0))

## Used by the combat HUD: open the inventory for quick item use.
func show_quick_use() -> void:
	if not panel.visible:
		toggle()

func toggle() -> void:
	panel.visible = not panel.visible
	if panel.visible:
		_refresh_inventory()
		var eb = get_node_or_null("/root/EventBus")
		if eb:
			eb.emit("inventory_opened")
	else:
		var eb = get_node_or_null("/root/EventBus")
		if eb:
			eb.emit("inventory_closed")