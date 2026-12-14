class_name Player
extends CharacterBody2D

## Player character with isometric movement, touch input, and paperdoll equipment visualization.

@export var move_speed: float = 300.0

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var character_visual: CharacterVisual = $CharacterVisual

var target_position: Vector2 = Vector2.ZERO
var is_moving: bool = false
var move_path: Array[Vector2] = []
var path_index: int = 0
var navigation_agent: NavigationAgent2D = NavigationAgent2D.new()

# Mobile touch controls (additive: joystick vector has priority over tap-to-move)
var _joystick_vector: Vector2 = Vector2.ZERO
var _mobile_controls = null
var _camera: Camera2D = null
var _camera_base_zoom: Vector2 = Vector2(1.0, 1.0)

## World attack: how close an NPC must be for the Attack button to start combat.
const WORLD_ATTACK_RANGE := 100.0
var _world_combat_npc: Node = null

# Character visual type (survivor, npc_friendly, hostile)
@export var character_type: String = "survivor"

# Autoload references (set in _ready)
var _game_manager
var _event_bus
var _interaction_button: Button = null

# Isometric direction vectors (8 directions)
static var ISO_DIRS = {
	"north": Vector2(0, -1),
	"northeast": Vector2(1, -1).normalized(),
	"east": Vector2(1, 0),
	"southeast": Vector2(1, 1).normalized(),
	"south": Vector2(0, 1),
	"southwest": Vector2(-1, 1).normalized(),
	"west": Vector2(-1, 0),
	"northwest": Vector2(-1, -1).normalized()
}

# Animation name mapping for 8-directional isometric
static var ANIM_DIRS = ["S", "SW", "W", "NW", "N", "NE", "E", "SE"]

func _get_eventbus() -> Node:
	if not _event_bus:
		_event_bus = get_node_or_null("/root/EventBus")
	return _event_bus

func _get_gamemanager() -> Node:
	if not _game_manager or not is_instance_valid(_game_manager):
		_game_manager = get_node_or_null("/root/GameManager")
	return _game_manager

func _get_interaction_manager() -> Node:
	return get_node_or_null("/root/InteractionManager")

func _ready() -> void:
	print("Player: _ready() called")
	add_child(navigation_agent)
	navigation_agent.path_desired_distance = 4.0
	target_position = global_position
	
	# Initialize autoload references
	_game_manager = _get_gamemanager()
	_event_bus = _get_eventbus()
	
	# Connect to InteractionManager signals for nearby interactable indication
	var im = _get_interaction_manager()
	if im:
		im.interactable_nearby.connect(_on_interactable_nearby.bind())
		im.interactable_far.connect(_on_interactable_far.bind())
	
	# Find InteractButton in scene (for mobile touch interaction)
	_find_interact_button()
	
	# Wire virtual joystick / action buttons if a MobileControls overlay exists
	_setup_mobile_controls()
	
	# Load player position from GameManager.
	# JSON roundtrips (save/load) turn Vector2 into a String like "(200.0, 200.0)".
	# Accept Vector2, Vector2i, Array [x,y], Dictionary {x,y} or such a String —
	# never assign an unvalidated Variant to global_position (causes a SCRIPT ERROR).
	if _game_manager and _game_manager.player_data.has("position"):
		var pos_variant: Variant = _game_manager.player_data.get("position")
		var restored_pos := _coerce_position(pos_variant)
		if restored_pos != Vector2.ZERO or _is_zero_position(pos_variant):
			global_position = restored_pos
			target_position = global_position
	
	# Set up character visuals
	if character_visual:
		character_visual.character_type = character_type
		# Initial equipment sync
		_sync_equipment_visual()
		_connect_equipment_signals()

