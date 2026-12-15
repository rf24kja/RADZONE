extends SceneTree

## Stress test: every location of the world map with a MAP is populated once
## through the campaign's own spawn path (_populate_location_content), so a
## broken map, proto or item message crashes here instead of in gameplay.
## Travel encounters and autosaves are bypassed on purpose: this walks the
## content pipeline, not the world map graph.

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
	var gm := get_root().get_node_or_null("GameManager")
	if gm == null:
		print("FAIL: GameManager autoload missing")
		quit(1)
		return
	var packed: PackedScene = load(CAMPAIGN_SCENE)
	if packed == null:
		print("FAIL: campaign scene missing")
		quit(1)
		return
	var inst: Node = packed.instantiate()
	get_root().add_child(inst)
	await process_frame
	await process_frame
	var wm: Node = inst.get("world_map")
	var location: Node = inst.get("current_location")
	if wm == null or location == null:
		print("FAIL: world map or location missing")
		quit(1)
		return
	var ids: Array = wm.call("get_all_ids")
	var with_map := 0
	var mapless := 0
	var total_npcs := 0
	var total_items := 0
	var errors: Array = []
	for raw_id in ids:
		var id := str(raw_id)
		var loc_data: Dictionary = wm.call("get_location", id)
		if loc_data.is_empty():
			errors.append(id + ": no data")
			continue
		var stem := str(inst.call("_first_map_stem", loc_data))
		var old_content: Node = location.get_node_or_null("MapContent")
		if old_content != null:
			old_content.free()
		if stem.is_empty():
			mapless += 1
			continue
		inst.set("_current_location_data", loc_data)
		inst.set("_current_map_stem", stem)
		inst.set("_current_elevation", int(inst.call("_entering_elevation", stem)))
		inst.call("_populate_location_content", loc_data)
		await process_frame
		with_map += 1
		var content: Node = location.get_node_or_null("MapContent")
		if content == null:
			errors.append(id + ": no MapContent")
			continue
		var npcs := 0
		var items := 0
		for child in content.get_children():
			if child is NPC:
				npcs += 1
			elif child is WorldItem:
				items += 1
		total_npcs += npcs
		total_items += items
		print("  %s: map=%s npcs=%d items=%d" % [id, stem, npcs, items])
	var old_final: Node = location.get_node_or_null("MapContent")
	if old_final != null:
		old_final.free()
	gm.call("set_world_state", "campaign_position", {})
	_check("every location populated without errors", errors.is_empty(), str(errors))
	_check("locations with a map", with_map > 0,
		"with_map=%d mapless=%d" % [with_map, mapless])
	_check("critters spawned", total_npcs > 0, "npcs=%d" % total_npcs)
	_check("items spawned", total_items > 0, "items=%d" % total_items)
	print("STRESS_TOTAL: locations=%d with_map=%d mapless=%d npcs=%d items=%d" % [
		ids.size(), with_map, mapless, total_npcs, total_items])
	print("RESULT: ALL PASS" if _failures == 0 else "RESULT: FAIL")
	quit(0 if _failures == 0 else 1)
