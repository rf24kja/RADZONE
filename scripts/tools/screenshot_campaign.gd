extends SceneTree
## Renders the campaign scene with a real Fallout 2 map and saves a PNG.
## Run windowed (needs a real renderer):
##   godot --path . --script res://scripts/tools/screenshot_campaign.gd

const OUTPUT_PATH := "res://artifacts/screenshot_campaign_denbus1.png"
const MAP_STEM := "denbus1"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed: PackedScene = load("res://scenes/campaign/campaign_root.tscn")
	if packed == null:
		print("screenshot: cannot load campaign scene")
		quit(1)
		return
	var campaign: Node = packed.instantiate()
	root.add_child(campaign)
	for _i in range(5):
		await process_frame
	var locations: Array = campaign.get("_locations")
	var loc_data: Dictionary = {}
	for entry in locations:
		if entry is Dictionary and (entry.get("maps", []) as Array).has(MAP_STEM):
			loc_data = entry
			break
	if loc_data.is_empty():
		print("screenshot: no location contains map ", MAP_STEM)
		quit(1)
		return
	var location_scene: Node = campaign.get("current_location")
	location_scene.call("configure", loc_data, {})
	campaign.set("_current_location_data", loc_data)
	campaign.set("_current_map_stem", MAP_STEM)
	campaign.set("_current_elevation", 0)
	campaign.call("_populate_location_content", loc_data)
	var player: Node = campaign.get("player")
	if player is Node2D:
		(player as Node2D).global_position = Vector2(640.0, 360.0)
	for _i in range(10):
		await process_frame
	var image: Image = root.get_texture().get_image()
	var err := image.save_png(OUTPUT_PATH)
	print("screenshot saved: ", OUTPUT_PATH, " err=", err, " size=", image.get_size())
	quit(0)
