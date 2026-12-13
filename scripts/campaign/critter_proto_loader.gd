class_name CritterProtoLoader
extends RefCounted

## Optional adapter for licensed_data/generated/critter_protos.json.
##
## The JSON is produced by `scripts/tools/gen_critter_protos.py`, which pulls
## `proto\critters\*.pro` out of the retail master.dat and parses the original
## big-endian prototype records. It lives in a GITIGNORED directory, so it may
## simply not exist: every entry point here is fail-soft and returns empty
## collections instead of pushing an error.
##
## Lookup keys, in the order NPCs use them:
##   pid     - full object id (0x01000000 | critter_id), authoritative
##   msg_id  - the display-name id the engine uses (critter_id * 100)
##   name    - message-table name, case-insensitive, last resort only
##
## Record shape (subset of what the generator writes):
##   { "pid": 16777278, "msg_id": 6200, "name": "Vic",
##     "special": {"strength": 5, ..., "luck": 5},
##     "hp": 28, "ap": 8, "ac": 6,
##     "skills": [0, ...], "skills_total": [50, ...],
##     "skills_by_name": {"small_guns": 50, ...} }

## Packaged copy of the generated data (gitignored, bundled at build time).
const DEFAULT_PATH := "res://licensed_data/generated/critter_protos.json"
## Same data staged under user:// by a dev run of the generator.
const FALLBACK_USER_PATH := "user://fallout2_data/critter_protos.json"

## Mapping from proto SPECIAL keys to the stat keys used by NpcCombatant NPCs
## (`stats` dictionaries in scripts/entities/npc.gd use these short names).
const SPECIAL_TO_NPC_STAT := {
	"strength": "might",
	"perception": "awareness",
	"endurance": "vigor",
	"charisma": "presence",
	"intelligence": "intellect",
	"agility": "dexterity",
	"luck": "fortune",
}

## Where the last successful load actually read from ("" when unavailable).
var _source: String = ""
var _by_pid: Dictionary = {}
var _by_msg_id: Dictionary = {}
var _by_name: Dictionary = {}
var _records: int = 0


## Load the prototype table. `path` overrides discovery entirely (used by tests
## and by callers that stage the JSON somewhere unusual). Returns self so the
## call can be chained: `var protos := CritterProtoLoader.new().load_from()`.
func load_from(path: String = "") -> CritterProtoLoader:
	_reset()
	var candidates: Array[String] = []
	if not path.strip_edges().is_empty():
		candidates.append(path)
	else:
		candidates.append(DEFAULT_PATH)
		candidates.append(FALLBACK_USER_PATH)

	for candidate in candidates:
		if not FileAccess.file_exists(candidate):
			continue
		var parsed: Variant = _read_json(candidate)
		if parsed == null:
			# Malformed JSON is treated exactly like a missing file: the game
			# keeps its built-in fallback combat stats.
			continue
		var records := _extract_records(parsed)
		if records.is_empty():
			continue
		_index_records(records)
		if _records > 0:
			_source = candidate
			break
	return self


## True when no usable prototype could be loaded.
func is_empty() -> bool:
	return _records == 0


func count() -> int:
	return _records


func get_source() -> String:
	return _source


## Prototype keyed by the full pid (0x01000000 | critter id).
func get_proto_by_pid(pid: int) -> Dictionary:
	if pid <= 0:
		return {}
	return _by_pid.get(pid, {})


## Prototype keyed by the engine message id (critter id * 100).
func get_proto_by_msg_id(msg_id: int) -> Dictionary:
	if msg_id <= 0:
		return {}
	return _by_msg_id.get(msg_id, {})


## Prototype keyed by message-table display name (case-insensitive).
func get_proto_by_name(display_name: String) -> Dictionary:
	var key := display_name.strip_edges().to_lower()
	if key.is_empty():
		return {}
	return _by_name.get(key, {})


