class_name NPC
extends CharacterBody2D

## NPC with dialogue interaction capabilities.

signal dialogue_requested(dialogue_id: String)

@export var npc_name: String = "NPC"
@export var interaction_radius: float = 80.0
@export var dialogue_id: String = ""
@export var sprite_color: Color = Color(0.8, 0.4, 0.2, 1)
# Character visual type (survivor, npc_friendly, hostile)
@export var character_visual: String = "npc_friendly"
## Seed-controlled appearance variety (issue #7). -1 derives the seed from the world position.
@export var appearance_seed: int = -1

## Subtle tint palette so NPCs read as different people with the same rig family.
const APPEARANCE_TINTS: Array[Color] = [
	Color(1.0, 1.0, 1.0),
	Color(0.92, 0.88, 0.84),
	Color(0.84, 0.90, 0.86),
	Color(0.95, 0.86, 0.80),
	Color(0.82, 0.86, 0.94),
]

var _appearance_tint: Color = Color(1, 1, 1)
var _appearance_scale: float = 1.0
var _appearance_seed_used: int = 0

# --- Merchant / barter ---
@export var is_merchant: bool = false
@export var merchant_id: String = ""
@export var merchant_name: String = ""
@export var merchant_caps: int = 600
@export var merchant_barter_skill: int = 60
## Dialogue-script barter modifier (vanilla opcode 0x814E).
@export var trade_barter_mod: int = 0
## NPC reaction value translated with the vanilla >10/>-10 thresholds.
@export var reaction_value: int = 0
@export var merchant_stock: Array[String] = []
@export var merchant_stock_amounts: Array[int] = []

# --- Combat ---
## Stats used when combat starts with this NPC. The world NPC is a simplified
## actor, so these are plain exported defaults, overridable per instance;
## critter proto data can replace them once it is wired into world NPCs.
@export var combat_hp: int = 20
@export var combat_skill: int = 40
@export var combat_stats: Dictionary = {
	"might": 5, "awareness": 5, "vigor": 5, "presence": 5,
	"intellect": 5, "dexterity": 5, "fortune": 5
}

## Combat weapon (item id) and carried items (item_id -> count). Reloads draw
## from the inventory, and whatever remains is looted when the NPC dies.
@export var combat_weapon_item: String = ""
@export var combat_inventory: Dictionary = {}

@onready var interaction_component = $Interactable
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var interaction_indicator: CanvasItem = $InteractionIndicator

var _game_manager
var _event_bus
var _has_spoken: bool = false

func _ready() -> void:
	print("NPC _ready: name = ", name, " path = ", get_path())
	add_to_group("npcs")
	# Use call_deferred to ensure autoloads are ready
	call_deferred("_init_npc")
	
	# Set up character visuals
	_setup_character_visual()
	_apply_appearance()
	
	if interaction_component:
		print("NPC: found interaction_component = ", interaction_component, " instance_id = ", interaction_component.get_instance_id())
		interaction_component.interaction_radius = interaction_radius
		if is_merchant:
			interaction_component.interaction_name = "Trade with " + get_merchant_display_name()
		else:
			interaction_component.interaction_name = "Talk to " + npc_name
		# Only connect if not already connected
		var connected = interaction_component.is_connected("interaction_started", _on_interaction_started.bind())
		print("NPC: is_connected check = ", connected)
		if not connected:
			interaction_component.interaction_started.connect(_on_interaction_started.bind())
			print("NPC: connected interaction_started signal")
		else:
			print("NPC: interaction_started already connected")
		# Verify connection
		print("NPC: after connect, is_connected = ", interaction_component.is_connected("interaction_started", _on_interaction_started.bind()))
	else:
		print("NPC: NO interaction_component found!")
	
	if interaction_indicator:
		interaction_indicator.visible = false
		interaction_indicator.modulate = Color(1, 1, 0, 1)

func _init_npc() -> void:
	_game_manager = get_node_or_null("/root/GameManager")
	_event_bus = get_node_or_null("/root/EventBus")
	print("NPC: _init_npc called, _game_manager = ", _game_manager, " _event_bus = ", _event_bus)
	if is_merchant:
		register_as_merchant()

func get_merchant_display_name() -> String:
	return merchant_name if merchant_name != "" else npc_name

func register_as_merchant() -> bool:
	## Registers this NPC in TradeSystem. Safe to call repeatedly.
	if not is_merchant:
		return false
	var trade_system = get_node_or_null("/root/TradeSystem")
	if trade_system == null:
		return false
	var id := merchant_id if merchant_id != "" else ("npc_" + name)
	if trade_system.has_merchant(id):
		return true
	return trade_system.register_merchant(
		id,
		get_merchant_display_name(),
		merchant_caps,
		merchant_barter_skill,
		merchant_stock,
		merchant_stock_amounts
	)

func get_trade_id() -> String:
	return merchant_id if merchant_id != "" else ("npc_" + name)

func get_combat_id() -> String:
	return "npc_" + str(name)