## Coerce a saved position (Vector2, Array, Dict, or "(x, y)" String after a
## JSON roundtrip) into a valid Vector2. Returns Vector2.ZERO for junk input.
func _coerce_position(v: Variant) -> Vector2:
	if v is Vector2:
		return v
	if v is Vector2i:
		return Vector2(v)
	if v is Array and (v as Array).size() >= 2:
		return Vector2(float(v[0]), float(v[1]))
	if v is Dictionary:
		var d: Dictionary = v
		return Vector2(float(d.get("x", 0.0)), float(d.get("y", 0.0)))
	if v is String:
		var s := (v as String).strip_edges().trim_prefix("(").trim_suffix(")")
		var parts := s.split(",", false)
		if parts.size() >= 2:
			return Vector2(float(parts[0]), float(parts[1]))
	return Vector2.ZERO


## True when the saved position is genuinely (0,0) rather than corrupt/missing.
func _is_zero_position(v: Variant) -> bool:
	if v is Vector2:
		return (v as Vector2) == Vector2.ZERO
	if v is Vector2i:
		return (v as Vector2i) == Vector2i.ZERO
	if v is Array and (v as Array).size() >= 2:
		return float(v[0]) == 0.0 and float(v[1]) == 0.0
	if v is Dictionary:
		var d: Dictionary = v
		return float(d.get("x", 0.0)) == 0.0 and float(d.get("y", 0.0)) == 0.0
	if v is String:
		var s := (v as String).strip_edges().trim_prefix("(").trim_suffix(")")
		var parts := s.split(",", false)
		if parts.size() >= 2:
			return float(parts[0]) == 0.0 and float(parts[1]) == 0.0
	return false


func _find_interact_button() -> void:
	# Find the InteractButton in the current scene's HUD
	var root = get_tree().get_root()
	if root:
		for i in range(root.get_child_count()):
			var child = root.get_child(i)
			if child.has_node("HUD/InteractButton"):
				_interaction_button = child.get_node("HUD/InteractButton")
				print("Player: Found InteractButton at ", _interaction_button.get_path())
				_interaction_button.pressed.connect(_on_interact_button_pressed.bind())
				break

func _physics_process(delta: float) -> void:
	# Wait for GameManager to be ready
	var gm = _get_gamemanager()
	if not gm:
		return
	
	_handle_movement(delta)
	_update_animation()
	
	# Save position periodically
	if gm.player_data.has("position"):
		gm.player_data.position = global_position

func _handle_movement(delta: float) -> void:
	# Virtual joystick (mobile) drives movement directly and takes priority over
	# the tap-to-move path. When the joystick is released the old logic resumes.
	if _joystick_vector.length() > 0.15 and not _is_ui_focused():
		is_moving = false
		move_path.clear()
		path_index = 0
		velocity = _joystick_vector.normalized() * move_speed
		move_and_slide()
		return
	
	if is_moving and move_path.size() > 0:
		_follow_path(delta)
	else:
		velocity = Vector2.ZERO
	
	move_and_slide()

func _follow_path(delta: float) -> void:
	if path_index >= move_path.size():
		is_moving = false
		move_path.clear()
		path_index = 0
		return
	
	var target = move_path[path_index]
	var direction = (target - global_position).normalized()
	var distance = global_position.distance_to(target)
	
	if distance < 5.0:
		path_index += 1
		if path_index >= move_path.size():
			is_moving = false
			move_path.clear()
			path_index = 0
			return
		target = move_path[path_index]
		direction = (target - global_position).normalized()
	
	velocity = direction * move_speed
	var eb = _get_eventbus()
	if eb:
		eb.emit("player_moved", [global_position])

func _update_animation() -> void:
	if not character_visual:
		return
	
	if velocity.length() > 1.0:
		var angle = velocity.angle()
		var anim_dir = _angle_to_anim_dir(angle)
		character_visual.set_animation("walk", anim_dir)
	elif character_visual:
		character_visual.set_animation("idle", character_visual.get_anim_dir())

