extends SceneTree

## MAP entity consumption state: looted items are remembered per map and the
## state survives a GameManager save/load round-trip, so re-entering a
## location never respawns (duplicates) already taken items.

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


func _spawn_campaign() -> Node:
	var packed: PackedScene = load(CAMPAIGN_SCENE)
	if packed == null:
		return null
	var inst := packed.instantiate()
	get_root().add_child(inst)
	return inst


func _run() -> void:
	var gm := get_root().get_node_or_null("GameManager")
	if gm == null:
		print("FAIL: GameManager autoload missing")
		quit(1)
		return
	gm.call("set_world_state", "campaign_map_state", {"denbus1": {"looted": {"42": true}}})
	var inst := _spawn_campaign()
	await process_frame
	await process_frame
	_check("campaign instantiated", inst != null)
	_check("state restored from world_state", inst.get_map_state().has("denbus1"))
	_check("looted object is consumed", inst._is_consumed("denbus1", 42))
	_check("other object is not consumed", not inst._is_consumed("denbus1", 43))
	_check("other map is not consumed", not inst._is_consumed("denbus2", 42))
	inst._mark_consumed("denbus2", 7)
	_check("marking remembers the object", inst._is_consumed("denbus2", 7))
	var stored: Variant = gm.call("get_world_state", "campaign_map_state", {})
	var stored_ok: bool = stored is Dictionary and (stored as Dictionary).get("denbus2", {}).get("looted", {}).has("7")
	_check("state written to world_state", stored_ok)
	# Save/load round-trip through the real save data of GameManager.
	var data: Dictionary = gm.get_save_data()
	gm.load_save_data(data)
	inst.queue_free()
	await process_frame
	var inst2 := _spawn_campaign()
	await process_frame
	await process_frame
	_check("campaign re-instantiated after load",
		inst2 != null and inst2._is_consumed("denbus1", 42) and inst2._is_consumed("denbus2", 7))
	inst2.queue_free()
	await process_frame
	gm.call("set_world_state", "campaign_map_state", {})
	print("MAP_STATE_CHECK=%d FAILURES=%d" % [_checks, _failures])
	if _failures == 0:
		print("RESULT: ALL PASS")
	else:
		print("RESULT: FAIL")
	quit(0 if _failures == 0 else 1)
