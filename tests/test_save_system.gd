extends SceneTree

## SaveSystem: versioned checksummed envelope, atomic writes, legacy saves,
## corruption/newer-version rejection, list_saves unwrapping, autosave and
## the dedicated quick-save file.

const TEST_SLOT := 8
const SAVE_DIR := "user://saves/"

var passed := 0
var failed := 0

func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		print("FAIL: ", label, (" (" + detail + ")") if detail != "" else "")

func _write_raw(file_name: String, text: String) -> void:
	var f := FileAccess.open(SAVE_DIR + file_name, FileAccess.WRITE)
	f.store_string(text)
	f.close()

func _read_raw(file_name: String) -> String:
	var f := FileAccess.open(SAVE_DIR + file_name, FileAccess.READ)
	if f == null:
		return ""
	var s := f.get_as_text()
	f.close()
	return s

func _remove_file(file_name: String) -> void:
	var dir := DirAccess.open(SAVE_DIR)
	if dir != null and FileAccess.file_exists(SAVE_DIR + file_name):
		dir.remove(file_name)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var ss = root.get_node("SaveSystem")
	var slot_file := "slot_%d.save" % TEST_SLOT
	ss.delete_save(TEST_SLOT)
	_remove_file("quicksave.save")

	var data: Dictionary = {
		"version": 2,
		"player": {"name": "VaultDweller", "level": 7},
		"map": "test_map",
		"time": 3725.0,
		"stats": {"hp": 42, "ratio": 0.5},
	}
	_check("save_game returns true", ss.save_game(TEST_SLOT, data) == true)
	var raw := _read_raw(slot_file)
	_check("envelope has version", raw.contains("\"version\": 2"))
	_check("envelope has checksum", raw.contains("\"checksum\":"))
	_check("envelope has payload", raw.contains("\"payload\":"))
	_check("no tmp file left", not FileAccess.file_exists(SAVE_DIR + slot_file + ".tmp"))

	var loaded = ss.load_game(TEST_SLOT)
	_check("roundtrip returns dictionary", loaded is Dictionary)
	if loaded is Dictionary:
		_check("roundtrip player", loaded.get("player", {}).get("name", "") == "VaultDweller", str(loaded.get("player", {})))
		_check("roundtrip numbers", loaded.get("stats", {}) == {"hp": 42.0, "ratio": 0.5}, str(loaded.get("stats", {})))
		_check("roundtrip map/time", loaded.get("map", "") == "test_map" and is_equal_approx(float(loaded.get("time", 0.0)), 3725.0))

	var found: Dictionary = {}
	for entry in ss.list_saves():
		if int(entry.get("slot", -1)) == TEST_SLOT:
			found = entry
	_check("list_saves sees slot", not found.is_empty())
	_check("list_saves unwraps payload", found.get("player_name", "") == "VaultDweller" and int(found.get("level", 0)) == 7 and found.get("map", "") == "test_map", str(found))

	# --- rejection paths ----------------------------------------------------
	_write_raw(slot_file, raw.replace("VaultDweller", "Tampered"))
	_check("tampered payload rejected", ss.load_game(TEST_SLOT) == null)

	var future: Dictionary = {"version": 999, "checksum": ss._checksum(data), "payload": data}
	_write_raw(slot_file, JSON.stringify(future))
	_check("newer version rejected", ss.load_game(TEST_SLOT) == null)

	_write_raw(slot_file, JSON.stringify({"version": 2, "payload": data}))
	_check("missing checksum rejected", ss.load_game(TEST_SLOT) == null)

	_write_raw(slot_file, "{not json")
	_check("corrupt json rejected", ss.load_game(TEST_SLOT) == null)

	# --- legacy plain save (no envelope) -------------------------------------
	_write_raw(slot_file, JSON.stringify({"version": 1, "player": {"name": "OldTimer", "level": 3}, "map": "worldmap"}))
	var legacy = ss.load_game(TEST_SLOT)
	_check("legacy save readable", legacy is Dictionary and legacy.get("player", {}).get("name", "") == "OldTimer", str(legacy))

	# --- overwrite ----------------------------------------------------------
	_check("second save overwrites", ss.save_game(TEST_SLOT, {"player": {"name": "Second", "level": 2}, "map": "m2", "time": 1.0}) == true)
	var second = ss.load_game(TEST_SLOT)
	_check("overwritten data loads", second is Dictionary and second.get("player", {}).get("name", "") == "Second")

	# --- autosave -----------------------------------------------------------
	_check("autosave writes", ss.autosave({"map": "wasteland", "v": 1}) == true)
	_check("has_autosave", ss.has_autosave() == true)
	var auto_data = ss.load_autosave()
	_check("autosave loads", auto_data is Dictionary and auto_data.get("map", "") == "wasteland", str(auto_data))
	ss.delete_autosave()

	# --- quick save: own file, never slot 0 ---------------------------------
	var slot0_before: bool = ss.has_save(0)
	_check("quick_save succeeds", ss.quick_save() == true)
	_check("has_quick_save", ss.has_quick_save() == true)
	_check("quicksave file exists", FileAccess.file_exists(SAVE_DIR + "quicksave.save"))
	_check("slot 0 untouched by quicksave", ss.has_save(0) == slot0_before)
	var qraw := _read_raw("quicksave.save")
	_check("quicksave is versioned envelope", qraw.contains("\"checksum\":") and qraw.contains("\"payload\":"))
	var qdata = ss._read_save_file("quicksave.save")
	_check("quicksave validates", qdata is Dictionary)
	_check("quick_load succeeds", ss.quick_load() == true)

	# cleanup
	ss.delete_save(TEST_SLOT)
	_remove_file("quicksave.save")
	_remove_file("autosave.save")

	if failed == 0:
		print("RESULT: ALL PASS (%d passed, 0 failed)" % passed)
	else:
		print("RESULT: %d passed, %d FAILED" % [passed, failed])
	quit(0 if failed == 0 else 1)
