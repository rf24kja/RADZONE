extends Node
## Global SFX player. Generated WAV assets live in assets/audio/sfx/.
## UI clicks are wired automatically for every BaseButton added to the tree.

const SOUNDS := {
	"ui_click": "res://assets/audio/sfx/ui_click.wav",
	"ui_confirm": "res://assets/audio/sfx/ui_confirm.wav",
	"gunshot": "res://assets/audio/sfx/gunshot.wav",
	"pickup": "res://assets/audio/sfx/pickup.wav",
}

const PLAYER_POOL_SIZE := 8

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player := 0


func _ready() -> void:
	for sound_name in SOUNDS:
		var path: String = SOUNDS[sound_name]
		if ResourceLoader.exists(path):
			var stream := load(path)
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
