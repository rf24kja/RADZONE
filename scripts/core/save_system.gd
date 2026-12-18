class_name SaveSystem
extends Node

## Save/Load system using JSON files.
## Files live in user://saves/ and are written atomically (tmp + rename) as a
## versioned envelope: { "version", "checksum", "payload" }.
## Stores multiple save slots in user://saves/

const SAVE_DIR = "user://saves/"
const SAVE_EXTENSION = ".save"
const MAX_SLOTS = 10
const SAVE_VERSION = 2
## Autosave lives in its own file so travelling never overwrites a manual slot.
const AUTOSAVE_FILE = "autosave" + SAVE_EXTENSION
## Quick save has a dedicated file, separate from the manual slots.
const QUICKSAVE_FILE = "quicksave" + SAVE_EXTENSION

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)

# --- envelope helpers -----------------------------------------------------

## Converts numbers to float so a Dictionary and its JSON round-trip produce
## the same checksum input (JSON parsing yields floats for every number).
func _canonicalize(value):
	if value is Dictionary:
		var out: Dictionary = {}
		for key in value.keys():
			out[str(key)] = _canonicalize(value[key])
		return out
	if value is Array:
		var arr: Array = []
		for item in value:
			arr.append(_canonicalize(item))
		return arr
	if value is int or value is float:
		return float(value)
	return value

func _checksum(payload) -> String:
	return JSON.stringify(_canonicalize(payload), "", true).sha256_text()

func _write_atomic(file_name: String, text: String) -> bool:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var tmp_name: String = file_name + ".tmp"
	var file := FileAccess.open(SAVE_DIR + tmp_name, FileAccess.WRITE)
	if file == null:
		push_error("Failed to open save file for writing: " + SAVE_DIR + tmp_name)
		return false
	file.store_string(text)
	file.close()
	var dir := DirAccess.open(SAVE_DIR)
	if dir == null:
		push_error("Failed to open save directory: " + SAVE_DIR)
		return false
	var err: int = dir.rename(tmp_name, file_name)
	if err != OK:
		push_error("Failed to finalize save file: " + SAVE_DIR + file_name)
		dir.remove(tmp_name)
		return false
	return true

func _write_save_file(file_name: String, data: Dictionary) -> bool:
	var envelope: Dictionary = {
		"version": SAVE_VERSION,
		"checksum": _checksum(data),
		"payload": data,
	}
	return _write_atomic(file_name, JSON.stringify(envelope, "\t"))

## Reads and validates a save file. Returns the payload Dictionary, or null
## when the file is missing, corrupt, tampered with or from a newer version.
func _read_save_file(file_name: String):
	var file_path: String = SAVE_DIR + file_name
	if not FileAccess.file_exists(file_path):
		return null
	var file := FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		push_error("Failed to open save file for reading: " + file_path)
		return null
	var json_str := file.get_as_text()
	file.close()
	if json_str.is_empty():
		push_error("Save file is empty: " + file_path)
		return null
	var parsed = JSON.parse_string(json_str)
	if not parsed is Dictionary:
		push_error("Failed to parse save file: " + file_path)
		return null
	var parsed_dict: Dictionary = parsed
	# Legacy saves written before versioning are plain payload dictionaries
	# (they carry their own gameplay "version" key, so the envelope is
	# identified by the "payload" key; any other shape is a malformed envelope).
	if not parsed_dict.has("payload"):
		return parsed_dict
	if not (parsed_dict.has("version") and parsed_dict.has("checksum")):
		push_error("Malformed save envelope: " + file_path)
		return null
	var version: int = int(parsed_dict.get("version", 0))
	if version > SAVE_VERSION:
		push_error("Save file requires newer game version (%d > %d): %s" % [version, SAVE_VERSION, file_path])
		return null
	if version < 1:
		push_error("Unsupported save version %d: %s" % [version, file_path])
		return null
	var payload = parsed_dict.get("payload")
	if not payload is Dictionary:
		push_error("Save payload is not a dictionary: " + file_path)
		return null
	var expected: String = str(parsed_dict.get("checksum", ""))
	if expected.is_empty():
		push_error("Save envelope has no checksum: " + file_path)
		return null
	if expected != _checksum(payload):
		push_error("Save file checksum mismatch (corrupted): " + file_path)
		return null
	return payload

