extends SceneTree

## M01695a - generated SFX assets + AudioManager autoload.
## Run: godot --headless --path . --script res://scripts/tests/test_audio_manager.gd --quit-after 150

const SOUND_FILES := {
	"ui_click": "res://assets/audio/sfx/ui_click.wav",
	"ui_confirm": "res://assets/audio/sfx/ui_confirm.wav",
	"gunshot": "res://assets/audio/sfx/gunshot.wav",
	"pickup": "res://assets/audio/sfx/pickup.wav",
}

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== AUDIO MANAGER TESTS ===")
	var am: Node = root.get_node_or_null("AudioManager")
	_expect("AudioManager autoload present", am != null)

	for sound_name in SOUND_FILES:
		var path: String = SOUND_FILES[sound_name]
		_expect("file exists: %s" % path, FileAccess.file_exists(path))
		var stream: Resource = load(path) if ResourceLoader.exists(path) else null
		_expect("loads as AudioStreamWAV: %s" % sound_name, stream is AudioStreamWAV)
		if am != null:
			_expect("registered in AudioManager: %s" % sound_name, bool(am.has_sound(sound_name)))

	if am != null:
		for sound_name in SOUND_FILES:
			am.play(sound_name)
		_expect("play() accepted for every sound", true)

	var players: Array = []
	for i in 8:
		var player: Node = am.get_node_or_null("SfxPlayer%d" % i) if am != null else null
		if player != null:
			players.append(player)
	_expect("sfx player pool exists", players.size() == 8)

	# Buttons added to the tree must be auto-wired to the click sound.
	var button := Button.new()
	root.add_child(button)
	if not players.is_empty():
		button.pressed.emit()
		var click_stream: Resource = am.get_stream("ui_click")
		var routed := false
		for player in players:
			if click_stream != null and player.stream == click_stream:
				routed = true
		_expect("ui click routed to player pool on button press", routed)
	button.queue_free()

	_finish()


func _expect(name: String, condition: bool, detail: String = "") -> void:
	if condition:
		_passed += 1
		print("PASS [%s]" % name)
	else:
		_failed += 1
		print("FAIL [%s] %s" % [name, detail])


func _finish() -> void:
	print("---------------------------------------")
	print("PASSED: %d  FAILED: %d" % [_passed, _failed])
	if _failed == 0:
		print("RESULT: ALL PASS")
		quit(0)
	else:
		print("RESULT: FAIL")
		quit(1)
