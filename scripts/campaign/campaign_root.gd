extends Node

## Thin controller attached to scenes/campaign/campaign_root.tscn.
## preload() constants avoid depending on a rebuilt global class cache.
## Wires the campaign layer together, SOFT-loads the mobile controls scene,
## and (critically) renders a REAL playable location with a Player + camera.
## Without this, Start Game produced an empty gray screen on Android.

const MOBILE_CONTROLS_PATH := "res://scenes/ui/mobile_controls.tscn"
const PLAYER_SCRIPT_PATH := "res://scripts/entities/player.gd"
const CHARACTER_VISUAL_PATH := "res://scripts/entities/character_visual.gd"
const NPC_SCENE_PATH := "res://scenes/entities/npc.tscn"
## Encounter critters shown in the world (the combat roster can be larger).
const MAX_ENCOUNTER_NPCS := 6
const ENCOUNTER_RADIUS := 140.0
## Real critters spawned from the location's MAP files (a town map can hold
## dozens; the rest stay available through the world data).
const MAX_LOCATION_CRITTERS := 32
const MAX_LOCATION_ITEMS := 64
const WORLD_ITEM_SCENE_PATH := "res://scenes/entities/world_item.tscn"
const LOCATION_LABEL_NAME := "LocationLabel"
const STATS_LABEL_NAME := "StatsLabel"
const CAMPAIGN_POSITION_KEY := "campaign_position"
const CAMPAIGN_MAP_STATE_KEY := "campaign_map_state"
const CampaignLoader = preload("res://scripts/campaign/campaign_loader.gd")
const CampaignQuests = preload("res://scripts/campaign/campaign_quests.gd")
const CampaignDialogues = preload("res://scripts/campaign/campaign_dialogues.gd")
const LocationScene = preload("res://scripts/campaign/location_scene.gd")
const WorldmapData = preload("res://scripts/campaign/worldmap_data.gd")
const WorldmapEncounters = preload("res://scripts/campaign/worldmap_encounters.gd")
const CritterProtoLoader = preload("res://scripts/campaign/critter_proto_loader.gd")
const MapWorldContent = preload("res://scripts/campaign/map_world_content.gd")
const WorldMapPanelScript = preload("res://scripts/ui/world_map_panel.gd")

@onready var world_map: Node = get_node_or_null("WorldMap")

var loader = CampaignLoader.new()
var quests = CampaignQuests.new()
var dialogues = CampaignDialogues.new()

var last_summary: Dictionary = {}
var current_location: Node = null
var player: Node = null
var _map_content = null
var _locations: Array = []
var _current_location_data: Dictionary = {}
var _current_map_stem: String = ""
## MAP elevation (0..2) the player is on; only content of this floor spawns.
var _current_elevation: int = 0
## Travel overlay (WorldMapPanelScript), created lazily by the HUD setup.
var _world_map_panel: CanvasLayer = null
## Consumed MAP entities per map stem ({"looted": {"<object id>": true}}),
## persisted in GameManager.world_state so re-entering does not respawn them.
var _map_state: Dictionary = {}
var _stats_text: String = ""
## Last campaign position persisted in GameManager.world_state; restored on
## load so a saved game continues where it was left, not at the start map.
var _restore_position: Dictionary = {}
var _position_timer: float = 0.0


func _ready() -> void:
	last_summary = loader.load_all()
	_locations = last_summary.get("locations", [])
	if not bool(last_summary.get("available", false)):
		_show_data_unavailable_error()
	_try_attach_mobile_controls()
	_connect_campaign_hud()
	_load_map_state()
	_load_campaign_position()

	var qm := get_node_or_null("/root/QuestManager")
	var dm := get_node_or_null("/root/DialogueManager")
	var registered_quests: int = quests.register_original_quests(last_summary.get("quests", []), qm)
	var registered_dialogues: int = dialogues.register_original_dialogues(last_summary.get("dialogues", []), dm)
	print("CampaignRoot: source='%s' available=%s quests=%d dialogues=%d" % [
		str(last_summary.get("source", "")), str(last_summary.get("available", false)),
		registered_quests, registered_dialogues,
	])

	if world_map != null and world_map.has_method("build_from_data"):
		world_map.call("build_from_data", last_summary.get("locations", []), last_summary.get("maps", []))

	_enter_initial_location()
	_create_player()