func _angle_to_anim_dir(angle: float) -> String:
	# Convert angle to 8-direction animation name
	# Godot: 0 = right (east), PI/2 = down (south)
	var deg = rad_to_deg(angle)
	if deg < 0:
		deg += 360
	
	if deg >= 337.5 or deg < 22.5:
		return "E"
	elif deg < 67.5:
		return "SE"
	elif deg < 112.5:
		return "S"
	elif deg < 157.5:
		return "SW"
	elif deg < 202.5:
		return "W"
	elif deg < 247.5:
		return "NW"
	elif deg < 292.5:
		return "N"
	elif deg < 337.5:
		return "NE"
	return "S"

func move_to(position: Vector2) -> void:
	# Called from touch input or click
	target_position = position
	_request_path(position)

func _request_path(target: Vector2) -> void:
	# Use NavigationAgent2D for pathfinding
	navigation_agent.target_position = target
	# In headless mode, NavigationAgent2D needs time to compute path
	# For immediate movement, use direct path as fallback
	var path = navigation_agent.get_next_path_position()
	# Check if path is valid (not zero and not current position)
	if path != Vector2.ZERO and path.distance_to(global_position) > 1.0:
		# Path is ready - use it
		move_path = [path]
		path_index = 0
		is_moving = true
	else:
		# Direct movement if no navigation mesh or path not ready
		move_path = [target]
		path_index = 0
		is_moving = true
		# Don't call _check_navigation_path for direct movement - it overwrites with current position

func _check_navigation_path() -> void:
	var path = navigation_agent.get_next_path_position()
	if path != Vector2.ZERO:
		move_path = [path]
		path_index = 0
		is_moving = true

func _unhandled_input(event: InputEvent) -> void:
	# Debug: Log ALL unhandled input events
	print("Player._unhandled_input: event = ", event.get_class())
	if event is InputEventKey:
		print("Player._unhandled_input: InputEventKey keycode = ", event.keycode, " pressed = ", event.pressed, " physical_keycode = ", event.physical_keycode, " echo = ", event.echo)
		print("Player._unhandled_input: InputEventKey full = ", event)
	
	# Check if UI wants to handle input
	if _is_ui_focused():
		print("Player._unhandled_input: UI focused, returning early")
		return

	# Android back button / Escape: open (or close) the pause menu instead of
	# letting the OS quit the app.
	if event.is_action_pressed("ui_cancel"):
		_on_mobile_pause()
		get_viewport().set_input_as_handled()
		return
	
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# Left click / tap to move
		var mouse_pos = get_viewport().get_mouse_position()
		var world_pos = get_viewport().get_canvas_transform().affine_inverse() * mouse_pos
		move_to(world_pos)
	elif event is InputEventScreenTouch and event.pressed:
		# Touch input
		var world_pos = get_viewport().get_canvas_transform().affine_inverse() * event.position
		move_to(world_pos)
	elif event.is_pressed():
		print("Player._unhandled_input: InputEventKey with pressed=true, checking keycodes")
		if event.keycode == KEY_ESCAPE:
			_on_mobile_pause()
		elif event.keycode == KEY_I:
			_toggle_inventory()
		elif Input.is_action_pressed("interact"):
			# Use InputMap action for proper cross-platform interaction
			# Maps to KEY_E on desktop, and can be extended for mobile touch interaction
			_attempt_interaction()
		else:
			print("Player._unhandled_input: InputEventKey unhandled keycode = ", event.keycode)

