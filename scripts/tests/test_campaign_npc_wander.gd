extends SceneTree

## Idle wandering: MAP town critters mill around their spawn point and stay
## inside their radius. Drives wander_step() directly because headless frames
## run faster than real time (awaiting frames would be flaky timing).

const NPC_SCENE := "res://scenes/entities/npc.tscn"
const CAMPAIGN_SCENE := "res://scenes/campaign/campaign_root.tscn"

var _failures := 0
var _checks := 0


func _init() -> void:
	call_deferred("_run")


func _check(name: String, cond: bool, detail: String = "") -> void:
	_checks += 1
	if cond:
		print("  PASS: " + name)
	else:
		_failures += 1
		print("  FAIL: " + name + ((" -> " + detail) if not detail.is_empty() else ""))


func _run() -> void:
	var packed: PackedScene = load(NPC_SCENE)
	if packed == null:
		print("FAIL: npc scene missing")
		quit(1)
		return
	var npc: Node = packed.instantiate()
	_check("wander disabled by default", npc.wander_enabled == false)
	npc.position = Vector2(500, 400)
	get_root().add_child(npc)
	await process_frame
	npc.wander_enabled = true
	var origin: Vector2 = npc.global_position
	var start: Vector2 = origin
	var max_distance := 0.0
	for i in range(300):
		npc.call("wander_step", 1.0)
		max_distance = maxf(max_distance, npc.global_position.distance_to(origin))
	_check("npc moved", npc.global_position.distance_to(start) > 1.0)
	_check("stays inside wander radius", max_distance <= npc.wander_radius + 2.0,
		"max=%.2f radius=%.2f" % [max_distance, npc.wander_radius])
	_check("position is finite",
		is_finite(npc.global_position.x) and is_finite(npc.global_position.y))
	npc.queue_free()
	await process_frame
	# The campaign enables wandering for MAP critters only.
	var camp_packed: PackedScene = load(CAMPAIGN_SCENE)
	var inst: Node = camp_packed.instantiate()
	get_root().add_child(inst)
	await process_frame
	await process_frame
	var wm: Node = inst.get("world_map")
	var location: Node = inst.get("current_location")
	var found := 0
	var enabled := 0
	for raw in wm.call("get_all_ids"):
		var loc_data: Dictionary = wm.call("get_location", str(raw))
		var stem := str(inst.call("_first_map_stem", loc_data))
		if stem.is_empty():
			continue
		var old_content: Node = location.get_node_or_null("MapContent")
		if old_content != null:
			old_content.free()
		inst.set("_current_location_data", loc_data)
		inst.set("_current_map_stem", stem)
		inst.set("_current_elevation", int(inst.call("_entering_elevation", stem)))
		inst.call("_populate_location_content", loc_data)
		await process_frame
		var content: Node = location.get_node_or_null("MapContent")
		if content == null:
			continue
		for child in content.get_children():
			if child is NPC:
				found += 1
				if child.wander_enabled:
					enabled += 1
		if found > 0:
			break
	_check("campaign spawned NPCs", found > 0, "found=%d" % found)
	_check("campaign NPCs wander", found > 0 and enabled == found,
		"enabled=%d/%d" % [enabled, found])
	var final_content: Node = location.get_node_or_null("MapContent")
	if final_content != null:
		final_content.free()
	var gm := get_root().get_node_or_null("GameManager")
	if gm != null:
		gm.call("set_world_state", "campaign_position", {})
	print("WANDER_CHECK=%d FAILURES=%d" % [_checks, _failures])
	print("RESULT: ALL PASS" if _failures == 0 else "RESULT: FAIL")
	quit(0 if _failures == 0 else 1)