func _show_data_unavailable_error() -> void:
	push_warning("CampaignRoot: campaign data not found — showing data-missing screen.")
	var layer := CanvasLayer.new()
	layer.name = "DataUnavailableOverlay"
	layer.layer = 100
	add_child(layer)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.06, 0.05, 0.04, 0.94)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(backdrop)
	var message := Label.new()
	message.name = "DataUnavailableMessage"
	message.text = "RADZONE DATA NOT FOUND\n\nCampaign content is not installed on this device.\nInstall the data package and restart the game."
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	message.add_theme_font_size_override("font_size", 28)
	layer.add_child(message)


func _enter_initial_location() -> void:
	var initial_id := ""
	if world_map != null and world_map.has_method("get_all_ids"):
		var ids: Array = world_map.call("get_all_ids")
		var saved_id := str(_restore_position.get("location", ""))
		if not saved_id.is_empty() and ids.has(saved_id):
			initial_id = saved_id
		elif not ids.is_empty():
			initial_id = str(ids[0])
	if not initial_id.is_empty() and world_map != null and world_map.has_method("travel_to"):
		world_map.call("travel_to", initial_id)

	var loc_data: Dictionary = {}
	if world_map != null and world_map.has_method("get_location"):
		var fetched: Variant = world_map.call("get_location", initial_id)
		if fetched is Dictionary:
			loc_data = fetched

	# Render a real 2D playable location (an empty dict still yields a valid map).
	current_location = LocationScene.new()
	current_location.name = "CurrentLocation"
	add_child(current_location)
	if current_location.has_method("set_world_map"):
		current_location.call("set_world_map", world_map)
	if current_location.has_method("configure"):
		current_location.call("configure", loc_data, {})
	if current_location.has_signal("exit_interacted") and not current_location.is_connected("exit_interacted", Callable(self, "_on_exit_interacted")):
		current_location.connect("exit_interacted", Callable(self, "_on_exit_interacted"))
	if current_location.has_signal("map_exit_interacted") and not current_location.is_connected("map_exit_interacted", Callable(self, "_on_map_exit_interacted")):
		current_location.connect("map_exit_interacted", Callable(self, "_on_map_exit_interacted"))
	_current_location_data = loc_data
	_current_map_stem = _first_map_stem(loc_data)
	_current_elevation = _entering_elevation(_current_map_stem)
	_apply_restored_map()
	_populate_location_content(loc_data)
	print("CampaignRoot: location='%s' rendered children=%d" % [initial_id, current_location.get_child_count()])


func _on_exit_interacted(to_id: String) -> void:
	travel_to(to_id)


## Travels to `to_id` through the world map graph: reconfigures the current
## location scene, moves the player to its spawn and autosaves.
## Returns false when the move is not allowed.
func travel_to(to_id: String) -> bool:
	if world_map == null or not world_map.has_method("travel_to"):
		return false
	var from_id: String = ""
	if world_map.has_method("get_current_id"):
		from_id = str(world_map.call("get_current_id"))
	if not bool(world_map.call("travel_to", to_id)):
		return false
	var new_id: String = ""
	if world_map.has_method("get_current_id"):
		new_id = str(world_map.call("get_current_id"))
	var loc_data: Dictionary = {}
	if world_map.has_method("get_location"):
		var fetched: Variant = world_map.call("get_location", new_id)
		if fetched is Dictionary:
			loc_data = fetched
	if current_location != null and is_instance_valid(current_location) and current_location.has_method("configure"):
		current_location.call("configure", loc_data, {})
	_current_location_data = loc_data
	_current_map_stem = _first_map_stem(loc_data)
	_current_elevation = _entering_elevation(_current_map_stem)
	_populate_location_content(loc_data)
	if player != null and is_instance_valid(player) and current_location != null:
		player.global_position = _player_spawn_position()
	print("CampaignRoot: travelled to '%s'" % new_id)
	_autosave_after_travel()
	_roll_travel_encounter(from_id, new_id)
	return true

