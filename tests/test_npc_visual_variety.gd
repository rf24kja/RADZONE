extends SceneTree

## Issue #7: seed-controlled NPC appearance variety with the existing rig family.

var _passed := 0
var _failed := 0

func _initialize() -> void:
	var npc_scene: PackedScene = load("res://scenes/entities/npc.tscn")
	_check("npc scene loads", npc_scene != null)
	if npc_scene == null:
		quit(1)
		return

	var signatures: Array = []
	var tints: Array = []
	for i in range(10):
		var npc = npc_scene.instantiate()
		npc.appearance_seed = i
		root.add_child(npc)
	await process_frame

	var npcs: Array = []
	for child in root.get_children():
		if child is NPC:
			npcs.append(child)
	_check("10 NPCs spawned", npcs.size() == 10)
	for npc in npcs:
		var tone: Color = npc.get_appearance_tint()
		var scl: float = npc.get_appearance_scale()
		tints.append(tone)
		signatures.append("%s|%.4f" % [tone.to_html(false), scl])
		_check("npc %d sprite frames loaded" % npc.appearance_seed,
			npc.animated_sprite != null and npc.animated_sprite.sprite_frames != null)
		_check("npc %d scale in range" % npc.appearance_seed, scl >= 0.94 and scl <= 1.06)
		_check("npc %d sprite modulate applied" % npc.appearance_seed,
			npc.animated_sprite.modulate == tone)

	var distinct_tints := {}
	for t in tints:
		distinct_tints[t.to_html(false)] = true
	_check("at least 3 distinct tints among 10 NPCs (got %d)" % distinct_tints.size(), distinct_tints.size() >= 3)

	var distinct_signatures := {}
	for s in signatures:
		distinct_signatures[s] = true
	_check("at least 8 distinct appearance signatures (got %d)" % distinct_signatures.size(), distinct_signatures.size() >= 8)

	# Determinism: same seed -> same look.
	var repeat_a = npc_scene.instantiate()
	repeat_a.appearance_seed = 3
	root.add_child(repeat_a)
	var repeat_b = npc_scene.instantiate()
	repeat_b.appearance_seed = 3
	root.add_child(repeat_b)
	await process_frame
	_check("same seed gives same tint", repeat_a.get_appearance_tint() == repeat_b.get_appearance_tint())
	_check("same seed gives same scale", is_equal_approx(repeat_a.get_appearance_scale(), repeat_b.get_appearance_scale()))

	# Position-derived seed when appearance_seed is -1.
	var auto_a = npc_scene.instantiate()
	auto_a.position = Vector2(120, 40)
	root.add_child(auto_a)
	var auto_b = npc_scene.instantiate()
	auto_b.position = Vector2(120, 40)
	root.add_child(auto_b)
	await process_frame
	_check("position-derived seed is deterministic",
		auto_a.get_appearance_seed() == auto_b.get_appearance_seed()
		and auto_a.get_appearance_tint() == auto_b.get_appearance_tint())

	print("RESULT: %s (%d passed, %d failed)" % ["ALL PASS" if _failed == 0 else "FAIL", _passed, _failed])
	quit(0 if _failed == 0 else 1)

func _check(label: String, ok: bool) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		print("FAIL: ", label)
