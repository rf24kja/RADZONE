extends Node2D
class_name CharacterVisual

## Paperdoll system for character equipment visualization.
# Handles layering of base character, armor tiers, and weapon sprites.

@export var character_type: String = "survivor"  # survivor, npc_friendly, hostile
@export var base_scale: float = 1.0

# Sprite layers (z-index order from back to front)
const LAYER_SHADOW = -10
const LAYER_BASE_BODY = 0
const LAYER_ARMOR_BODY = 10
const LAYER_ARMOR_HEAD = 15
const LAYER_ARMOR_HANDS = 20
const LAYER_ARMOR_FEET = 25
const LAYER_ARMOR_EYES = 30
const LAYER_WEAPON = 40
const LAYER_EFFECTS = 50

# Armor tier to asset mapping. Each tier atlas stores one baked outfit
# animation per painted design ("armor_<name>"), 8 frames ordered S, SW, W,
# NW, N, NE, E, SE (see DIR_FRAMES).
var ARMOR_TIER_PATHS = {
	1: "res://assets/characters/armor_tier_1_clothing/armor_tier_1_clothing_sprite_frames.tres",
	2: "res://assets/characters/armor_tier_2_light_metal/armor_tier_2_light_metal_sprite_frames.tres",
	3: "res://assets/characters/armor_tier_3_heavy_metal/armor_tier_3_heavy_metal_sprite_frames.tres",
	4: "res://assets/characters/armor_tier_4_advanced/armor_tier_4_advanced_sprite_frames.tres",
}

# Direction name -> frame index inside the per-item armor animations.
const DIR_FRAMES := {
	"S": 0, "SW": 1, "W": 2, "NW": 3, "N": 4, "NE": 5, "E": 6, "SE": 7,
}

# Hand socket offsets (pixels) per facing, added on top of the weapon layer's
# scene position. Weapon frames are 128x128 with the art centered and the grip
# at the bottom of the alpha bounds, so centering the frame on the socket puts
# the grip in the hand. Values are a first pass and still need visual approval.
const WEAPON_HAND_OFFSETS := {
	"S": Vector2(0, 8), "SW": Vector2(-8, 6), "W": Vector2(-12, 4),
	"NW": Vector2(-8, 2), "N": Vector2(0, 0), "NE": Vector2(8, 2),
	"E": Vector2(12, 4), "SE": Vector2(8, 6),
}

# item_id -> {"tier", "anim"} for body armor. Only the outfits that were
# actually painted exist in the atlases; items without their own design reuse
# the closest painted outfit (documented per entry) rather than inventing art.
const ARMOR_VISUALS := {
	"bunker_jumpsuit": {"tier": 1, "anim": "armor_bunker_suit"},
	"leather_vest": {"tier": 1, "anim": "armor_leather_jacket"},
	"leather_armor": {"tier": 1, "anim": "armor_leather_armor"},
	"raider_leather": {"tier": 1, "anim": "armor_leather_jacket"},
	"hazmat_suit": {"tier": 1, "anim": "armor_bunker_suit"},
	"metal_armor": {"tier": 2, "anim": "armor_metal_armor"},
	"combat_armor": {"tier": 2, "anim": "armor_combat_armor"},
	"tactical_vest": {"tier": 2, "anim": "armor_combat_armor"},
	"recon_armor": {"tier": 2, "anim": "armor_combat_armor"},
	"iron_order_armor": {"tier": 3, "anim": "armor_tesla_armor"},
	"power_armor_mk1": {"tier": 3, "anim": "armor_power_armor"},
	"power_armor_mk2": {"tier": 4, "anim": "armor_advanced_power_armor"},
	"directive_armor": {"tier": 4, "anim": "armor_directive_power_armor"},
}

