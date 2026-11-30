@icon("res://addons/at-icons/node/speaker.svg")
class_name AudioPoolClass
extends Node

@export var max_2d_players: int = 32
@export var max_3d_players: int = 32
@export var max_ui_players: int = 16

var _pool_2d: Array[AudioStreamPlayer2D] = []
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _pool_ui: Array[AudioStreamPlayer] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_warmup_pools()

func _warmup_pools() -> void:
	for i in range(max_2d_players):
		var p = AudioStreamPlayer2D.new()
		p.name = "PoolPlayer2D_%d" % i
		p.bus = "Effects"
		add_child(p)
		_pool_2d.append(p)
		
	for i in range(max_3d_players):
		var p = AudioStreamPlayer3D.new()
		p.name = "PoolPlayer3D_%d" % i
		p.bus = "Effects"
		add_child(p)
		_pool_3d.append(p)

	for i in range(max_ui_players):
		var p = AudioStreamPlayer.new()
		p.name = "PoolPlayerUI_%d" % i
		p.bus = "UI"
		add_child(p)
		_pool_ui.append(p)

## Plays a 2D sound at a given world position
func play_2d(stream: AudioStream, global_pos: Vector2, bus: String = "Effects", volume_db: float = 0.0, pitch_scale: float = 1.0) -> AudioStreamPlayer2D:
	if not stream:
		return null
		
	var player = _get_available_2d()
	if not player:
		return null
		
	player.stream = stream
	player.global_position = global_pos
	player.bus = bus
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	player.play()
	return player

## Plays a 3D sound at a given world position
func play_3d(stream: AudioStream, global_pos: Vector3, bus: String = "Effects", volume_db: float = 0.0, pitch_scale: float = 1.0) -> AudioStreamPlayer3D:
	if not stream:
		return null
		
	var player = _get_available_3d()
	if not player:
		return null
		
	player.stream = stream
	player.global_position = global_pos
	player.bus = bus
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	player.play()
	return player

## Plays a 1D UI or non-positional sound
func play_ui(stream: AudioStream, bus: String = "UI", volume_db: float = 0.0, pitch_scale: float = 1.0) -> AudioStreamPlayer:
	if not stream:
		return null
		
	var player = _get_available_ui()
	if not player:
		return null
		
	player.stream = stream
	player.bus = bus
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	player.play()
	return player

func _get_available_2d() -> AudioStreamPlayer2D:
	for p in _pool_2d:
		if not p.playing:
			return p
	# Polyphony limit reached: reuse the first player or expand if under hard cap
	if _pool_2d.size() < max_2d_players * 2:
		var p = AudioStreamPlayer2D.new()
		p.name = "PoolPlayer2D_%d" % _pool_2d.size()
		add_child(p)
		_pool_2d.append(p)
		return p
	return _pool_2d[0]

func _get_available_3d() -> AudioStreamPlayer3D:
	for p in _pool_3d:
		if not p.playing:
			return p
	if _pool_3d.size() < max_3d_players * 2:
		var p = AudioStreamPlayer3D.new()
		p.name = "PoolPlayer3D_%d" % _pool_3d.size()
		add_child(p)
		_pool_3d.append(p)
		return p
	return _pool_3d[0]

func _get_available_ui() -> AudioStreamPlayer:
	for p in _pool_ui:
		if not p.playing:
			return p
	if _pool_ui.size() < max_ui_players * 2:
		var p = AudioStreamPlayer.new()
		p.name = "PoolPlayerUI_%d" % _pool_ui.size()
		add_child(p)
		_pool_ui.append(p)
		return p
	return _pool_ui[0]