## Best-effort lookup the combat code uses: pid first, then msg_id, then name.
## Returns {} when nothing matches, so callers can keep their own defaults.
func find_proto(pid: int = 0, msg_id: int = 0, display_name: String = "") -> Dictionary:
	var proto := get_proto_by_pid(pid)
	if not proto.is_empty():
		return proto
	proto = get_proto_by_msg_id(msg_id)
	if not proto.is_empty():
		return proto
	return get_proto_by_name(display_name)


## Combat-relevant values of a prototype, already renamed to NPC stat keys.
## Missing fields stay absent so callers can decide what to keep.
func build_combat_overrides(proto: Dictionary) -> Dictionary:
	var overrides: Dictionary = {}
	if proto.is_empty():
		return overrides
	var special: Variant = proto.get("special")
	if special is Dictionary and not (special as Dictionary).is_empty():
		var mapped: Dictionary = {}
		for proto_key in SPECIAL_TO_NPC_STAT.keys():
			if (special as Dictionary).has(proto_key):
				mapped[String(SPECIAL_TO_NPC_STAT[proto_key])] = int((special as Dictionary)[proto_key])
		if not mapped.is_empty():
			overrides["stats"] = mapped
	var hp := int(proto.get("hp", 0))
	if hp > 0:
		overrides["hp"] = hp
	var ap := int(proto.get("ap", 0))
	if ap > 0:
		overrides["ap"] = ap
	var ac := int(proto.get("ac", 0))
	if ac > 0:
		overrides["ac"] = ac

	# Prefer the final skill values (default + stat modifier + base points,
	# capped at 300) because that is what the original engine shows in game.
	var skills: Variant = proto.get("skills_by_name")
	var skill_source := {}
	if skills is Dictionary and not (skills as Dictionary).is_empty():
		skill_source = skills
	elif proto.get("skills_total") is Array:
		var names := ["small_guns", "big_guns", "energy_weapons", "unarmed",
			"melee_weapons", "throwing", "first_aid", "doctor", "sneak",
			"lockpick", "steal", "traps", "science", "repair", "speech",
			"barter", "gambling", "outdoorsman"]
		var totals: Array = proto["skills_total"]
		for index in range(mini(names.size(), totals.size())):
			skill_source[names[index]] = int(totals[index])
	if not skill_source.is_empty():
		overrides["skills"] = skill_source
	return overrides


func get_summary() -> Dictionary:
	return {
		"loaded": _records > 0,
		"source": _source,
		"count": _records,
		"by_pid": _by_pid.size(),
		"by_msg_id": _by_msg_id.size(),
		"by_name": _by_name.size(),
	}


# --- internals ---------------------------------------------------------------


func _reset() -> void:
	_source = ""
	_by_pid.clear()
	_by_msg_id.clear()
	_by_name.clear()
	_records = 0


## Parse a JSON file; returns null for unreadable or malformed input.
func _read_json(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var text := file.get_as_text()
	file.close()
	if text.strip_edges().is_empty():
		return null
	var json := JSON.new()
	if json.parse(text) != OK:
		return null
	return json.data


## Accept either a top-level Array of records or a document whose "protos" key
## holds one (the generator writes the latter).
static func _extract_records(parsed: Variant) -> Array:
	if parsed is Array:
		return parsed
	if parsed is Dictionary:
		var doc: Dictionary = parsed
		for key in ["protos", "records", "data", "items", "critters"]:
			var value: Variant = doc.get(key)
			if value is Array:
				return value
	return []


func _index_records(records: Array) -> void:
	for entry in records:
		if not (entry is Dictionary):
			continue
		var record: Dictionary = entry
		var pid := int(record.get("pid", 0))
		if pid <= 0:
			# Fall back to deriving the pid from a bare critter id.
			var raw_id := int(record.get("id", 0))
			if raw_id <= 0:
				continue
			pid = 0x01000000 | raw_id
		_by_pid[pid] = record
		var msg_id := int(record.get("msg_id", 0))
		if msg_id > 0 and not _by_msg_id.has(msg_id):
			_by_msg_id[msg_id] = record
		var display_name := String(record.get("name", "")).strip_edges().to_lower()
		if not display_name.is_empty() and not _by_name.has(display_name):
			_by_name[display_name] = record
		_records += 1