## Rolls a WORLDMAP encounter for the leg just travelled and starts combat
## with the original critter prototypes. Does nothing without worldmap data,
## when combat is already running, or when the leg has no positions.
func _roll_travel_encounter(from_id: String, to_id: String) -> void:
	if from_id.is_empty() or to_id.is_empty() or from_id == to_id:
		return
	var gm = get_node_or_null("/root/GameManager")
	var cs = get_node_or_null("/root/CombatSystem")
	if gm == null or cs == null or not gm.has_method("start_combat"):
		return
	if cs.has_method("is_in_combat") and bool(cs.call("is_in_combat")):
		return
	var wm = WorldmapData.new().load_from()
	if not wm.has_data():
		return
	var from_pos: Variant = wm.area_position(from_id)
	var to_pos: Variant = wm.area_position(to_id)
	if not (from_pos is Vector2) or not (to_pos is Vector2):
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var hour := WorldmapEncounters.hour_of_day(float(gm.game_time))
	var context := {
		"level": int((gm.player_data as Dictionary).get("level", 1)),
		"globals": (gm.world_state as Dictionary).duplicate(),
	}
	var encounter: Dictionary = WorldmapEncounters.roll_travel_encounter(
		wm, from_pos, to_pos, WorldmapEncounters.time_of_day(hour), context, rng)
	if encounter.is_empty():
		return
	var table = CritterProtoLoader.new().load_from()
	var combatants: Array = WorldmapEncounters.build_combatants(encounter.get("pids", []), table)
	if combatants.is_empty():
		return
	var group_node := _spawn_encounter_npcs(combatants)
	print("CampaignRoot: encounter '%s' (%s) with %d critters" % [
		str(encounter.get("group", "")), WorldmapEncounters.time_of_day(hour), combatants.size()])
	gm.start_combat(combatants)
	_clear_encounter_after_combat(group_node)

## Visible critter nodes around the player for an encounter. The combat roster
## is the same data, so the sprites match the fight. Returns the container.
func _spawn_encounter_npcs(combatants: Array) -> Node:
	if current_location == null or not is_instance_valid(current_location):
		return null
	var npc_scene: PackedScene = load(NPC_SCENE_PATH)
	if npc_scene == null:
		return null
	var origin := Vector2.ZERO
	if player != null and is_instance_valid(player):
		origin = player.global_position
	var group_node := Node2D.new()
	group_node.name = "EncounterGroup"
	group_node.position = origin
	current_location.add_child(group_node)
	var shown := mini(combatants.size(), MAX_ENCOUNTER_NPCS)
	for i in range(shown):
		var entry: Dictionary = combatants[i]
		var npc = npc_scene.instantiate()
		if npc == null:
			continue
		npc.npc_name = str(entry.get("name", "Critter"))
		npc.critter_pid = int(entry.get("critter_pid", 0))
		npc.character_visual = "hostile"
		var angle := TAU * float(i) / float(maxi(1, shown))
		npc.position = Vector2(cos(angle), sin(angle)) * ENCOUNTER_RADIUS
		group_node.add_child(npc)
	return group_node

## The encounter sprites only live for the fight; remove them when it ends.
func _clear_encounter_after_combat(group_node: Node) -> void:
	if group_node == null:
		return
	var cs = get_node_or_null("/root/CombatSystem")
	if cs == null or not cs.has_signal("combat_ended"):
		return
	cs.combat_ended.connect(func(_victor: String, _rewards: Dictionary) -> void:
		if is_instance_valid(group_node):
			group_node.queue_free()
	, CONNECT_ONE_SHOT)

