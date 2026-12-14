extends SceneTree

## Checks the schematic worldmap layout used by the map overlay
## (scripts/ui/map_overlay.gd `build_marker_layout`): scaling from original
## worldmap pixels into the overlay rect, the current-location highlight,
## clamping at the edges and fail-soft behaviour.

const MapOverlayScript = preload("res://scripts/ui/map_overlay.gd")
const WorldmapDataScript = preload("res://scripts/campaign/worldmap_data.gd")

const FIXTURE_PATH := "user://test_map_overlay_positions.json"

var _passed := 0
var _failed := 0


## Minimal stand-in for the campaign WorldMap node.
class StubWorldMap:
	var links: Dictionary = {}

	func can_travel(from_id: String, to_id: String) -> bool:
		return bool(links.get(from_id + ">" + to_id, false))


func _init() -> void:
	_write_fixture()
	var wm: Variant = WorldmapDataScript.new().load_from(FIXTURE_PATH)
	_check("fixture loads", wm.has_data())
	_check("world size from tile grid", wm.world_size() == Vector2(200, 200))

	var layout: Array = MapOverlayScript.build_marker_layout(wm, Vector2(200, 200), "Alpha")
	_check("one marker per positioned area", layout.size() == 3)
	var by_name := {}
	for marker in layout:
		by_name[String(marker.get("name", ""))] = marker
	_check("unpositioned area skipped", not by_name.has("Gamma"))
	_check("1:1 scale keeps original coordinates", (by_name["Alpha"]["point"] as Vector2).is_equal_approx(Vector2(30, 40)))
	_check("second area scaled", (by_name["Beta"]["point"] as Vector2).is_equal_approx(Vector2(60, 80)))
	_check("current area highlighted", bool(by_name["Alpha"].get("current", false)))
	_check("other areas not highlighted", not bool(by_name["Beta"].get("current", false)))

	var half: Array = MapOverlayScript.build_marker_layout(wm, Vector2(100, 100), "")
	var half_by_name := {}
	for marker in half:
		half_by_name[String(marker.get("name", ""))] = marker
	_check("half-size rect scales", (half_by_name["Alpha"]["point"] as Vector2).is_equal_approx(Vector2(15, 20)))

	var small: Array = MapOverlayScript.build_marker_layout(wm, Vector2(50, 50), "")
	_check("small rect keeps markers in bounds", _all_in_bounds(small, Vector2(50, 50)))
	var far := {}
	for marker in small:
		if String(marker.get("name", "")) == "Far":
			far = marker
	_check("out-of-world point clamped", far.has("point") and (far.get("point", Vector2.ZERO) as Vector2).x <= 42.0)

	_check("null data gives no markers", MapOverlayScript.build_marker_layout(null, Vector2(200, 200)).is_empty())
	var empty: Variant = WorldmapDataScript.new()
	_check("empty data gives no markers", MapOverlayScript.build_marker_layout(empty, Vector2(200, 200)).is_empty())
	_check("tiny rect gives no markers", MapOverlayScript.build_marker_layout(wm, Vector2(10, 10)).is_empty())

	var stub := StubWorldMap.new()
	stub.links["Alpha>Beta"] = true
	_check("travel allowed along a link", bool(MapOverlayScript.travel_state(stub, "Alpha", "Beta").get("available", false)))
	_check("travel without a link blocked", not bool(MapOverlayScript.travel_state(stub, "Beta", "Alpha").get("available", false)))
	_check("same location blocked", not bool(MapOverlayScript.travel_state(stub, "Alpha", "Alpha").get("available", false)))
	_check("unknown current location blocked", not bool(MapOverlayScript.travel_state(stub, "", "Beta").get("available", false)))
	_check("missing id blocked", not bool(MapOverlayScript.travel_state(stub, "Alpha", "").get("available", false)))
	_check("no world map blocked", not bool(MapOverlayScript.travel_state(null, "Alpha", "Beta").get("available", false)))
	_check("blocked reason shown", not String(MapOverlayScript.travel_state(stub, "Beta", "Alpha").get("reason", "")).is_empty())

	DirAccess.remove_absolute(ProjectSettings.globalize_path(FIXTURE_PATH))
	print("RESULT: %s (%d passed, %d failed)" % ["ALL PASS" if _failed == 0 else "FAILURES", _passed, _failed])
	quit(0 if _failed == 0 else 1)


func _all_in_bounds(layout: Array, area: Vector2) -> bool:
	for marker in layout:
		var point: Vector2 = marker.get("point", Vector2.ZERO)
		if point.x < 8.0 or point.y < 8.0 or point.x > area.x - 8.0 or point.y > area.y - 8.0:
			return false
	return true


func _write_fixture() -> void:
	var doc := {
		"layout": {"tile_columns": 2, "tile_rows": 2, "tile_width": 100, "tile_height": 100},
		"tiles": [{"index": 0, "terrain": "desert", "cells": {"0_0": "desert"}}],
		"tables": {"Table A": []},
		"areas": [
			{"name": "Alpha", "world_pos": {"x": 30, "y": 40}, "start_state": "On"},
			{"name": "Beta", "world_pos": {"x": 60, "y": 80}},
			{"name": "Gamma", "world_pos": null},
			{"name": "Far", "world_pos": {"x": 250, "y": 150}},
		],
	}
	var file := FileAccess.open(FIXTURE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(doc))
	file.close()


func _check(label: String, ok: bool) -> void:
	if ok:
		_passed += 1
		print("  PASS  %s" % label)
	else:
		_failed += 1
		print("  FAIL: %s" % label)