## Combatant entry in the CombatSystem participant schema.
func build_combatant() -> Dictionary:
	var stats: Dictionary = combat_stats.duplicate(true)
	var agility := int(stats.get("dexterity", 5))
	var ap := 5 + agility / 2
	var weapon := {}
	var item_db = get_node_or_null("/root/ItemDatabase")
	var gm = _game_manager if _game_manager else get_node_or_null("/root/GameManager")
	if combat_weapon_item != "" and item_db and item_db.has_method("get_item") and gm and gm.has_method("build_combat_weapon"):
		var def = item_db.get_item(combat_weapon_item)
		if def:
			weapon = gm.build_combat_weapon(def)
	return {
		"id": get_combat_id(),
		"name": npc_name,
		"team": "enemy",
		"hp": combat_hp,
		"max_hp": combat_hp,
		"ap": ap,
		"max_ap": ap,
		"stats": stats,
		"skills": {
			"small_guns": combat_skill,
			"melee": combat_skill,
			"unarmed": combat_skill
		},
		"traits": [],
		"weapon": weapon,
		"inventory": combat_inventory.duplicate(true)
	}

func _on_interaction_started(interactor: Node) -> void:
	print("NPC: _on_interaction_started CALLED! dialogue_id = ", dialogue_id, " is_merchant = ", is_merchant)
	# Merchants open the barter UI first; they do not need a dialogue_id.
	if is_merchant:
		register_as_merchant()
		var trade_system = get_node_or_null("/root/TradeSystem")
		if trade_system and trade_system.has_merchant(get_trade_id()):
			var eb_trade = _event_bus if _event_bus else get_node_or_null("/root/EventBus")
			if eb_trade:
				eb_trade.emit("trade_requested", [self])
				_has_spoken = true
				return
	if dialogue_id != "":
		print("NPC: _on_interaction_started, dialogue_id = ", dialogue_id)
		if _event_bus:
			print("NPC: _event_bus = ", _event_bus, " emitting dialogue_started")
			_event_bus.emit("dialogue_started", [dialogue_id])
		else:
			# Fallback: try to get EventBus
			print("NPC: _event_bus is null, trying fallback")
			var eb = get_node_or_null("/root/EventBus")
			if eb:
				print("NPC: fallback EventBus found, emitting")
				eb.emit("dialogue_started", [dialogue_id])
			else:
				print("NPC: fallback EventBus also null!")
		_has_spoken = true

func set_dialogue(dialogue: String) -> void:
	dialogue_id = dialogue

func show_interaction_hint(show: bool) -> void:
	if interaction_indicator:
		interaction_indicator.visible = show

func get_dialogue_id() -> String:
	## Override to provide dynamic dialogue based on quest state
	return dialogue_id

func get_appearance_seed() -> int:
	return _appearance_seed_used

func get_appearance_tint() -> Color:
	return _appearance_tint

func get_appearance_scale() -> float:
	return _appearance_scale

func _resolve_appearance_seed() -> int:
	if appearance_seed >= 0:
		return appearance_seed
	return (int(position.x) * 73856093) ^ (int(position.y) * 19349663)

func _apply_appearance() -> void:
	## Deterministic per seed: same seed always gives the same look.
	_appearance_seed_used = _resolve_appearance_seed()
	var rng := RandomNumberGenerator.new()
	rng.seed = _appearance_seed_used
	_appearance_tint = APPEARANCE_TINTS[rng.randi_range(0, APPEARANCE_TINTS.size() - 1)]
	_appearance_scale = rng.randf_range(0.94, 1.06)
	if animated_sprite:
		animated_sprite.modulate = _appearance_tint
		animated_sprite.scale = Vector2(_appearance_scale, _appearance_scale)

func _setup_character_visual() -> void:
	# Load the SpriteFrames resource for the character type
	var sprite_frames_path = "res://assets/characters/" + character_visual + "_sprite_frames.tres"
	var sprite_frames = load(sprite_frames_path)
	
	if sprite_frames:
		# Create AnimatedSprite2D if not present
		if not animated_sprite:
			animated_sprite = AnimatedSprite2D.new()
			animated_sprite.name = "AnimatedSprite2D"
			add_child(animated_sprite)
			animated_sprite.position = Vector2(0, -32)
			animated_sprite.scale = Vector2(1, 1)
			# Ensure proper Y-sorting
			animated_sprite.z_index = 1
		
		animated_sprite.sprite_frames = sprite_frames
		# Play directional idle animation
		var anim_name = "idle_S"  # Default to South facing
		if animated_sprite.sprite_frames.has_animation(anim_name):
			animated_sprite.play(anim_name)
			animated_sprite.animation = anim_name
		elif animated_sprite.sprite_frames.has_animation("idle"):
			animated_sprite.play("idle")
			animated_sprite.animation = "idle"
		print("NPC: Loaded character visual: ", character_visual)
	else:
		print("NPC: Failed to load sprite frames for: ", character_visual)
		print("Tried path: ", sprite_frames_path)