func _is_ui_focused() -> bool:
	# Check if any UI panel is visible and would capture input
	# Check autoload UIs
	var dialogue_ui = get_node_or_null("/root/DialogueUI")
	var inventory_ui = get_node_or_null("/root/InventoryUI")
	var combat_hud = get_node_or_null("/root/CombatHUD")
	
	print("_is_ui_focused: dialogue_ui = ", dialogue_ui, " visible = ", dialogue_ui.visible if dialogue_ui else "N/A")
	print("_is_ui_focused: inventory_ui = ", inventory_ui, " visible = ", inventory_ui.visible if inventory_ui else "N/A")
	print("_is_ui_focused: combat_hud = ", combat_hud, " visible = ", combat_hud.visible if combat_hud else "N/A")
	
	if dialogue_ui and dialogue_ui.visible:
		print("_is_ui_focused: DialogueUI visible, returning true")
		return true
	if inventory_ui and inventory_ui.visible:
		print("_is_ui_focused: InventoryUI visible, returning true")
		return true
	if combat_hud and combat_hud.visible:
		print("_is_ui_focused: CombatHUD visible, returning true")
		return true
	
	# Check instanced UIs in current scene (for headless testing)
	var root = get_tree().get_root()
	if root:
		for i in range(root.get_child_count()):
			var child = root.get_child(i)
			if child.has_node("DialogueUI"):
				var dlg = child.get_node("DialogueUI")
				if dlg is CanvasLayer and dlg.visible:
					print("_is_ui_focused: instanced DialogueUI visible, returning true")
					return true
				# Check children (the actual CanvasLayer inside the packed scene)
				for gc in dlg.get_children():
					if gc is CanvasLayer and gc.visible:
						print("_is_ui_focused: instanced DialogueUI child visible, returning true")
						return true
			if child.has_node("InventoryUI"):
				var inv = child.get_node("InventoryUI")
				if inv is CanvasLayer and inv.visible:
					print("_is_ui_focused: instanced InventoryUI visible, returning true")
					return true
				for gc in inv.get_children():
					if gc is CanvasLayer and gc.visible:
						print("_is_ui_focused: instanced InventoryUI child visible, returning true")
						return true
			if child.has_node("CombatHUD"):
				var ch = child.get_node("CombatHUD")
				if ch is Control and ch.visible:
					print("_is_ui_focused: instanced CombatHUD visible, returning true")
					return true
	
	return false

func _toggle_inventory() -> void:
	var inventory_ui = get_node_or_null("/root/InventoryUI")
	if inventory_ui and inventory_ui.has_method("toggle"):
		inventory_ui.toggle()
		return
	# Campaign scenes keep their InventoryUI as a scene child (no autoload).
	var root = get_tree().get_root()
	if root:
		for i in range(root.get_child_count()):
			var child = root.get_child(i)
			if child.has_node("InventoryUI"):
				var inv = child.get_node("InventoryUI")
				if inv.has_method("toggle"):
					inv.toggle()
					return

func _attempt_interaction() -> void:
	print("Player._attempt_interaction: KEY_E pressed, attempting interaction")
	var interaction_manager = get_node_or_null("/root/InteractionManager")
	if interaction_manager:
		print("Player._attempt_interaction: InteractionManager found, calling attempt_interaction")
		interaction_manager.attempt_interaction()
	else:
		print("Player._attempt_interaction: InteractionManager NOT FOUND at /root/InteractionManager")

func get_special(stat: String) -> int:
	return _game_manager.get_player_stat(stat)

func _sync_equipment_visual() -> void:
	if not character_visual or not _game_manager:
		return
	
	var equipment = _game_manager.get_equipped_items()
	character_visual.update_from_equipment(equipment)

# Called when equipment changes
func _on_equipment_changed() -> void:
	_sync_equipment_visual()

## Keep the paperdoll in sync when items are equipped or unequipped at runtime.
func _connect_equipment_signals() -> void:
	var inventory = get_node_or_null("/root/Inventory")
	if inventory == null:
		return
	if inventory.has_signal("item_equipped") and not inventory.item_equipped.is_connected(_on_equipment_changed):
		inventory.item_equipped.connect(_on_equipment_changed)
	if inventory.has_signal("item_unequipped") and not inventory.item_unequipped.is_connected(_on_equipment_changed):
		inventory.item_unequipped.connect(_on_equipment_changed)