## Spawns the real critters of the location's MAP files. The records come from
## licensed_data/generated/map_world_content.json (gitignored, written by
## scripts/tools/gen_map_world_content.py), so this is fail-soft: without the
## data the location keeps its marker-only view.
func _populate_location_content(loc_data: Dictionary) -> void:
	if current_location == null or not is_instance_valid(current_location):
		return
	var existing := current_location.get_node_or_null("MapContent")
	if existing != null:
		existing.free()
	_update_location_label(loc_data)
	if _map_content == null:
		_map_content = MapWorldContent.new().load_from()
	if _map_content.is_empty() or loc_data.is_empty():
		return
	if current_location.has_method("set_map_exits"):
		var current_map: Dictionary = _map_content.get_map(_current_map_stem)
		var map_exits: Variant = current_map.get("exits", [])
		current_location.call("set_map_exits", map_exits if map_exits is Array else [])
	if current_location.has_method("set_map_walls"):
		current_location.call("set_map_walls", _map_content.collect_walls(loc_data, _current_elevation))
	if current_location.has_method("set_map_tiles"):
		current_location.call("set_map_tiles", _map_content.get_tile_ids(_current_map_stem, _current_elevation))
	var world_size := Vector2(1000.0, 1000.0)
	if current_location.has_method("get_map_size"):
		world_size = current_location.call("get_map_size")
	var container := Node2D.new()
	container.name = "MapContent"
	current_location.add_child(container)
	_spawn_map_critters(loc_data, container, world_size)
	_spawn_map_items(loc_data, container, world_size)


func _spawn_map_critters(loc_data: Dictionary, container: Node2D, world_size: Vector2) -> void:
	var records: Array = _map_content.collect_critters(loc_data, MAX_LOCATION_CRITTERS, _current_elevation)
	if records.is_empty():
		return
	var npc_scene: PackedScene = load(NPC_SCENE_PATH)
	if npc_scene == null:
		return
	var protos = CritterProtoLoader.new().load_from()
	var spawned := 0
	for record in records:
		var npc = npc_scene.instantiate()
		if npc == null:
			continue
		var pid := int(record.get("pid", 0))
		npc.critter_pid = pid
		if not protos.is_empty():
			var proto: Dictionary = protos.find_proto(pid)
			npc.npc_name = str(proto.get("name", "Critter"))
			npc.critter_msg_id = int(proto.get("msg_id", 0))
		_apply_map_inventory(npc, record.get("inventory", []))
		npc.wander_enabled = true
		npc.position = MapWorldContent.hex_to_world(
			int(record.get("x", 0)), int(record.get("y", 0)), world_size)
		container.add_child(npc)
		spawned += 1
	if spawned > 0:
		print("CampaignRoot: spawned %d MAP critters" % spawned)


## The MAP exit grids move the player between the maps of a location (or to
## another location when the destination map belongs to it).
func _on_map_exit_interacted(destination_stem: String, destination_tile: int, destination_elevation: int = 0, destination_map: int = -3) -> void:
	if current_location == null:
		return
	if destination_stem.is_empty():
		_open_special_exit(destination_map)
		return
	if destination_stem in _current_location_data.get("maps", []):
		_switch_location_map(destination_stem, destination_tile, destination_elevation)
		return
	var target_id := _find_location_for_map(destination_stem)
	if target_id == "":
		return
	var current_id := ""
	if world_map != null and world_map.has_method("get_current_id"):
		current_id = str(world_map.call("get_current_id"))
	if target_id != current_id:
		travel_to(target_id)


## Exit grids that leave the local maps: -2 (and 0 by the original rules)
## lead to the world map, -1 to the town map. The town map has no UI here,
## so it falls back to the world map panel.
func _open_special_exit(destination_map: int) -> void:
	if not (destination_map == 0 or destination_map == -1 or destination_map == -2):
		return
	if _world_map_panel == null:
		return
	_world_map_panel.open()