# item_id -> SpriteFrames. Covers every weapon in data/weapons.json that has
# painted frames. Animation names are "idle_<DIR>" for most weapons and
# "<weapon_id>_<DIR>" for the pistol candidates.
var WEAPON_SPRITE_PATHS = {
	"scrap_knife": "res://assets/weapons/scrap_knife/scrap_knife_sprite_frames.tres",
	"pipe_wrench": "res://assets/weapons/pipe_wrench/pipe_wrench_sprite_frames.tres",
	"machete": "res://assets/weapons/machete/machete_sprite_frames.tres",
	"combat_knife": "res://assets/weapons/combat_knife/combat_knife_sprite_frames.tres",
	"vibro_blade": "res://assets/weapons/vibro_blade/vibro_blade_sprite_frames.tres",
	"scrap_pistol": "res://assets/weapons/scrap_pistol/scrap_pistol_sprite_frames.tres",
	"38_revolver": "res://assets/weapons/38_revolver/38_revolver_sprite_frames.tres",
	"9mm_auto": "res://assets/weapons/9mm_auto/9mm_auto_sprite_frames.tres",
	"44_magnum": "res://assets/weapons/44_magnum/44_magnum_sprite_frames.tres",
	"10mm_tactical": "res://assets/weapons/10mm_tactical/10mm_tactical_sprite_frames.tres",
	"pipe_smg": "res://assets/weapons/pipe_smg/pipe_smg_sprite_frames.tres",
	"9mm_smg": "res://assets/weapons/9mm_smg/9mm_smg_sprite_frames.tres",
	"10mm_smg": "res://assets/weapons/10mm_smg/10mm_smg_sprite_frames.tres",
	"sawed_off": "res://assets/weapons/sawed_off/sawed_off_sprite_frames.tres",
	"pump_shotgun": "res://assets/weapons/pump_shotgun/pump_shotgun_sprite_frames.tres",
	"combat_shotgun": "res://assets/weapons/combat_shotgun/combat_shotgun_sprite_frames.tres",
	"hunting_rifle": "res://assets/weapons/hunting_rifle/hunting_rifle_sprite_frames.tres",
	"assault_rifle": "res://assets/weapons/assault_rifle/assault_rifle_sprite_frames.tres",
	"sniper_rifle": "res://assets/weapons/sniper_rifle/sniper_rifle_sprite_frames.tres",
	"light_machine_gun": "res://assets/weapons/light_machine_gun/light_machine_gun_sprite_frames.tres",
	"laser_pistol": "res://assets/weapons/laser_pistol/laser_pistol_sprite_frames.tres",
	"laser_rifle": "res://assets/weapons/laser_rifle/laser_rifle_sprite_frames.tres",
	"plasma_rifle": "res://assets/weapons/plasma_rifle/plasma_rifle_sprite_frames.tres",
	"gauss_rifle": "res://assets/weapons/gauss_rifle/gauss_rifle_sprite_frames.tres",
	"production_pistol_rev2": "res://assets/weapons/production_pistol_candidate_rev2/production_pistol_rev2_sprite_frames.tres",
	"production_pistol": "res://assets/weapons/production_pistol_candidate/production_pistol_sprite_frames.tres",
}

# Equipment state
var current_armor_tier: int = 0
var current_helmet_tier: int = 0
var current_weapon_id: String = ""
var _armor_anim: String = ""
var _weapon_base_position: Vector2 = Vector2.ZERO

# Node references
@onready var shadow_sprite: Sprite2D = $ShadowSprite
@onready var base_sprite: AnimatedSprite2D = $BaseSprite
@onready var armor_body_sprite: AnimatedSprite2D = $ArmorBodySprite
@onready var armor_head_sprite: AnimatedSprite2D = $ArmorHeadSprite
@onready var armor_hands_sprite: AnimatedSprite2D = $ArmorHandsSprite
@onready var armor_feet_sprite: AnimatedSprite2D = $ArmorFeetSprite
@onready var armor_eyes_sprite: AnimatedSprite2D = $ArmorEyesSprite
@onready var weapon_sprite: AnimatedSprite2D = $WeaponSprite

var _anim_dir: String = "S"
var _current_anim: String = "idle"

func _ready() -> void:
	print("CharacterVisual: _ready() called")
	_setup_nodes()
	if weapon_sprite:
		_weapon_base_position = weapon_sprite.position
	_load_base_character()

func _setup_nodes() -> void:
	# Create nodes if they don't exist (for headless/testing)
	if not shadow_sprite:
		shadow_sprite = Sprite2D.new()
		shadow_sprite.name = "ShadowSprite"
		shadow_sprite.z_index = LAYER_SHADOW
		shadow_sprite.modulate = Color(0, 0, 0, 0.3)
		shadow_sprite.scale = Vector2(1.2, 0.3)
		add_child(shadow_sprite)
	
	if not base_sprite:
		base_sprite = AnimatedSprite2D.new()
		base_sprite.name = "BaseSprite"
		base_sprite.z_index = LAYER_BASE_BODY
		add_child(base_sprite)
	
	if not armor_body_sprite:
		armor_body_sprite = AnimatedSprite2D.new()
		armor_body_sprite.name = "ArmorBodySprite"
		armor_body_sprite.z_index = LAYER_ARMOR_BODY
		add_child(armor_body_sprite)
	
	if not armor_head_sprite:
		armor_head_sprite = AnimatedSprite2D.new()
		armor_head_sprite.name = "ArmorHeadSprite"
		armor_head_sprite.z_index = LAYER_ARMOR_HEAD
		add_child(armor_head_sprite)
	
	if not armor_hands_sprite:
		armor_hands_sprite = AnimatedSprite2D.new()
		armor_hands_sprite.name = "ArmorHandsSprite"
		armor_hands_sprite.z_index = LAYER_ARMOR_HANDS
		add_child(armor_hands_sprite)
	
	if not armor_feet_sprite:
		armor_feet_sprite = AnimatedSprite2D.new()
		armor_feet_sprite.name = "ArmorFeetSprite"
		armor_feet_sprite.z_index = LAYER_ARMOR_FEET
		add_child(armor_feet_sprite)
	
	if not armor_eyes_sprite:
		armor_eyes_sprite = AnimatedSprite2D.new()
		armor_eyes_sprite.name = "ArmorEyesSprite"
		armor_eyes_sprite.z_index = LAYER_ARMOR_EYES
		add_child(armor_eyes_sprite)
	
	if not weapon_sprite:
		weapon_sprite = AnimatedSprite2D.new()
		weapon_sprite.name = "WeaponSprite"
		weapon_sprite.z_index = LAYER_WEAPON
		add_child(weapon_sprite)