func _on_interactable_nearby(interactable: Node) -> void:
	print("Player._on_interactable_nearby: ", interactable, " is nearby")
	if _interaction_button:
		_interaction_button.visible = true
		var label := "ВЗАИМОДЕЙСТВИЕ"
		if interactable != null and "interaction_name" in interactable:
			var custom := str(interactable.interaction_name)
			if not custom.is_empty():
				label = custom
		_interaction_button.text = label

func _on_interactable_far(interactable: Node) -> void:
	print("Player._on_interactable_far: ", interactable, " is far")
	if _interaction_button:
		_interaction_button.visible = false

func _on_interact_button_pressed() -> void:
	print("Player._on_interact_button_pressed: Interact button pressed!")
	_attempt_interaction()

# ---------------------------------------------------------------- mobile controls

func set_joystick_vector(v: Vector2) -> void:
	_joystick_vector = v.limit_length(1.0)

func get_joystick_vector() -> Vector2:
	return _joystick_vector

func _find_mobile_controls() -> Node:
	var root := get_tree().get_root()
	if root == null:
		return null
	for i in range(root.get_child_count()):
		var found := _search_mobile_controls(root.get_child(i))
		if found != null:
			return found
	return null

func _search_mobile_controls(node: Node) -> Node:
	if node == null or node == self:
		return null
	if node.has_method("set_visible_controls") and node.has_signal("move_vector_changed"):
		return node
	for c in node.get_children():
		var found := _search_mobile_controls(c)
		if found != null:
			return found
	return null

func _setup_mobile_controls() -> void:
	_mobile_controls = _find_mobile_controls()
	if _mobile_controls == null:
		print("Player: no MobileControls node found (keyboard/mouse input only)")
		return
	print("Player: MobileControls found -> ", _mobile_controls.name)
	if _mobile_controls.has_signal("move_vector_changed"):
		_mobile_controls.connect("move_vector_changed", Callable(self, "set_joystick_vector"))
	if _mobile_controls.has_signal("interact_pressed"):
		_mobile_controls.connect("interact_pressed", Callable(self, "_on_mobile_interact"))
	if _mobile_controls.has_signal("inventory_pressed"):
		_mobile_controls.connect("inventory_pressed", Callable(self, "_on_mobile_inventory"))
	if _mobile_controls.has_signal("attack_pressed"):
		_mobile_controls.connect("attack_pressed", Callable(self, "_on_mobile_attack"))
	if _mobile_controls.has_signal("pause_pressed"):
		_mobile_controls.connect("pause_pressed", Callable(self, "_on_mobile_pause"))
	if _mobile_controls.has_signal("map_pressed"):
		_mobile_controls.connect("map_pressed", Callable(self, "_on_mobile_map"))
	if _mobile_controls.has_signal("camera_zoom_changed"):
		_mobile_controls.connect("camera_zoom_changed", Callable(self, "_on_camera_zoom_changed"))
	if _mobile_controls.has_signal("camera_pan_requested"):
		_mobile_controls.connect("camera_pan_requested", Callable(self, "_on_camera_pan_requested"))

func _on_mobile_interact() -> void:
	print("Player: mobile Interact button")
	_attempt_interaction()

func _on_mobile_inventory() -> void:
	print("Player: mobile Inventory button")
	_toggle_inventory()

func _on_mobile_pause() -> void:
	print("Player: mobile Pause button")
	var menu: Node = _ensure_overlay(PAUSE_MENU_SCENE, PAUSE_MENU_NODE_NAME)
	if menu == null:
		return
	if menu.has_method("toggle_menu"):
		menu.call("toggle_menu")
	elif menu is CanvasLayer:
		(menu as CanvasLayer).visible = true

func _on_mobile_attack() -> void:
	print("Player: mobile Attack button")
	var cs = get_node_or_null("/root/CombatSystem")
	if cs == null:
		return
	if cs.has_method("get_combat_state"):
		var st: Dictionary = cs.get_combat_state()
		if not bool(st.get("is_active", false)):
			_try_world_attack()
			return
	if cs.has_method("perform_player_action"):
		cs.perform_player_action("attack")

