extends SceneTree

## Campaign position persistence: the location, map, elevation and player
## coordinates are written to GameManager.world_state and restored when the
## campaign is re-entered (i.e. after loading a save), instead of always
## dropping the player on the starting map.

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
	gm.call("set_world_state", "campaign_position", {})
	var inst := _spawn_campaign()
	await process_frame
	await process_frame
	_check("campaign instantiated", inst != null)
	var loc: Dictionary = inst.get("_current_location_data")
	var loc_id := str(loc.get("id", ""))
	var map_stem := str(inst.get("_current_map_stem"))
	var player: Node = inst.get("player")
	_check("initial location has an id", not loc_id.is_empty(), "id='%s'" % loc_id)
	_check("player exists", player != null)
	# Use the player's real standing position: an arbitrary point may overlap a
	# wall and be pushed out by physics on the next frame.
	var standing: Vector2 = player.global_position
	inst.call("_persist_campaign_position")
	var saved: Variant = gm.call("get_world_state", "campaign_position", {})
	_check("position written to world_state",
		saved is Dictionary and saved.get("location", "") == loc_id, str(saved))
	_check("player coordinates saved",
		saved is Dictionary and saved.get("player", []) == [standing.x, standing.y],
		str(saved.get("player", []) if saved is Dictionary else null))
	# Seed elevation so the restore path is exercised even on mapless locations.
	var seeded: Dictionary = (saved as Dictionary).duplicate(true)
	seeded["elevation"] = 1
	gm.call("set_world_state", "campaign_position", seeded)
	# Simulate a save/load: the world_state survives, the scene is re-created.
	var data: Dictionary = gm.get_save_data()
	gm.load_save_data(data)
	inst.queue_free()
	await process_frame
	var inst2 := _spawn_campaign()
	await process_frame
	await process_frame
	var player2: Node = inst2.get("player")
	_check("restored location id", str(inst2.get("_current_location_data").get("id", "")) == loc_id)
	_check("restored map stem", str(inst2.get("_current_map_stem")) == map_stem,
		"map='%s' expected='%s'" % [str(inst2.get("_current_map_stem")), map_stem])
	_check("restored elevation", int(inst2.get("_current_elevation")) == 1,
		"elevation=%d" % int(inst2.get("_current_elevation")))
	_check("restored player position",
		player2 != null and player2.global_position.distance_to(standing) < 1.0,
		"pos=%s expected=%s" % [
			str(player2.global_position) if player2 != null else "no player", str(standing)])
	inst2.queue_free()
	await process_frame
	gm.call("set_world_state", "campaign_position", {})
	print("POSITION_RESTORE_CHECK=%d FAILURES=%d" % [_checks, _failures])
	if _failures == 0:
		print("RESULT: ALL PASS")
	else:
		print("RESULT: FAIL")
	quit(0 if _failures == 0 else 1)
