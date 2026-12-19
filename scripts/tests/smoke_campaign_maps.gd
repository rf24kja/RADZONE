extends SceneTree

## Smoke check with the real licensed data: enters the campaign, travels to a
## linked location, then configures a town with MAP data (denbus1) and walks
## through an exit grid to verify the whole map-content flow end to end.

const CAMPAIGN_SCENE := "res://scenes/campaign/campaign_root.tscn"


func _init() -> void:
	call_deferred("_run")


func _counts(inst: Node) -> String:
	var content := inst.get_node_or_null("CurrentLocation/MapContent")
	var critters := 0
	var items := 0
	if content != null:
		for child in content.get_children():
			if child.has_method("build_combatant"):
				critters += 1
			elif child.has_method("set_item"):
				items += 1
	var exits := 0
	var map_exits := inst.get_node_or_null("CurrentLocation/MapExits")
	if map_exits != null:
		exits = map_exits.get_child_count()
	var walls := 0
	var wall_root := inst.get_node_or_null("CurrentLocation/MapWalls")
	if wall_root != null:
		walls = wall_root.get_child_count()
	var tiles := "none"
	var tile_sprite := inst.get_node_or_null("CurrentLocation/MapTiles")
	if tile_sprite != null and tile_sprite is Sprite2D and (tile_sprite as Sprite2D).texture != null:
		tiles = "%dx%d" % [(tile_sprite as Sprite2D).texture.get_width(), (tile_sprite as Sprite2D).texture.get_height()]
	return "critters=%d items=%d map_exits=%d walls=%d tiles=%s" % [critters, items, exits, walls, tiles]


func _run() -> void:
	var inst := (load(CAMPAIGN_SCENE) as PackedScene).instantiate()
	get_root().add_child(inst)
	await process_frame
	await process_frame
	print("SMOKE start '%s' %s" % [str(inst.get_node("WorldMap").call("get_current_id")), _counts(inst)])

	var traveled: bool = inst.call("travel_to", "ardead")
	await process_frame
	await process_frame
	print("SMOKE travel crossroads->ardead ok=%s now='%s'" % [
		str(traveled), str(inst.get_node("WorldMap").call("get_current_id"))])

	var den_loc := {}
	for loc in (inst.get("_locations") as Array):
		if "denbus1" in ((loc as Dictionary).get("maps", []) as Array):
			den_loc = loc
			break
	if den_loc.is_empty():
		print("SMOKE FAIL: no location with denbus1")
		quit(1)
		return
	inst.set("_current_location_data", den_loc)
	inst.set("_current_map_stem", "denbus1")
	inst.call("_populate_location_content", den_loc)
	await process_frame
	await process_frame
	print("SMOKE denbus1 %s" % _counts(inst))
	var mc = inst.get("_map_content")
	if mc != null:
		print("SMOKE map_content critters=%d items=%d npc_scene=%s" % [
			(mc.call("collect_critters", den_loc, 12) as Array).size(),
			(mc.call("collect_items", den_loc, 20) as Array).size(),
			str(load("res://scenes/entities/npc.tscn") != null)])

	var scene := inst.get_node_or_null("CurrentLocation")
	var destinations: Array = scene.call("get_map_exit_destinations") if scene != null else []
	print("SMOKE exit destinations %s" % str(destinations))
	if not destinations.is_empty():
		var before := str(inst.get("_current_map_stem"))
		scene.call("interact_map_exit", 0)
		await process_frame
		await process_frame
		print("SMOKE after exit stem '%s'->'%s' %s" % [
			before, str(inst.get("_current_map_stem")), _counts(inst)])
	inst.queue_free()
	await process_frame
	quit(0)