## Attack button outside combat: start combat with the nearest NPC in range.
func _try_world_attack() -> void:
	var gm = get_node_or_null("/root/GameManager")
	var cs = get_node_or_null("/root/CombatSystem")
	if gm == null or cs == null:
		return
	var nearest: Node = null
	var best_distance := WORLD_ATTACK_RANGE
	for candidate in get_tree().get_nodes_in_group("npcs"):
		if candidate == self or not is_instance_valid(candidate) or not (candidate is Node2D):
			continue
		var distance := global_position.distance_to((candidate as Node2D).global_position)
		if distance <= best_distance:
			best_distance = distance
			nearest = candidate
	if nearest == null or not nearest.has_method("build_combatant"):
		print("Player: no NPC in range to attack")
		return
	_world_combat_npc = nearest
	if not cs.combat_ended.is_connected(_on_world_combat_ended):
		cs.combat_ended.connect(_on_world_combat_ended)
	var data: Dictionary = gm.start_combat([nearest.build_combatant()])
	print("Player: world attack on ", nearest.name, " combat_started=", not data.is_empty())

func _on_world_combat_ended(victor: String, _rewards: Dictionary) -> void:
	var cs = get_node_or_null("/root/CombatSystem")
	if cs and cs.combat_ended.is_connected(_on_world_combat_ended):
		cs.combat_ended.disconnect(_on_world_combat_ended)
	if _world_combat_npc == null or not is_instance_valid(_world_combat_npc):
		return
	if victor == "player":
		print("Player: defeated world NPC ", _world_combat_npc.name)
		_world_combat_npc.queue_free()
	_world_combat_npc = null

func _on_mobile_map() -> void:
	print("Player: mobile Map button")
	var overlay: Node = _ensure_overlay(MAP_OVERLAY_SCENE, MAP_OVERLAY_NODE_NAME)
	if overlay == null:
		return
	if overlay.has_method("open"):
		overlay.call("open")
	elif overlay is CanvasLayer:
		(overlay as CanvasLayer).visible = true

func _setup_camera() -> void:
	if _camera != null:
		return
	_camera = get_node_or_null("Camera2D") as Camera2D
	if _camera != null:
		_camera_base_zoom = _camera.zoom

func _on_camera_zoom_changed(zoom_value: Vector2) -> void:
	_setup_camera()
	if _camera == null:
		return
	_camera.zoom = Vector2(
		clampf(zoom_value.x, 0.5, 2.5),
		clampf(zoom_value.y, 0.5, 2.5)
	)
	print("Player: camera zoom -> ", _camera.zoom)

func _on_camera_pan_requested(delta: Vector2) -> void:
	_setup_camera()
	if _camera == null:
		return
	_camera.offset = (_camera.offset - delta).clamp(Vector2(-240, -180), Vector2(240, 180))

## Returns the overlay node with the given name under the tree root, creating it
## from the scene on first use (guards against duplicate instances).
func _ensure_overlay(scene_path: String, node_name: String) -> Node:
	var tree := get_tree()
	if tree == null or tree.root == null:
		return null
	var existing: Node = tree.root.get_node_or_null(NodePath(node_name))
	if existing != null and is_instance_valid(existing):
		return existing
	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_warning("Player: overlay scene not found: " + scene_path)
		return null
	var overlay := packed.instantiate()
	overlay.name = node_name
	tree.root.add_child(overlay)
	return overlay

const PAUSE_MENU_SCENE := "res://scenes/ui/pause_menu.tscn"
const MAP_OVERLAY_SCENE := "res://scenes/ui/map_overlay.tscn"
const PAUSE_MENU_NODE_NAME := "PauseMenu"
const MAP_OVERLAY_NODE_NAME := "MapOverlay"