## Re-renders the location on another of its maps and drops the player on the
## destination tile of the exit grid.
func _switch_location_map(map_stem: String, destination_tile: int, destination_elevation: int = 0) -> void:
	_current_map_stem = map_stem
	_current_elevation = maxi(0, mini(2, destination_elevation))
	_populate_location_content(_current_location_data)
	if player != null and is_instance_valid(player) and current_location != null and current_location.has_method("get_map_size"):
		var world_size: Vector2 = current_location.call("get_map_size")
		var hex_x := destination_tile % MapWorldContent.HEX_GRID_WIDTH
		var hex_y := floori(float(destination_tile) / float(MapWorldContent.HEX_GRID_WIDTH))
		player.global_position = MapWorldContent.hex_to_world(hex_x, hex_y, world_size)
	print("CampaignRoot: switched map to '%s'" % map_stem)


func _find_location_for_map(map_stem: String) -> String:
	for entry in _locations:
		if entry is Dictionary:
			var maps: Array = (entry as Dictionary).get("maps", [])
			if map_stem in maps:
				return str((entry as Dictionary).get("id", ""))
	return ""


## Player position when a map is entered: the map's original entering tile
## (MapHeader.enteringTile) when available, else the scene spawn point.
func _player_spawn_position() -> Vector2:
	if _map_content != null and not _current_map_stem.is_empty():
		var map_data: Dictionary = _map_content.get_map(_current_map_stem)
		var entering: Variant = map_data.get("entering", {})
		if entering is Dictionary:
			var tile := int((entering as Dictionary).get("tile", -1))
			if tile >= 0:
				var world_size := Vector2(1000.0, 1000.0)
				if current_location != null and current_location.has_method("get_map_size"):
					world_size = current_location.call("get_map_size")
				return MapWorldContent.hex_to_world(
					tile % MapWorldContent.HEX_GRID_WIDTH,
					floori(float(tile) / float(MapWorldContent.HEX_GRID_WIDTH)),
					world_size)
	if current_location != null and current_location.has_method("get_player_spawn"):
		return current_location.call("get_player_spawn")
	return Vector2.ZERO


## Entering elevation of a map (MapHeader.enteringElevation), 0 when unknown.
func _entering_elevation(map_stem: String) -> int:
	if _map_content == null or map_stem.is_empty():
		return 0
	var entering: Variant = _map_content.get_map(map_stem).get("entering", {})
	if entering is Dictionary:
		return maxi(0, mini(2, int((entering as Dictionary).get("elevation", 0))))
	return 0


## Current MAP elevation the player stands on (0..2), for the UI/tests.
func get_current_elevation() -> int:
	return _current_elevation


func _first_map_stem(loc_data: Dictionary) -> String:
	var maps: Array = loc_data.get("maps", [])
	if maps.is_empty():
		return ""
	return str(maps[0])


## The MAP critter inventory holds the equipment RADZONE placed on the
## critter: carried items feed reloading/looting, the first weapon is equipped.
func _apply_map_inventory(npc, inventory: Array) -> void:
	var carried: Dictionary = {}
	var weapon_id := ""
	for entry in inventory:
		var item_id := str(entry.get("item_id", ""))
		if item_id == "":
			continue
		carried[item_id] = int(carried.get(item_id, 0)) + int(entry.get("quantity", 1))
		if weapon_id == "" and int(entry.get("type", -1)) == 3:
			weapon_id = item_id
	npc.combat_inventory = carried
	if weapon_id != "":
		npc.combat_weapon_item = weapon_id


## Ground items come from the same MAP data; their pids resolve to ItemDatabase
## ids through the messageId mapping (proto 0x04 -> "item_msg_<msg>").
func _spawn_map_items(loc_data: Dictionary, container: Node2D, world_size: Vector2) -> void:
	var records: Array = _map_content.collect_items(loc_data, MAX_LOCATION_ITEMS, _current_elevation)
	if records.is_empty():
		return
	var item_scene: PackedScene = load(WORLD_ITEM_SCENE_PATH)
	if item_scene == null:
		return
	var spawned := 0
	for record in records:
		var item_id := str(record.get("item_id", ""))
		if item_id == "":
			continue
		var object_id := int(record.get("id", 0))
		if _is_consumed(_current_map_stem, object_id):
			continue
		var world_item = item_scene.instantiate()
		if world_item == null or not world_item.has_method("set_item"):
			continue
		world_item.call("set_item", item_id, int(record.get("quantity", 1)))
		world_item.position = MapWorldContent.hex_to_world(
			int(record.get("x", 0)), int(record.get("y", 0)), world_size)
		container.add_child(world_item)
		if object_id > 0 and world_item.has_signal("picked_up"):
			world_item.connect("picked_up", _on_map_item_picked_up.bind(_current_map_stem, object_id))
		spawned += 1
	if spawned > 0:
		print("CampaignRoot: spawned %d MAP items" % spawned)


