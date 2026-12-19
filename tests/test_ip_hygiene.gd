extends SceneTree
## IP hygiene gate (Phase A1, plan 2026-12-17-radzone-1.0.md).
## Scans runtime content for forbidden third-party tokens.
## Registry: docs/IP_REGISTRY.md.

const SCAN_DIRS: Array[String] = ["res://scripts", "res://data", "res://scenes", "res://assets"]
const SCAN_FILES: Array[String] = ["res://project.godot", "res://export_presets.cfg"]
const TEXT_EXTS: Array[String] = [".gd", ".json", ".tscn", ".tres"]
const FORBIDDEN_PATTERN: String = "(?i)(?:\\bcaps\\b|\\bstimpak\\b|rad[-_ ]?away|rad[-_ ]?x\\b|brotherhood|enclave|vault|necropolis|arroyo|far[ _-]?go\\b|\\bhub\\b|super[ _-]?mutant|\\bghouls?\\b|brahmin|radscorpion|\\bfloaters?\\b|\\bcentaurs?\\b|wanamingo|death[ _-]?claw|fallout|t-45|t-51|pip[-_ ]?boy|nuka|bottle[ _-]?caps?|microfusion|fusion[ _-]?(?:core|cell)|water[ _-]?chip|\\bgeck\\b|wasteland|shady[ _-]?sands|\\bncr\\b|new[ _-]?reno|new[ _-]?california|vault[ _-]?city|\\bmentats?\\b|\\bpsycho\\b|buffout|daytripper|day[ _-]?tripper|\\bjet\\b|stimmt|колпач|убежищ|некропол|арройо|фар[ _-]?го|\\bхаб\\b|пустош|чип|\\bгул[а-яё]*)"

var _passed: int = 0
var _failed: int = 0
var _rx: RegEx

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_rx = RegEx.new()
	var compile_err: int = _rx.compile(FORBIDDEN_PATTERN)
	_check("forbidden regex compiles", compile_err == OK)
	if compile_err != OK:
		_finish()
		return

	_check("pattern catches known IP token", _rx.search("Stimpak") != null and _rx.search("caps") != null and _rx.search("T-51b") != null)
	_check("pattern ignores canon tokens", _rx.search("stimshot") == null and _rx.search("scrip") == null and _rx.search("gecko") == null and _rx.search("GECKO") == null and _rx.search("rad_shield") == null and _rx.search("Bastion Mk II") == null)

	var files: Array[String] = []
	for f in SCAN_FILES:
		if FileAccess.file_exists(f):
			files.append(f)
	for d in SCAN_DIRS:
		_collect(d, files)

	var script_count: int = 0
	for f in files:
		if f.ends_with(".gd"):
			script_count += 1
	_check("runtime file set collected", files.size() > 100)
	_check("runtime scripts collected", script_count > 50)

	var violations: Array[String] = []
	for f in files:
		var text: String = FileAccess.get_file_as_string(f)
		if text.is_empty():
			continue
		var lines: PackedStringArray = text.split("\n")
		for i in lines.size():
			var m: RegExMatch = _rx.search(lines[i])
			if m != null:
				if violations.size() < 25:
					violations.append("%s:%d: %s" % [f, i + 1, m.get_string()])
	for v in violations:
		print("  IP violation: " + v)
	_check("no forbidden IP tokens in runtime content (files=%d)" % files.size(), violations.is_empty())
	_finish()

func _finish() -> void:
	var line: String
	if _failed == 0:
		line = "RESULT: ALL PASS (%d passed, 0 failed)" % _passed
	else:
		line = "RESULT: FAILURES (%d passed, %d failed)" % [_passed, _failed]
	print(line)
	quit(0 if _failed == 0 else 1)

func _check(label: String, ok: bool) -> void:
	if ok:
		_passed += 1
		print("  PASS " + label)
	else:
		_failed += 1
		print("  FAIL " + label)

func _collect(path: String, out: Array[String]) -> void:
	var d: DirAccess = DirAccess.open(path)
	if d == null:
		return
	d.list_dir_begin()
	var entry: String = d.get_next()
	while entry != "":
		if entry.begins_with(".") or entry == "__pycache__":
			entry = d.get_next()
			continue
		var full: String = path.path_join(entry)
		if d.current_is_dir():
			_collect(full, out)
		else:
			if _is_text(full):
				out.append(full)
		entry = d.get_next()
	d.list_dir_end()

func _is_text(path: String) -> bool:
	var lower: String = path.to_lower()
	for ext in TEXT_EXTS:
		if lower.ends_with(ext):
			return true
	return false
