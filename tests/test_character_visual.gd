extends SceneTree
## Runtime tests for the CharacterVisual paperdoll (issue #7, V1/V2):
## weapon layers for every item in data/weapons.json, 8-direction sync,
## per-item armor outfits, hand anchors and equipment updates.

var _passed := 0
var _failed := 0

const DIRS := ["S", "SW", "W", "NW", "N", "NE", "E", "SE"]

func _initialize() -> void:
	var visual := _make_visual()
	root.add_child(visual)
	# _ready runs on the first frame when the node is added from _initialize.
	await process_frame

	_test_weapon_coverage(visual)
	_test_weapon_directions(visual)
	_test_unarmed(visual)
	_test_armor_items(visual)
	_test_armor_directions(visual)
	_test_helmet_layer_empty(visual)
	_test_hand_anchors(visual)
	_test_update_from_equipment(visual)
	_test_layer_order(visual)

	print("RESULT: %s (%d passed, %d failed)" % ["ALL PASS" if _failed == 0 else "FAIL", _passed, _failed])
	quit(0 if _failed == 0 else 1)

func _make_visual() -> CharacterVisual:
	## Build the paperdoll children up front so @onready references resolve
	## without engine errors (the real scene ships the same node names).
	var visual := CharacterVisual.new()
	var shadow := Sprite2D.new()
	shadow.name = "ShadowSprite"
	shadow.z_index = CharacterVisual.LAYER_SHADOW
	visual.add_child(shadow)
	var layers := {
		"BaseSprite": CharacterVisual.LAYER_BASE_BODY,
		"ArmorBodySprite": CharacterVisual.LAYER_ARMOR_BODY,
		"ArmorHeadSprite": CharacterVisual.LAYER_ARMOR_HEAD,
		"ArmorHandsSprite": CharacterVisual.LAYER_ARMOR_HANDS,
		"ArmorFeetSprite": CharacterVisual.LAYER_ARMOR_FEET,
		"ArmorEyesSprite": CharacterVisual.LAYER_ARMOR_EYES,
		"WeaponSprite": CharacterVisual.LAYER_WEAPON,
	}
	for node_name in layers:
		var sprite := AnimatedSprite2D.new()
		sprite.name = node_name
		sprite.z_index = layers[node_name]
		visual.add_child(sprite)
	return visual

func _check(label: String, condition: bool) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: ", label)

func _weapon_ids() -> Array:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/weapons.json"))
	var ids := []
	for weapon in data.get("weapons", []):
		ids.append(String(weapon.get("item_id", "")))
	return ids

func _test_weapon_coverage(visual) -> void:
	var ids := _weapon_ids()
	_check("weapons.json has 25 weapons", ids.size() == 25)
	var missing := []
	for weapon_id in ids:
		if not visual.WEAPON_SPRITE_PATHS.has(weapon_id):
			missing.append(weapon_id)
		elif not ResourceLoader.exists(visual.WEAPON_SPRITE_PATHS[weapon_id]):
			missing.append(weapon_id + " (resource missing)")
	_check("every weapon has sprite frames: %s" % [missing], missing.is_empty())

func _test_weapon_directions(visual) -> void:
	for weapon_id in _weapon_ids():
		visual.set_weapon(weapon_id)
		var frames = visual.weapon_sprite.sprite_frames
		if frames == null:
			_check("weapon %s loaded" % weapon_id, false)
			continue
		var anims: Array = frames.get_animation_names()
		var directional := 0
		for dir in DIRS:
			if anims.has("idle_" + dir) or anims.has(weapon_id + "_" + dir):
				directional += 1
		_check("weapon %s has 8 directions (%d)" % [weapon_id, directional], directional == 8)
		visual.set_direction("E")
		var expected: String = "idle_E" if anims.has("idle_E") else String(weapon_id) + "_E"
		_check("weapon %s plays %s" % [weapon_id, expected], String(visual.weapon_sprite.animation) == expected)
		visual.set_direction("NW")
		expected = "idle_NW" if anims.has("idle_NW") else weapon_id + "_NW"
		_check("weapon %s plays %s" % [weapon_id, expected], String(visual.weapon_sprite.animation) == expected)

func _test_unarmed(visual) -> void:
	visual.set_weapon("combat_knife")
	visual.set_weapon("")
	_check("unarmed clears frames", visual.weapon_sprite.sprite_frames == null)
	_check("unarmed hides weapon", not visual.weapon_sprite.visible)
	visual.set_weapon("unknown_weapon")
	_check("unknown weapon hides weapon", not visual.weapon_sprite.visible and visual.weapon_sprite.sprite_frames == null)

func _test_armor_items(visual) -> void:
	var ids := []
	for id in CharacterVisual.ARMOR_VISUALS.keys():
		ids.append(id)
	_check("armor visuals map covers a meaningful set (%d)" % ids.size(), ids.size() >= 13)
	for item_id in ids:
		visual.set_armor_item(item_id)
		var entry: Dictionary = CharacterVisual.ARMOR_VISUALS[item_id]
		var frames = visual.armor_body_sprite.sprite_frames
		var ok = frames != null and frames.has_animation(entry["anim"]) and visual.get_armor_animation() == entry["anim"]
		_check("armor %s -> %s" % [item_id, entry["anim"]], ok)
	visual.set_armor_item("")
	_check("no armor clears layer", visual.armor_body_sprite.sprite_frames == null)

func _test_armor_directions(visual) -> void:
	visual.set_armor_item("combat_armor")
	for dir in DIRS:
		visual.set_direction(dir)
		_check("armor frame for %s = %d" % [dir, CharacterVisual.DIR_FRAMES[dir]],
			visual.armor_body_sprite.frame == CharacterVisual.DIR_FRAMES[dir])

func _test_helmet_layer_empty(visual) -> void:
	visual.set_helmet_tier(3)
	_check("helmet layer has no art", visual.armor_head_sprite.sprite_frames == null)

func _test_hand_anchors(visual) -> void:
	visual.set_weapon("combat_knife")
	for dir in DIRS:
		visual.set_direction(dir)
		var expected: Vector2 = visual._weapon_base_position + CharacterVisual.WEAPON_HAND_OFFSETS[dir]
		_check("anchor %s" % dir, visual.weapon_sprite.position == expected)
	_check("E anchor is to the right", CharacterVisual.WEAPON_HAND_OFFSETS["E"].x > 0)
	_check("W anchor is to the left", CharacterVisual.WEAPON_HAND_OFFSETS["W"].x < 0)

func _test_update_from_equipment(visual) -> void:
	visual.update_from_equipment({
		"body": {"item_id": "leather_armor"},
		"weapon_primary": {"item_id": "hunting_rifle"},
	})
	_check("equipment sets armor", visual.get_armor_animation() == "armor_leather_armor")
	_check("equipment sets weapon", visual.current_weapon_id == "hunting_rifle" and visual.weapon_sprite.visible)
	visual.update_from_equipment({})
	_check("empty equipment clears armor", visual.armor_body_sprite.sprite_frames == null)
	_check("empty equipment clears weapon", visual.weapon_sprite.sprite_frames == null and not visual.weapon_sprite.visible)

func _test_layer_order(visual) -> void:
	_check("weapon draws over armor", CharacterVisual.LAYER_WEAPON > CharacterVisual.LAYER_ARMOR_BODY)
	_check("armor body over base", CharacterVisual.LAYER_ARMOR_BODY > CharacterVisual.LAYER_BASE_BODY)
	_check("weapon layer z-index applied", visual.weapon_sprite.z_index == CharacterVisual.LAYER_WEAPON)