## Consumed MAP entities (looted items) are remembered per map so re-entering
## a location does not respawn them. The state lives in GameManager.world_state
## and therefore travels with every save.
func _load_map_state() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm == null or not gm.has_method("get_world_state"):
		return
	var stored: Variant = gm.call("get_world_state", CAMPAIGN_MAP_STATE_KEY, {})
	if stored is Dictionary:
		_map_state = stored


func _is_consumed(map_stem: String, object_id: int) -> bool:
	if object_id <= 0:
		return false
	var map_entry: Variant = _map_state.get(map_stem, {})
	if map_entry is not Dictionary:
		return false
	var looted: Variant = (map_entry as Dictionary).get("looted", {})
	return looted is Dictionary and (looted as Dictionary).has(str(object_id))


func _mark_consumed(map_stem: String, object_id: int) -> void:
	if object_id <= 0:
		return
	var map_entry: Dictionary = {}
	var existing_map: Variant = _map_state.get(map_stem, null)
	if existing_map is Dictionary:
		map_entry = existing_map
	var looted: Dictionary = {}
	var existing_looted: Variant = map_entry.get("looted", null)
	if existing_looted is Dictionary:
		looted = existing_looted
	looted[str(object_id)] = true
	map_entry["looted"] = looted
	_map_state[map_stem] = map_entry
	var gm := get_node_or_null("/root/GameManager")
	if gm != null and gm.has_method("set_world_state"):
		gm.call("set_world_state", CAMPAIGN_MAP_STATE_KEY, _map_state)


func _on_map_item_picked_up(_item_instance: Dictionary, _picker: Node, map_stem: String, object_id: int) -> void:
	_mark_consumed(map_stem, object_id)


## Consumed-entity state for tests/debug.
func get_map_state() -> Dictionary:
	return _map_state


## Reads the persisted campaign position (location, map, elevation and player
## coordinates) from GameManager.world_state. Present after loading a save.
func _load_campaign_position() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm == null or not gm.has_method("get_world_state"):
		return
	var stored: Variant = gm.call("get_world_state", CAMPAIGN_POSITION_KEY, {})
	if stored is Dictionary:
		_restore_position = stored


## Persists the current campaign position so any save (manual or autosave)
## captures where the player actually is. Cheap: one dictionary write.
func _persist_campaign_position() -> void:
	if player == null or not is_instance_valid(player) or _current_location_data.is_empty():
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm == null or not gm.has_method("set_world_state"):
		return
	gm.call("set_world_state", CAMPAIGN_POSITION_KEY, {
		"location": str(_current_location_data.get("id", "")),
		"map": _current_map_stem,
		"elevation": _current_elevation,
		"player": [player.global_position.x, player.global_position.y],
	})


## Applies the restored map stem/elevation on top of the fresh location setup.
func _apply_restored_map() -> void:
	if _restore_position.is_empty():
		return
	var saved_map := str(_restore_position.get("map", ""))
	var maps: Array = []
	var raw_maps: Variant = _current_location_data.get("maps", [])
	if raw_maps is Array:
		maps = raw_maps
	if not saved_map.is_empty() and maps.has(saved_map):
		_current_map_stem = saved_map
	_current_elevation = clampi(
		int(_restore_position.get("elevation", _entering_elevation(_current_map_stem))), 0, 2)


## Moves the freshly created player to the restored coordinates (then clears
## the restore state so later spawns use the normal map spawn).
func _apply_restored_player_position() -> void:
	if _restore_position.is_empty():
		return
	var saved: Variant = _restore_position.get("player", null)
	_restore_position = {}
	if player == null or not is_instance_valid(player):
		return
	if not (saved is Array) or (saved as Array).size() < 2:
		return
	player.global_position = Vector2(float(saved[0]), float(saved[1]))

