extends SceneTree

## Headless verification that the campaign scene is ACTUALLY PLAYABLE.
## Real assertions only — never tailor checks to force a pass.
## Instantiates scenes/campaign/campaign_root.tscn, lets _ready() build the
## location + player, then verifies visible geometry, a current camera, a
## non-empty starting location, and that travelling reconfigures the scene.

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
	var packed: PackedScene = load(CAMPAIGN_SCENE)
	if packed == null:
		print("FAIL: cannot load campaign scene")
		quit(1)
		return

	var inst := packed.instantiate()
	if inst == null:
		print("FAIL: cannot instantiate campaign scene")
		quit(1)
		return
	get_root().add_child(inst)
	# Let _ready() and deferred signal wiring settle.
	await process_frame
	await process_frame

	var loc := inst.get_node_or_null("CurrentLocation")
	var player := inst.get_node_or_null("Player")
	var wm := inst.get_node_or_null("WorldMap")

	# 1. A real rendered location with Ground + PlayerSpawn.
	_check("CurrentLocation exists", loc != null)
	if loc != null:
		_check("location has Ground ColorRect", loc.get_node_or_null("Ground") != null)
		_check("location has PlayerSpawn", loc.get_node_or_null("PlayerSpawn") != null)
		_check("location built children", loc.get_child_count() > 0, "children=%d" % loc.get_child_count())

	# 2. A real Player with a current camera.
	_check("Player exists", player != null)
	if player != null:
		_check("Player is CharacterBody2D", player is CharacterBody2D)
		var cam := player.get_node_or_null("Camera2D")
		_check("Player has Camera2D", cam != null)
		if cam != null:
			_check("Player camera is current", bool(cam.call("is_current")) if cam.has_method("is_current") else true)
		_check("Player has CharacterVisual", player.get_node_or_null("CharacterVisual") != null)

	# 2b. Mobile interaction button exists and is wired to the player.
	var hud_button := inst.get_node_or_null("HUD/InteractButton")
	_check("HUD/InteractButton exists", hud_button != null)
	if hud_button != null:
		_check("InteractButton starts hidden", not hud_button.visible)
		var wired := false
		for conn in hud_button.pressed.get_connections():
			if conn["callable"] != null and conn["callable"].get_object() == player:
				wired = true
		_check("InteractButton is wired to the player", wired)

	# 2c. Inventory UI is reachable in the campaign.
	var inv_ui := inst.get_node_or_null("InventoryUI")
	var inv_panel: CanvasItem = null
	if inv_ui != null:
		inv_panel = inv_ui.get_node_or_null("InventoryPanel") as CanvasItem
	_check("InventoryUI exists", inv_ui != null)
	_check("Inventory panel starts hidden", inv_panel != null and not inv_panel.visible)
	var inv_button := inst.get_node_or_null("HUD/InventoryButton") as Button
	_check("HUD/InventoryButton exists", inv_button != null)
	if inv_button != null and inv_panel != null:
		inv_button.pressed.emit()
		_check("InventoryButton opens the inventory", inv_panel.visible)
		inv_button.pressed.emit()
		_check("InventoryButton closes the inventory", not inv_panel.visible)

	# 2d. World map travel overlay is reachable in the campaign.
	var wm_panel = inst.get_world_map_panel() if inst.has_method("get_world_map_panel") else null
	_check("WorldMapPanel exists", wm_panel != null)
	var map_button := inst.get_node_or_null("HUD/WorldMapButton") as Button
	_check("HUD/WorldMapButton exists", map_button != null)
	if wm_panel != null and map_button != null:
		_check("WorldMapPanel starts hidden", not wm_panel.visible)
		map_button.pressed.emit()
		_check("WorldMapButton opens the travel overlay", wm_panel.visible)
		_check("travel overlay lists locations", not wm_panel.get_entry_ids().is_empty())
		map_button.pressed.emit()
		_check("WorldMapButton closes the travel overlay", not wm_panel.visible)
		# Exit grids to the world map (MAP destination -2) open the overlay.
		inst._on_map_exit_interacted("", 0, 0, -2)
		_check("world map exit grid opens the travel overlay", wm_panel.visible)
		wm_panel.close()
		# Town map exits (-1) fall back to the same overlay.
		inst._on_map_exit_interacted("", 0, 0, -1)
		_check("town map exit grid opens the travel overlay", wm_panel.visible)
		wm_panel.close()
		_check("travel overlay closed again", not wm_panel.visible)

	# 2e. The HUD shows the current location caption.
	var location_label := inst.get_node_or_null("HUD/LocationLabel") as Label
	_check("HUD/LocationLabel exists", location_label != null)
	_check("LocationLabel has text", location_label != null and not location_label.text.is_empty(),
		"text='%s'" % (location_label.text if location_label != null else ""))

	# 2f. The HUD shows live player stats (HP + level).
	inst.call("_update_stats_label")
	var stats_label := inst.get_node_or_null("HUD/StatsLabel") as Label
	_check("HUD/StatsLabel exists", stats_label != null)
	_check("StatsLabel shows HP", stats_label != null and stats_label.text.contains("HP"),
		"text='%s'" % (stats_label.text if stats_label != null else ""))

	# 3. Initial location populated.
	_check("WorldMap exists", wm != null)
	var start_id := ""
	if wm != null and wm.has_method("get_current_id"):
		start_id = str(wm.call("get_current_id"))
	_check("initial location set", not start_id.is_empty(), "start_id='%s'" % start_id)

	# 4. Travelling to a neighbour changes location and reconfigures the scene.
	if wm != null and wm.has_method("get_exits") and loc != null and loc.has_method("interact_exit"):
		var exits: Array = wm.call("get_exits", start_id)
		if exits.is_empty():
			print("  FAIL: starting location has no exits to travel to")
			_failures += 1
		else:
			var target := str(exits[0])
			loc.call("interact_exit", target)
			await process_frame
			var new_id := str(wm.call("get_current_id"))
			_check("travel changed location id", new_id == target, "new_id='%s' target='%s'" % [new_id, target])
			_check("location reconfigured (has Ground)", loc.get_node_or_null("Ground") != null)
			_check("location still non-empty", loc.get_child_count() > 0)

	inst.queue_free()
	print("PLAYABLE_SCENE_CHECK=%d FAILURES=%d" % [_checks, _failures])
	if _failures == 0:
		print("RESULT: ALL PASS")
	else:
		print("RESULT: FAIL")
	quit(0 if _failures == 0 else 1)