func _load_base_character() -> void:
	print("CharacterVisual: _load_base_character() called")
	var sprite_frames_path = "res://assets/characters/" + character_type + "_sprite_frames.tres"
	print("CharacterVisual: Loading from path: ", sprite_frames_path)
	var sprite_frames = load(sprite_frames_path)
	print("CharacterVisual: load() result: ", sprite_frames)
	
	if sprite_frames:
		print("CharacterVisual: SpriteFrames loaded successfully, has ", sprite_frames.get_animation_names().size(), " animations")
		print("CharacterVisual: Animation list: ", sprite_frames.get_animation_names())
		base_sprite.sprite_frames = sprite_frames
		# Play directional idle animation
		var anim_name = "idle_" + _anim_dir
		print("CharacterVisual: Trying to play animation: ", anim_name)
		if base_sprite.sprite_frames.has_animation(anim_name):
			base_sprite.play(anim_name)
			base_sprite.animation = anim_name
			print("CharacterVisual: Playing animation: ", anim_name)
		elif base_sprite.sprite_frames.has_animation("idle"):
			base_sprite.play("idle")
			base_sprite.animation = "idle"
			print("CharacterVisual: Playing fallback idle animation")
		# Sync shadow - get current frame texture from animated sprite
		if shadow_sprite and base_sprite.sprite_frames and base_sprite.animation != "":
			var frame_texture = base_sprite.sprite_frames.get_frame_texture(base_sprite.animation, base_sprite.frame)
			if frame_texture:
				shadow_sprite.texture = frame_texture
				print("CharacterVisual: Shadow texture set")
	else:
		print("CharacterVisual: Failed to load base character: ", character_type)
		print("Tried path: ", sprite_frames_path)

func set_character_type(p_type: String) -> void:
	character_type = p_type
	_load_base_character()
	# Reload armor if equipped
	if current_armor_tier > 0:
		set_armor_tier(current_armor_tier)
	if current_helmet_tier > 0:
		set_helmet_tier(current_helmet_tier)

func set_armor_item(p_item_id: String) -> void:
	## Show the painted outfit for an armor item. Empty/unknown ids clear the layer.
	var entry = ARMOR_VISUALS.get(p_item_id)
	if entry == null:
		_armor_anim = ""
		set_armor_tier(0)
		return
	current_armor_tier = clamp(int(entry["tier"]), 0, 4)
	_armor_anim = String(entry["anim"])
	var path = ARMOR_TIER_PATHS.get(current_armor_tier)
	if path:
		var sprite_frames = load(path)
		if sprite_frames:
			armor_body_sprite.sprite_frames = sprite_frames
			_sync_armor_frame()
		else:
			print("CharacterVisual: Failed to load armor tier ", current_armor_tier, " from ", path)

func set_armor_tier(p_tier: int) -> void:
	current_armor_tier = clamp(p_tier, 0, 4)

	if current_armor_tier == 0:
		armor_body_sprite.sprite_frames = null
		armor_body_sprite.stop()
		return

	var path = ARMOR_TIER_PATHS.get(current_armor_tier)
	if path:
		var sprite_frames = load(path)
		if sprite_frames:
			armor_body_sprite.sprite_frames = sprite_frames
			if _armor_anim.is_empty() or not sprite_frames.has_animation(_armor_anim):
				_armor_anim = _first_armor_anim(sprite_frames)
			_sync_armor_frame()
		else:
			print("CharacterVisual: Failed to load armor tier ", current_armor_tier, " from ", path)
	else:
		print("CharacterVisual: Unknown armor tier: ", current_armor_tier)

func _first_armor_anim(p_frames: SpriteFrames) -> String:
	for anim_name in p_frames.get_animation_names():
		if String(anim_name).begins_with("armor_"):
			return String(anim_name)
	return ""