## RADZONE autosaves when entering a new map; here that is a location change.
## The autosave file is separate from the ten manual slots.
func _autosave_after_travel() -> void:
	_persist_campaign_position()
	var save_system = get_node_or_null("/root/SaveSystem")
	if save_system == null or not save_system.has_method("autosave"):
		return
	if bool(save_system.call("autosave")):
		print("CampaignRoot: autosaved")


func _create_player() -> void:
	player = CharacterBody2D.new()
	player.name = "Player"
	var pscript: GDScript = load(PLAYER_SCRIPT_PATH)
	if pscript != null:
		player.set_script(pscript)

	var shape := CollisionShape2D.new()
	shape.name = "CollisionShape2D"
	var rect := RectangleShape2D.new()
	rect.size = Vector2(16.0, 24.0)
	shape.shape = rect
	shape.position = Vector2(0.0, -16.0)
	player.add_child(shape)

	var cam := Camera2D.new()
	cam.name = "Camera2D"
	cam.enabled = true
	# NOTE: do not set cam.current before the node enters the tree — Godot 4.7
	# rejects the assignment outside an active tree. It is made current after
	# add_child(player) below, inside _finalize_player().
	if current_location != null and current_location.has_method("get_map_size"):
		var size: Vector2 = current_location.call("get_map_size")
		cam.limit_left = 0
		cam.limit_top = 0
		cam.limit_right = int(size.x)
		cam.limit_bottom = int(size.y)
	player.add_child(cam)

	var visual := Node2D.new()
	visual.name = "CharacterVisual"
	var vscript: GDScript = load(CHARACTER_VISUAL_PATH)
	if vscript != null:
		visual.set_script(vscript)
	visual.position = Vector2(0.0, -32.0)

	# character_visual.gd uses @onready = $ShadowSprite etc. Create those named
	# children BEFORE the node enters the tree so @onready resolves cleanly.
	# character_visual.gd types shadow_sprite as Sprite2D and all others as
	# AnimatedSprite2D — create the matching node class for each name.
	var sprite_names := ["ShadowSprite", "BaseSprite", "ArmorBodySprite", "ArmorHeadSprite", "ArmorHandsSprite", "ArmorFeetSprite", "ArmorEyesSprite", "WeaponSprite"]
	for sname in sprite_names:
		var s: Node2D
		if sname == "ShadowSprite":
			s = Sprite2D.new()
		else:
			s = AnimatedSprite2D.new()
		s.name = sname
		visual.add_child(s)
	player.add_child(visual)

	# Add to the tree LAST so @onready refs ($CollisionShape2D, $Camera2D,
	# $CharacterVisual) resolve when player.gd:_ready() runs.
	add_child(player)

	# cam.current may only be set once the node is inside the active tree.
	call_deferred("_finalize_player_camera", player)

	if current_location != null:
		player.global_position = _player_spawn_position()
	_apply_restored_player_position()
	print("CampaignRoot: Player created at %s" % str(player.global_position))


## Campaign HUD: the inventory button toggles the InventoryUI panel that is
## part of the campaign scene (the player's "I" key path falls back to it too).
func _connect_campaign_hud() -> void:
	var inventory_ui := get_node_or_null("InventoryUI")
	if inventory_ui != null:
		var panel := inventory_ui.get_node_or_null("InventoryPanel")
		if panel is CanvasItem:
			(panel as CanvasItem).visible = false
	var button := get_node_or_null("HUD/InventoryButton") as Button
	if button != null and not button.pressed.is_connected(_on_inventory_button_pressed):
		button.pressed.connect(_on_inventory_button_pressed)
	_setup_world_map_panel()
	var map_button := get_node_or_null("HUD/WorldMapButton") as Button
	if map_button != null and not map_button.pressed.is_connected(_on_world_map_button_pressed):
		map_button.pressed.connect(_on_world_map_button_pressed)
	_setup_location_label()
	_setup_stats_label()


