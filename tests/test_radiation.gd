extends SceneTree

## Radiation rules (fallout2-ce critter.cc) and CharacterSystem integration.
## Run: godot --headless --path . --script tests/test_radiation.gd --quit-after 300

var _passed: int = 0
var _failed: int = 0
var _cs: Node = null
var _backup: Dictionary = {}

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	print("=== RADIATION TESTS ===")
	_test_levels()
	_test_penalties()
	_test_endurance_roll()
	_test_character_system()
	print("Passed: %d Failed: %d" % [_passed, _failed])
	if _failed == 0:
		print("RESULT: ALL PASS")
	else:
		print("RESULT: FAIL")
	quit(0 if _failed == 0 else 1)

func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		print("FAIL ", label, "" if detail.is_empty() else " -> " + detail)

func _test_levels() -> void:
	var cases := {
		0: 0, 99: 0, 100: 1, 199: 1, 200: 2, 399: 2,
		400: 3, 599: 3, 600: 4, 999: 4, 1000: 5, 5000: 5,
	}
	for rads in cases:
		var level: int = RadiationSystem.get_level(rads)
		_check("level(%d) = %d" % [rads, cases[rads]], level == cases[rads], str(level))

func _test_penalties() -> void:
	var none: Dictionary = RadiationSystem.get_penalties(RadiationSystem.LEVEL_NONE)
	var none_zero := true
	for v in none.values():
		if int(v) != 0:
			none_zero = false
	_check("NONE has no penalties", none_zero)
	var minor: Dictionary = RadiationSystem.get_penalties(RadiationSystem.LEVEL_MINOR)
	_check("MINOR: STR -1 only", minor["strength"] == -1 and minor["agility"] == 0 and minor["hit_points"] == 0)
	var advanced: Dictionary = RadiationSystem.get_penalties(RadiationSystem.LEVEL_ADVANCED)
	_check("ADVANCED table", advanced["strength"] == -1 and advanced["agility"] == -1 and advanced["healing_rate"] == -3)
	var critical: Dictionary = RadiationSystem.get_penalties(RadiationSystem.LEVEL_CRITICAL)
	_check("CRITICAL table", critical["strength"] == -2 and critical["endurance"] == -1 and critical["agility"] == -2 and critical["hit_points"] == -5 and critical["healing_rate"] == -5)
	var deadly: Dictionary = RadiationSystem.get_penalties(RadiationSystem.LEVEL_DEADLY)
	_check("DEADLY table", deadly["strength"] == -4 and deadly["agility"] == -5 and deadly["hit_points"] == -15 and deadly["healing_rate"] == -10)
	var fatal: Dictionary = RadiationSystem.get_penalties(RadiationSystem.LEVEL_FATAL)
	_check("FATAL table", fatal["strength"] == -6 and fatal["perception"] == -5 and fatal["endurance"] == -5 and fatal["charisma"] == -5 and fatal["intelligence"] == -3 and fatal["agility"] == -6 and fatal["hit_points"] == -20 and fatal["healing_rate"] == -10)

func _test_endurance_roll() -> void:
	_check("END modifier NONE +2", RadiationSystem.get_endurance_modifier(0) == 2)
	_check("END modifier FATAL -8", RadiationSystem.get_endurance_modifier(5) == -8)
	_check("END 5 MINOR roll 5 succeeds", RadiationSystem.endurance_check_succeeds(5, 1, 5))
	_check("END 5 MINOR roll 6 fails", not RadiationSystem.endurance_check_succeeds(5, 1, 6))
	_check("END 10 FATAL roll 2 succeeds", RadiationSystem.endurance_check_succeeds(10, 5, 2))
	_check("END 10 FATAL roll 3 fails", not RadiationSystem.endurance_check_succeeds(10, 5, 3))
	_check("failed check raises level", RadiationSystem.get_checked_level(150, 5, 10) == 2)
	_check("successful check keeps level", RadiationSystem.get_checked_level(150, 5, 1) == 1)

func _test_character_system() -> void:
	_cs = root.get_node_or_null("CharacterSystem")
	_check("CharacterSystem autoload present", _cs != null)
	if _cs == null:
		return
	_backup = _cs.character_data.duplicate(true)
	_cs.character_data["radiation"] = 0
	_cs._recalculate_all()
	var base_carry := int(_cs.character_data.derived.get("carry_weight", 0))
	var base_hp := int(_cs.character_data.derived.get("max_hp", 0))
	var base_healing := int(_cs.character_data.derived.get("healing_rate", 0))
	var base_melee := int(_cs.character_data.skills.get("melee", 0))

	_cs.add_radiation(150)
	_check("level from stored rads", _cs.get_radiation_level() == 1)
	_check("MINOR: melee skill drops", int(_cs.character_data.skills.get("melee", 0)) < base_melee)
	_check("MINOR: max HP unchanged", int(_cs.character_data.derived.get("max_hp", 0)) == base_hp)
	_check("MINOR: base SPECIAL unchanged", int(_cs.character_data.special.get("might", 5)) == 5)
	# Carry weight is derived from BASE might in this project (Small Frame rule),
	# so radiation never changes it; recorded as a known behavior.
	_check("MINOR: carry unchanged (base-might formula)", int(_cs.character_data.derived.get("carry_weight", 0)) == base_carry)

	_cs.add_radiation(250)
	_check("CRITICAL at 400 rads", _cs.get_radiation_level() == 3)
	_check("CRITICAL: max HP -5", int(_cs.character_data.derived.get("max_hp", 0)) == base_hp - 5)
	_check("CRITICAL: healing -5", int(_cs.character_data.derived.get("healing_rate", 0)) == maxi(0, base_healing - 5))
	_check("CRITICAL: melee drops further", int(_cs.character_data.skills.get("melee", 0)) < base_melee)
	_check("not fatal at CRITICAL", not _cs.is_radiation_fatal())

	_cs.add_radiation(600)
	_check("FATAL at 1000 rads", _cs.get_radiation_level() == 5)
	_check("fatal with might 5", _cs.is_radiation_fatal())

	_cs.heal_radiation(1000)
	_check("healed to zero", int(_cs.character_data.get("radiation", -1)) == 0)
	_check("carry restored", int(_cs.character_data.derived.get("carry_weight", 0)) == base_carry)
	_check("max HP restored", int(_cs.character_data.derived.get("max_hp", 0)) == base_hp)
	_check("melee restored", int(_cs.character_data.skills.get("melee", 0)) == base_melee)

	_cs.heal_radiation(50)
	_check("heal clamps at zero", int(_cs.character_data.get("radiation", -1)) == 0)

	_cs.character_data = _backup
	_cs._recalculate_all()
