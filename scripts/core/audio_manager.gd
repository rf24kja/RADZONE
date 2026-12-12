extends Node
## Global SFX player. Generated WAV assets live in assets/audio/sfx/.
## Original Fallout 2 sounds (decoded to WAV from licensed data) override them when present.
## UI clicks are wired automatically for every BaseButton added to the tree.

const SOUNDS := {
	"ui_click": "res://assets/audio/sfx/ui_click.wav",
	"ui_confirm": "res://assets/audio/sfx/ui_confirm.wav",
	"gunshot": "res://assets/audio/sfx/gunshot.wav",
	"pickup": "res://assets/audio/sfx/pickup.wav",
}

## Logical sound -> original Fallout 2 ACM base name.
const ORIGINAL_NAMES := {
	"ui_click": "ICSXXXX1",
	"ui_confirm": "IACCUXX1",
	"gunshot": "PISTOL",
	"pickup": "IPICKUP1",
}

## Directories searched for original decoded WAV files (licensed data, never committed).
const ORIGINAL_SFX_DIRS := [
	"res://licensed_data/generated/sound/SFX/",
	"user://fallout2_data/sound/SFX/",
]

const PLAYER_POOL_SIZE := 8

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player := 0


func _ready() -> void:
	for sound_name in SOUNDS:
		var stream := _load_original(sound_name)
		if stream == null:
			var path: String = SOUNDS[sound_name]
			if ResourceLoader.exists(path):
				stream = load(path)
		if stream != null:
			_streams[sound_name] = stream
	for i in PLAYER_POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.name = "SfxPlayer%d" % i
		add_child(player)
		_players.append(player)
	get_tree().node_added.connect(_on_node_added)
	_wire_existing_buttons(get_tree().root)


func play(sound_name: String, volume_db: float = 0.0) -> void:
	if not _streams.has(sound_name) or _players.is_empty():
		return
	var player: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	player.stream = _streams[sound_name]
	player.volume_db = volume_db
	player.play()


func has_sound(sound_name: String) -> bool:
	return _streams.has(sound_name)


func get_stream(sound_name: String) -> AudioStream:
	return _streams.get(sound_name) as AudioStream


func has_original(sound_name: String) -> bool:
	return _load_original(sound_name) != null


func _load_original(sound_name: String) -> AudioStream:
	if not ORIGINAL_NAMES.has(sound_name):
		return null
	var base: String = ORIGINAL_NAMES[sound_name]
	for dir in ORIGINAL_SFX_DIRS:
		var path: String = dir + base + ".wav"
		if FileAccess.file_exists(path):
			return _load_wav_file(path)
	return null


## Minimal PCM WAV parser for files that are not imported as Godot resources.
func _load_wav_file(path: String) -> AudioStreamWAV:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	if file.get_buffer(4).get_string_from_ascii() != "RIFF":
		return null
	file.get_32() # file size
	if file.get_buffer(4).get_string_from_ascii() != "WAVE":
		return null
	var stream := AudioStreamWAV.new()
	var have_format := false
	while file.get_position() + 8 <= file.get_length():
		var chunk_id := file.get_buffer(4).get_string_from_ascii()
		var chunk_size := file.get_32()
		var next := file.get_position() + chunk_size + (chunk_size % 2)
		if chunk_id == "fmt ":
			var audio_format := file.get_16()
			var channels := file.get_16()
			var sample_rate := file.get_32()
			file.get_32() # byte rate
			file.get_16() # block align
			var bits := file.get_16()
			if audio_format != 1 or (bits != 8 and bits != 16):
				return null
			stream.format = AudioStreamWAV.FORMAT_16_BITS if bits == 16 else AudioStreamWAV.FORMAT_8_BITS
			stream.mix_rate = sample_rate
			stream.stereo = channels == 2
			have_format = true
		elif chunk_id == "data":
			if not have_format:
				return null
			stream.data = file.get_buffer(chunk_size)
			return stream
		file.seek(next)
	return null


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		_wire_button(node)


func _wire_existing_buttons(node: Node) -> void:
	if node is BaseButton:
		_wire_button(node)
	for child in node.get_children():
		_wire_existing_buttons(child)


func _wire_button(button: BaseButton) -> void:
	if button.has_meta("no_click_sound") or button.pressed.is_connected(_play_ui_click):
		return
	button.pressed.connect(_play_ui_click)


func _play_ui_click() -> void:
	play("ui_click")
