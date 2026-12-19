extends SceneTree

## Verifies the campaign travel overlay: entries for every world map location,
## the current location and unreachable ones are disabled, pressing a
## reachable entry emits travel_requested, close() hides the panel.

const WorldMapPanel = preload("res://scripts/ui/world_map_panel.gd")

var _passed := 0
var _failed := 0


## Minimal stand-in for the campaign WorldMap node.
class StubWorldMap extends Node:
	var current: String = "crossroads"

	func get_current_id() -> String:
		return current

	func get_all_locations() -> Array:
		return [
			{"id": "crossroads", "name": "Перекрёсток", "region": "Southwest"},
			{"id": "den", "name": "Ден", "region": "North"},
			{"id": "bunker9", "name": "Бункер 9"},
		]

	func can_travel(from_id: String, to_id: String) -> bool:
		return from_id == "crossroads" and (to_id == "den" or to_id == "bunker9")


func _check(label: String, ok: bool) -> void:
	if ok:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		print("FAIL: ", label)


func _init() -> void:
	var panel = WorldMapPanel.new()
	get_root().add_child(panel)

	_check("panel starts hidden", not panel.visible)

	var stub := StubWorldMap.new()
	panel.configure(stub)
	panel.open()
	_check("open shows the panel", panel.visible)
	_check("entries for every location", panel.get_entry_ids() == ["crossroads", "den", "bunker9"])

	var current := panel.get_entry_button("crossroads")
	_check("current location is disabled", current != null and current.disabled)
	_check("current location is marked", current != null and str(current.text).begins_with("◆"))

	var reachable := panel.get_entry_button("den")
	_check("reachable location is enabled", reachable != null and not reachable.disabled)
	_check("reachable entry shows the region", reachable != null and "North" in str(reachable.text))

	var received: Array = []
	panel.travel_requested.connect(func(to_id: String) -> void: received.append(to_id))
	panel.press_entry("den")
	_check("pressing an entry emits travel_requested", received == ["den"])

	panel.press_entry("crossroads")
	_check("disabled entries do not emit", received == ["den"])

	stub.current = "den"
	panel.open()
	_check("rebuild after travel follows the new current location",
		panel.get_entry_button("den") != null and panel.get_entry_button("den").disabled)

	var closed_count := [0]
	panel.closed.connect(func() -> void: closed_count[0] += 1)
	panel.close()
	_check("close hides the panel", not panel.visible)
	_check("close emits closed", closed_count[0] == 1)

	panel._world_map = null
	panel.open()
	_check("open without a world map lists nothing", panel.get_entry_ids().is_empty())

	print("RESULT: passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
