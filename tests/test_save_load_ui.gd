extends SceneTree

## Save/Load slot manager: slot metadata formatting, two-step overwrite and
## delete confirmation, and the EventBus requests it emits.

const SaveLoadScript = preload("res://scripts/ui/save_load_ui.gd")
const TEST_SLOT := 9

var passed := 0
var failed := 0

func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		print("FAIL: ", label, (" (" + detail + ")") if detail != "" else "")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var ss = root.get_node("SaveSystem")
	var eb = root.get_node("EventBus")
	ss.delete_save(TEST_SLOT)

	# --- formatting helpers ---------------------------------------------
	_check("playtime hours", SaveLoadScript.format_playtime(3725.0) == "1:02", SaveLoadScript.format_playtime(3725.0))
	_check("playtime zero", SaveLoadScript.format_playtime(0.0) == "0:00")
	_check("playtime negative", SaveLoadScript.format_playtime(-5.0) == "0:00")
	_check("timestamp zero", SaveLoadScript.format_timestamp(0) == "?")
	var ts := SaveLoadScript.format_timestamp(1700000000)
	_check("timestamp formatted", ts.length() == 16 and ts.contains("."), ts)
	_check("empty slot text", SaveLoadScript.slot_info_text(3, {}) == "Слот 4\nПусто", SaveLoadScript.slot_info_text(3, {}))

	# --- metadata from a real save file ---------------------------------
	var saved: bool = ss.save_game(TEST_SLOT, {
		"player": {"name": "TestDrifter", "level": 7},
		"map": "test_map",
		"time": 3725.0,
	})
	_check("test save written", saved)
	var entry: Dictionary = {}
	for e in ss.list_saves():
		if int(e.get("slot", -1)) == TEST_SLOT:
			entry = e
	var info: String = SaveLoadScript.slot_info_text(TEST_SLOT, entry)
	_check("slot info has name", info.contains("TestDrifter"), info)
	_check("slot info has level", info.contains("ур. 7"), info)
	_check("slot info has map", info.contains("test_map"), info)
	_check("slot info has playtime", info.contains("1:02"), info)

	# --- UI rows --------------------------------------------------------
	var ui = SaveLoadScript.new()
	root.add_child(ui)
	await process_frame
	_check("ui hidden before opening", not ui.visible)
	var closed_emitted := [false]
	ui.closed.connect(func(): closed_emitted[0] = true)

	ui.show_saves("load")
	_check("load mode title", ui._title.text == "ЗАГРУЗИТЬ ИГРУ", ui._title.text)
	_check("ten rows", ui.slot_buttons.size() == 10, str(ui.slot_buttons.size()))
	_check("filled slot enabled", not ui.slot_buttons[TEST_SLOT].disabled)
	var empty_slot := -1
	for slot in range(SaveLoadScript.MAX_SLOTS):
		if not ss.has_save(slot):
			empty_slot = slot
			break
	if empty_slot >= 0:
		_check("empty slot disabled in load mode", ui.slot_buttons[empty_slot].disabled)
	_check("load action text", ui.action_text(TEST_SLOT, entry) == "ЗАГРУЗИТЬ", ui.action_text(TEST_SLOT, entry))

	# --- save mode: two-step overwrite ----------------------------------
	var requested: Array = []
	var capture := func(slot: int): requested.append(slot)
	eb.save_requested.connect(capture)
	ui.show_saves("save")
	_check("save mode title", ui._title.text == "СОХРАНИТЬ ИГРУ")
	_check("overwrite text", ui.slot_buttons[TEST_SLOT].text == "ПЕРЕЗАПИСАТЬ", ui.slot_buttons[TEST_SLOT].text)
	ui.slot_buttons[TEST_SLOT].pressed.emit()
	_check("first press asks confirmation", ui._status.text.contains("перезаписан"), ui._status.text)
	_check("second press label", ui.slot_buttons[TEST_SLOT].text == "ТОЧНО?", ui.slot_buttons[TEST_SLOT].text)
	_check("nothing emitted yet", requested.is_empty(), str(requested))
	ui.slot_buttons[TEST_SLOT].pressed.emit()
	eb.save_requested.disconnect(capture)
	_check("overwrite emits save_requested", requested == [TEST_SLOT], str(requested))

	# --- two-step delete -------------------------------------------------
	ui.show_saves("load")
	_check("delete button for filled slot", ui.delete_buttons.has(TEST_SLOT))
	ui.delete_buttons[TEST_SLOT].pressed.emit()
	_check("first delete press asks confirmation", ui._status.text.contains("удалён"), ui._status.text)
	_check("save still there", ss.has_save(TEST_SLOT))
	ui.delete_buttons[TEST_SLOT].pressed.emit()
	_check("second delete press removes the save", not ss.has_save(TEST_SLOT))
	_check("slot row now empty", ui.slot_info_labels[TEST_SLOT].text.contains("Пусто"))

	ui.close_ui()
	_check("closed signal", closed_emitted[0])
	_check("ui hidden after close", not ui.visible)

	ui.queue_free()
	await process_frame
	ss.delete_save(TEST_SLOT)
	if failed == 0:
		print("RESULT: ALL PASS (%d passed, 0 failed)" % passed)
	else:
		print("RESULT: %d passed, %d FAILED" % [passed, failed])
	quit(0 if failed == 0 else 1)
