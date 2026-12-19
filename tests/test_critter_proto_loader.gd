extends SceneTree

## Verifies CritterProtoLoader end to end: indexing by pid / msg_id / name, the
## fail-soft paths (missing file, malformed JSON, wrong shape) and the combat
## override mapping used by scripts/entities/npc.gd.
##
## The fixture is written to user:// so the test never depends on the licensed
## generated data being present (licensed_data/ is gitignored and CI will not
## have it).

const FIXTURE_PATH := "user://test_critter_protos_fixture.json"
const BROKEN_PATH := "user://test_critter_protos_broken.json"
const WRONG_SHAPE_PATH := "user://test_critter_protos_shape.json"
const MISSING_PATH := "user://test_critter_protos_absent_%d.json" % 987654321

var _passed := 0
var _failed := 0

func _check(label: String, ok: bool) -> void:
	if ok:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		print("FAIL: ", label)

func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		print("FAIL: cannot write ", path)
		return
	file.store_string(text)
	file.close()

func _fixture_text() -> String:
	var doc := {
		"source": "fixture.dat",
		"count": 2,
		"mismatches": {"hp": 0, "ap": 0},
		"protos": [
			{
				"pid": 0x0100003E,
				"pid_hex": "0x0100003E",
				"id": 62,
				"msg_id": 6200,
				"name": "Vic",
				"special": {
					"strength": 5, "perception": 6, "endurance": 4,
					"charisma": 6, "intelligence": 7, "agility": 6, "luck": 5
				},
				"hp": 28,
				"ap": 8,
				"ac": 6,
				"skills": [1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
				"skills_total": [50, 12, 12, 52, 42, 24, 26, 18, 23, 50, 18, 22, 28, 70, 30, 24, 25, 22],
				"skills_by_name": {"small_guns": 50, "melee_weapons": 42, "unarmed": 52}
			},
			{
				"pid": 0x01000011,
				"pid_hex": "0x01000011",
				"id": 17,
				"msg_id": 1700,
				"name": "Pack Ox",
				"special": {
					"strength": 4, "perception": 1, "endurance": 5,
					"charisma": 1, "intelligence": 1, "agility": 3, "luck": 5
				},
				"hp": 29,
				"ap": 6,
				"ac": 3,
				"skills": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
				"skills_total": [5, 0, 0, 30, 20, 0, 0, 5, 5, 10, 0, 10, 0, 0, 0, 0, 0, 0],
				"skills_by_name": {"small_guns": 5, "melee_weapons": 20, "unarmed": 30}
			}
		]
	}
	return JSON.stringify(doc)

func _initialize() -> void:
	await process_frame

	_write(FIXTURE_PATH, _fixture_text())
	_write(BROKEN_PATH, "{\"protos\": [ {\"pid\": 16777278,,, ")
	_write(WRONG_SHAPE_PATH, "{\"unrelated\": 1}")

	# --- happy path ---------------------------------------------------------
	var loader := CritterProtoLoader.new().load_from(FIXTURE_PATH)
	_check("fixture loaded", not loader.is_empty())
	_check("fixture count is 2", loader.count() == 2)
	_check("fixture source recorded", loader.get_source() == FIXTURE_PATH)

	var vic: Dictionary = loader.get_proto_by_pid(0x0100003E)
	_check("lookup by pid", not vic.is_empty())
	_check("pid lookup returns Vic", str(vic.get("name", "")) == "Vic")
	_check("Vic hp from proto", int(vic.get("hp", 0)) == 28)
	_check("Vic ap from proto", int(vic.get("ap", 0)) == 8)
	_check("Vic ac from proto", int(vic.get("ac", 0)) == 6)

	var vic_by_msg: Dictionary = loader.get_proto_by_msg_id(6200)
	_check("lookup by msg_id", not vic_by_msg.is_empty())
	_check("msg_id lookup matches pid lookup", int(vic_by_msg.get("pid", 0)) == 0x0100003E)

	var pack_ox_by_name: Dictionary = loader.get_proto_by_name("pack ox")
	_check("lookup by name is case-insensitive", int(pack_ox_by_name.get("pid", 0)) == 0x01000011)

	_check("unknown pid returns {}", loader.get_proto_by_pid(0x0100FFFF).is_empty())
	_check("zero pid returns {}", loader.get_proto_by_pid(0).is_empty())
	_check("unknown msg_id returns {}", loader.get_proto_by_msg_id(999999).is_empty())
	_check("unknown name returns {}", loader.get_proto_by_name("nobody").is_empty())

	# find_proto priority: pid wins, then msg_id, then name.
	var found: Dictionary = loader.find_proto(0x01000011, 6200, "Vic")
	_check("find_proto prefers pid", int(found.get("pid", 0)) == 0x01000011)
	found = loader.find_proto(0, 6200, "Pack Ox")
	_check("find_proto falls back to msg_id", int(found.get("pid", 0)) == 0x0100003E)
	found = loader.find_proto(0, 0, "Pack Ox")
	_check("find_proto falls back to name", int(found.get("pid", 0)) == 0x01000011)
	_check("find_proto with nothing known returns {}", loader.find_proto().is_empty())

	# --- combat overrides ---------------------------------------------------
	var overrides: Dictionary = loader.build_combat_overrides(vic)
	_check("overrides carry hp/ap/ac",
		int(overrides.get("hp", 0)) == 28 and int(overrides.get("ap", 0)) == 8 and int(overrides.get("ac", 0)) == 6)
	var mapped_stats: Dictionary = overrides.get("stats", {})
	_check("SPECIAL mapped to NPC stat keys",
		int(mapped_stats.get("might", 0)) == 5
		and int(mapped_stats.get("awareness", 0)) == 6
		and int(mapped_stats.get("vigor", 0)) == 4
		and int(mapped_stats.get("presence", 0)) == 6
		and int(mapped_stats.get("intellect", 0)) == 7
		and int(mapped_stats.get("dexterity", 0)) == 6
		and int(mapped_stats.get("fortune", 0)) == 5)
	var mapped_skills: Dictionary = overrides.get("skills", {})
	_check("skill values come from skills_by_name",
		int(mapped_skills.get("small_guns", 0)) == 50
		and int(mapped_skills.get("melee_weapons", 0)) == 42
		and int(mapped_skills.get("unarmed", 0)) == 52)
	_check("empty proto yields no overrides", loader.build_combat_overrides({}).is_empty())

	# --- fail-soft paths ----------------------------------------------------
	var missing := CritterProtoLoader.new().load_from(MISSING_PATH)
	_check("missing file loads empty", missing.is_empty())
	_check("missing file source is empty", missing.get_source() == "")
	_check("missing file count is 0", missing.count() == 0)
	_check("missing file lookups return {}", missing.find_proto(0x0100003E, 6200, "Vic").is_empty())

	var broken := CritterProtoLoader.new().load_from(BROKEN_PATH)
	_check("malformed JSON loads empty", broken.is_empty())
	_check("malformed JSON does not crash lookups", broken.get_proto_by_pid(0x0100003E).is_empty())

	var wrong_shape := CritterProtoLoader.new().load_from(WRONG_SHAPE_PATH)
	_check("unexpected document shape loads empty", wrong_shape.is_empty())

	# No path at all: discovery runs against the real project paths, which may
	# legitimately hold the licensed data - either outcome must be non-crashing.
	var discovered := CritterProtoLoader.new().load_from()
	_check("discovery never crashes", discovered != null)
	print("DISCOVERY: ", JSON.stringify(discovered.get_summary()))

	# --- npc.gd integration -------------------------------------------------
	var npc_script = load("res://scripts/entities/npc.gd")
	_check("npc.gd loads", npc_script != null)
	if npc_script != null:
		_check("npc.gd exposes critter_pid", _has_property(npc_script, "critter_pid"))
		_check("npc.gd exposes critter_msg_id", _has_property(npc_script, "critter_msg_id"))

		# Point the NPC's static prototype table at the fixture so the check is
		# independent of the licensed data actually being installed.
		npc_script._critter_proto_table = loader
		var npc = npc_script.new()
		if npc != null:
			npc.npc_name = "Vic"
			npc.critter_pid = 0x0100003E
			npc.critter_msg_id = 6200
			var combatant: Dictionary = npc.build_combatant()
			_check("npc combatant hp comes from proto", int(combatant.get("hp", 0)) == 28)
			_check("npc combatant max_hp matches hp", int(combatant.get("max_hp", 0)) == 28)
			_check("npc combatant ap comes from proto", int(combatant.get("ap", 0)) == 8)
			_check("npc combatant ac comes from proto", int(combatant.get("ac", -1)) == 6)
			_check("npc combatant critter_pid recorded", int(combatant.get("critter_pid", 0)) == 0x0100003E)
			var cstats: Dictionary = combatant.get("stats", {})
			_check("npc combatant SPECIAL replaced",
				int(cstats.get("might", 0)) == 5 and int(cstats.get("intellect", 0)) == 7)
			var cskills: Dictionary = combatant.get("skills", {})
			_check("npc combatant skills come from proto",
				int(cskills.get("small_guns", 0)) == 50
				and int(cskills.get("melee", 0)) == 42
				and int(cskills.get("unarmed", 0)) == 52)

			# No prototype match -> the exported fallbacks must survive intact.
			npc.critter_pid = 0
			npc.critter_msg_id = 0
			npc.npc_name = "Nobody At All"
			var fallback: Dictionary = npc.build_combatant()
			_check("no proto keeps fallback hp", int(fallback.get("hp", 0)) == 20)
			_check("no proto keeps fallback ap", int(fallback.get("ap", 0)) == 7)
			_check("no proto keeps fallback skills", int((fallback.get("skills", {}) as Dictionary).get("small_guns", 0)) == 40)
			_check("no proto omits ac", not fallback.has("ac"))
			npc.free()
		npc_script._critter_proto_table = null

	DirAccess.remove_absolute(ProjectSettings.globalize_path(FIXTURE_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BROKEN_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(WRONG_SHAPE_PATH))

	print("RESULT: ", "ALL PASS" if _failed == 0 else "FAIL", " (", _passed, " passed, ", _failed, " failed)")
	quit(0 if _failed == 0 else 1)

func _has_property(script: Script, property_name: String) -> bool:
	for info in script.get_script_property_list():
		if str(info.get("name", "")) == property_name:
			return true
	return false