## Bottom-left HUD caption with the live player HP and level. The values are
## polled (cached by text) because player_data has no change signal and both
## combat and item use write into it directly.
func _setup_stats_label() -> void:
	var hud := get_node_or_null("HUD")
	if hud == null:
		return
	if hud.get_node_or_null(STATS_LABEL_NAME) != null:
		return
	var label := Label.new()
	label.name = STATS_LABEL_NAME
	label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	label.offset_left = 16.0
	label.offset_top = -40.0
	label.offset_right = 460.0
	label.offset_bottom = -12.0
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.78))
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0))
	label.add_theme_constant_override("outline_size", 4)
	hud.add_child(label)


func _process(delta: float) -> void:
	_update_stats_label()
	_position_timer += delta
	if _position_timer >= 1.0:
		_position_timer = 0.0
		_persist_campaign_position()


func _update_stats_label() -> void:
	var hud := get_node_or_null("HUD")
	if hud == null:
		return
	var label := hud.get_node_or_null(STATS_LABEL_NAME) as Label
	if label == null:
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm == null or not (gm.get("player_data") is Dictionary):
		return
	var pd: Dictionary = gm.get("player_data")
	var text := "HP %d/%d  Lv %d" % [
		int(pd.get("hp", 0)), int(pd.get("max_hp", 0)), int(pd.get("level", 1))
	]
	if text != _stats_text:
		_stats_text = text
		label.text = text


## Top-left HUD caption with the current location, map and elevation.
func _setup_location_label() -> void:
	var hud := get_node_or_null("HUD")
	if hud == null:
		return
	if hud.get_node_or_null(LOCATION_LABEL_NAME) != null:
		return
	var label := Label.new()
	label.name = LOCATION_LABEL_NAME
	label.position = Vector2(16.0, 12.0)
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.78))
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0))
	label.add_theme_constant_override("outline_size", 4)
	hud.add_child(label)


func _update_location_label(loc_data: Dictionary) -> void:
	var hud := get_node_or_null("HUD")
	if hud == null:
		return
	var label := hud.get_node_or_null(LOCATION_LABEL_NAME) as Label
	if label == null:
		return
	var location_name := str(loc_data.get("name", loc_data.get("id", "")))
	var text := location_name
	if not _current_map_stem.is_empty():
		text += " - " + _current_map_stem
	if _current_elevation > 0:
		text += " (высота %d)" % _current_elevation
	label.text = text


## Travel overlay: lists known locations and fast-travels to reachable ones.
func _setup_world_map_panel() -> void:
	if _world_map_panel != null or world_map == null:
		return
	_world_map_panel = WorldMapPanelScript.new()
	add_child(_world_map_panel)
	_world_map_panel.configure(world_map)
	_world_map_panel.travel_requested.connect(_on_world_map_travel_requested)


func _on_world_map_button_pressed() -> void:
	if _world_map_panel == null:
		return
	if _world_map_panel.is_open():
		_world_map_panel.close()
	else:
		_world_map_panel.open()


func _on_world_map_travel_requested(to_id: String) -> void:
	if _world_map_panel != null:
		_world_map_panel.close()
	travel_to(to_id)


## The travel overlay (created in code), for the HUD/tests.
func get_world_map_panel() -> CanvasLayer:
	return _world_map_panel


func _on_inventory_button_pressed() -> void:
	var inventory_ui := get_node_or_null("InventoryUI")
	if inventory_ui != null and inventory_ui.has_method("toggle"):
		inventory_ui.call("toggle")


func _finalize_player_camera(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	var cam := node.get_node_or_null("Camera2D")
	if cam != null and cam is Camera2D and cam.has_method("make_current"):
		(cam as Camera2D).call("make_current")


func _try_attach_mobile_controls() -> void:
	if not ResourceLoader.exists(MOBILE_CONTROLS_PATH):
		return
	var packed: PackedScene = load(MOBILE_CONTROLS_PATH)
	if packed == null:
		return
	var instance := packed.instantiate()
	if instance != null:
		add_child(instance)