func save_game(slot: int, data: Dictionary) -> bool:
	if slot < 0 or slot >= MAX_SLOTS:
		push_error("Invalid save slot: ", slot)
		return false
	var file_name: String = "slot_" + str(slot) + SAVE_EXTENSION
	if not _write_save_file(file_name, data):
		return false
	print("Game saved to slot ", slot)
	return true

func load_game(slot: int):
	if slot < 0 or slot >= MAX_SLOTS:
		push_error("Invalid save slot: ", slot)
		return null
	var file_name: String = "slot_" + str(slot) + SAVE_EXTENSION
	if not FileAccess.file_exists(SAVE_DIR + file_name):
		print("Save slot ", slot, " is empty")
		return null
	var data = _read_save_file(file_name)
	if data == null:
		return null
	print("Game loaded from slot ", slot)
	return data

func list_saves():
	var saves = []
	var dir = DirAccess.open(SAVE_DIR)
	if not dir:
		return saves

	dir.list_dir_begin()
	var file_name = dir.get_next()
	while file_name != "":
		if file_name.begins_with("slot_") and file_name.ends_with(SAVE_EXTENSION):
			var slot_str = file_name.trim_prefix("slot_").trim_suffix(SAVE_EXTENSION)
			if slot_str.is_valid_int():
				var slot = slot_str.to_int()
				var data = _read_save_file(file_name)
				if data is Dictionary:
					saves.append({
						"slot": slot,
						"player_name": data.get("player", {}).get("name", "Unknown"),
						"level": data.get("player", {}).get("level", 1),
						"map": data.get("map", "unknown"),
						"playtime": data.get("time", 0.0),
						"timestamp": FileAccess.get_modified_time(SAVE_DIR + file_name)
					})
		file_name = dir.get_next()
	dir.list_dir_end()

	saves.sort_custom(Callable(self, "_sort_by_timestamp_desc"))
	return saves

func _sort_by_timestamp_desc(a: Dictionary, b: Dictionary) -> int:
	return -1 if a.timestamp > b.timestamp else 1

func delete_save(slot: int) -> bool:
	if slot < 0 or slot >= MAX_SLOTS:
		return false
	var file_path = SAVE_DIR + "slot_" + str(slot) + SAVE_EXTENSION
	if FileAccess.file_exists(file_path):
		return _remove_save_file("slot_" + str(slot) + SAVE_EXTENSION)
	return false

## DirAccess.remove_absolute does not resolve user://, so delete through the
## opened save directory instead.
func _remove_save_file(file_name: String) -> bool:
	var dir = DirAccess.open(SAVE_DIR)
	if dir == null:
		return false
	return dir.remove(file_name) == OK

func quick_save() -> bool:
	var gm = get_node_or_null("/root/GameManager")
	if gm == null or not gm.has_method("get_save_data"):
		return false
	return _write_save_file(QUICKSAVE_FILE, gm.get_save_data())

func quick_load() -> bool:
	var gm = get_node_or_null("/root/GameManager")
	if gm == null or not gm.has_method("load_save_data"):
		return false
	var data = _read_save_file(QUICKSAVE_FILE)
	if data == null:
		return false
	gm.load_save_data(data)
	return true

func has_quick_save() -> bool:
	return FileAccess.file_exists(SAVE_DIR + QUICKSAVE_FILE)

func has_save(slot: int) -> bool:
	if slot < 0 or slot >= MAX_SLOTS:
		return false
	var file_path = SAVE_DIR + "slot_" + str(slot) + SAVE_EXTENSION
	return FileAccess.file_exists(file_path)

## Writes the autosave file. Pass the data explicitly (tests); otherwise the
## current GameManager state is saved. Kept apart from the manual slots.
func autosave(data: Dictionary = {}) -> bool:
	if data.is_empty():
		var gm = get_node_or_null("/root/GameManager")
		if gm == null or not gm.has_method("get_save_data"):
			return false
		data = gm.get_save_data()
	return _write_save_file(AUTOSAVE_FILE, data)

func has_autosave() -> bool:
	return FileAccess.file_exists(SAVE_DIR + AUTOSAVE_FILE)

func load_autosave():
	if not has_autosave():
		return null
	return _read_save_file(AUTOSAVE_FILE)

func delete_autosave() -> bool:
	if not has_autosave():
		return false
	return _remove_save_file(AUTOSAVE_FILE)