func _sync_armor_frame() -> void:
	if not armor_body_sprite or not armor_body_sprite.sprite_frames:
		return
	if _armor_anim.is_empty() or not armor_body_sprite.sprite_frames.has_animation(_armor_anim):
		return
	armor_body_sprite.play(_armor_anim)
	armor_body_sprite.animation = _armor_anim
	armor_body_sprite.frame = DIR_FRAMES.get(_anim_dir, 0)

func set_helmet_tier(p_tier: int) -> void:
	## Helmet layer: the shipped armor atlases contain no helmet animations,
	## so the layer stays empty until approved helmet art exists.
	current_helmet_tier = clamp(p_tier, 0, 4)
	armor_head_sprite.sprite_frames = null
	armor_head_sprite.stop()

func set_weapon(p_weapon_id: String) -> void:
	current_weapon_id = p_weapon_id
	if not weapon_sprite:
		return
	if current_weapon_id.is_empty():
		weapon_sprite.sprite_frames = null
		weapon_sprite.stop()
		weapon_sprite.visible = false
		return
	var sf_path: String = WEAPON_SPRITE_PATHS.get(current_weapon_id, "")
	if sf_path.is_empty():
		weapon_sprite.sprite_frames = null
		weapon_sprite.visible = false
		return
	var sprite_frames = load(sf_path)
	if sprite_frames is SpriteFrames:
		weapon_sprite.sprite_frames = sprite_frames
		weapon_sprite.centered = true
		weapon_sprite.visible = true
		_sync_weapon_animation()
	else:
		weapon_sprite.sprite_frames = null
		weapon_sprite.visible = false

func _sync_weapon_animation() -> void:
	## Sync weapon animation with the current action and facing direction.
	if not weapon_sprite or not weapon_sprite.sprite_frames:
		return
	var candidates := [
		_current_anim + "_" + _anim_dir,
		"idle_" + _anim_dir,
		current_weapon_id + "_" + _anim_dir,
	]
	for anim_name in candidates:
		if weapon_sprite.sprite_frames.has_animation(anim_name):
			weapon_sprite.play(anim_name)
			weapon_sprite.animation = anim_name
			return
	# No matching animation: keep the last valid one instead of showing nothing.

func _apply_weapon_anchor() -> void:
	if not weapon_sprite:
		return
	weapon_sprite.position = _weapon_base_position + WEAPON_HAND_OFFSETS.get(_anim_dir, Vector2.ZERO)

func set_animation(p_anim: String, p_direction: String = "") -> void:
	_current_anim = p_anim
	if p_direction:
		_anim_dir = p_direction
	
	var anim_name = p_anim
	if p_direction and base_sprite.sprite_frames and base_sprite.sprite_frames.has_animation(p_anim + "_" + p_direction):
		anim_name = p_anim + "_" + p_direction
	
	# Play on all sprites
	for sprite in [base_sprite, armor_body_sprite, armor_head_sprite, armor_hands_sprite, armor_feet_sprite, armor_eyes_sprite]:
		if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation(anim_name):
			sprite.play(anim_name)
			sprite.animation = anim_name
		elif sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation(p_anim):
			sprite.play(p_anim)
			sprite.animation = p_anim
	
	# Sync weapon animation
	_sync_weapon_animation()

func set_direction(p_direction: String) -> void:
	_anim_dir = p_direction
	_update_all_directions()
	_sync_armor_frame()
	_sync_weapon_animation()
	_apply_weapon_anchor()

func _update_all_directions() -> void:
	if not base_sprite.sprite_frames:
		return

	for sprite in [base_sprite, armor_hands_sprite, armor_feet_sprite, armor_eyes_sprite]:
		if sprite and sprite.sprite_frames:
			var anim_name = _current_anim + "_" + _anim_dir
			if sprite.sprite_frames.has_animation(anim_name):
				sprite.play(anim_name)
				sprite.animation = anim_name
				sprite.frame = base_sprite.frame

func update_from_equipment(p_equipment: Dictionary) -> void:
	## Update visual layers from the equipped items dictionary.
	var body_armor = p_equipment.get("body")
	if body_armor:
		set_armor_item(String(body_armor.get("item_id", "")))
	else:
		set_armor_item("")

	# Helmet layer: no approved helmet art exists yet, keep it empty.
	set_helmet_tier(0)

	var weapon = p_equipment.get("weapon_primary")
	if weapon:
		set_weapon(String(weapon.get("item_id", "")))
	else:
		set_weapon("")

func get_anim_dir() -> String:
	return _anim_dir

func get_current_anim() -> String:
	return _current_anim
func get_armor_animation() -> String:
	return _armor_anim

func get_weapon_animation() -> String:
	if weapon_sprite:
		return String(weapon_sprite.animation)
	return ""
