@icon("res://addons/at-icons/node/speaker.svg")
class_name MusicManagerClass
extends Node

enum MusicState {
	AMBIENT,
	COMBAT,
	VICTORY,
	BOSS,
	CUSTOM
}

@export var default_fade_duration: float = 1.0

var _player_a: AudioStreamPlayer
var _player_b: AudioStreamPlayer
var _active_player: AudioStreamPlayer = null
var _current_tween: Tween = null

var _ambience_player_a: AudioStreamPlayer
var _ambience_player_b: AudioStreamPlayer
var _active_ambience_player: AudioStreamPlayer = null
var _ambience_tween: Tween = null

var _state_tracks: Dictionary = {}
var current_state: MusicState = MusicState.AMBIENT

signal music_state_changed(old_state: MusicState, new_state: MusicState)
signal track_started(stream: AudioStream)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	
	_player_a = AudioStreamPlayer.new()
	_player_a.name = "MusicPlayerA"
	_player_a.bus = "Music"
	add_child(_player_a)
	
	_player_b = AudioStreamPlayer.new()
	_player_b.name = "MusicPlayerB"
	_player_b.bus = "Music"
	add_child(_player_b)
	
	_ambience_player_a = AudioStreamPlayer.new()
	_ambience_player_a.name = "AmbiencePlayerA"
	_ambience_player_a.bus = "Effects"
	add_child(_ambience_player_a)
	
	_ambience_player_b = AudioStreamPlayer.new()
	_ambience_player_b.name = "AmbiencePlayerB"
	_ambience_player_b.bus = "Effects"
	add_child(_ambience_player_b)

## Registers a track for dynamic state switching
func register_state_track(state: MusicState, stream: AudioStream) -> void:
	_state_tracks[state] = stream

## Switches dynamic music state and crossfades to registered track
func set_music_state(new_state: MusicState, fade_time: float = -1.0) -> void:
	if current_state == new_state and _active_player and _active_player.playing:
		return
	
	var old_state = current_state
	current_state = new_state
	music_state_changed.emit(old_state, new_state)
	
	if _state_tracks.has(new_state):
		var track: AudioStream = _state_tracks[new_state]
		play_track(track, fade_time)
	else:
		push_warning("No music track registered for state: %s" % MusicState.keys()[new_state])

## Smoothly crossfades between current track and incoming track
func play_track(stream: AudioStream, fade_time: float = -1.0, target_volume_db: float = 0.0) -> void:
	if not stream:
		stop_music(fade_time)
		return
		
	var duration = default_fade_duration if fade_time < 0.0 else fade_time
	
	var incoming_player: AudioStreamPlayer
	var outgoing_player: AudioStreamPlayer
	
	if _active_player == _player_a:
		incoming_player = _player_b
		outgoing_player = _player_a
	else:
		incoming_player = _player_a
		outgoing_player = _player_b
	
	# If the same stream is already playing on active player, keep it
	if _active_player and _active_player.playing and _active_player.stream == stream:
		return
		
	if _current_tween and _current_tween.is_valid():
		_current_tween.kill()
		
	incoming_player.stream = stream
	incoming_player.volume_db = -80.0
	incoming_player.play()
	
	_current_tween = create_tween().set_parallel(true)
	_current_tween.tween_property(incoming_player, "volume_db", target_volume_db, duration)
	
	if outgoing_player and outgoing_player.playing:
		_current_tween.tween_property(outgoing_player, "volume_db", -80.0, duration)
		_current_tween.chain().tween_callback(outgoing_player.stop)
		
	_active_player = incoming_player
	track_started.emit(stream)

## Fades out all background music
func stop_music(fade_time: float = -1.0) -> void:
	var duration = default_fade_duration if fade_time < 0.0 else fade_time
	if _current_tween and _current_tween.is_valid():
		_current_tween.kill()
		
	if _active_player and _active_player.playing:
		var player_to_stop = _active_player
		_current_tween = create_tween()
		_current_tween.tween_property(player_to_stop, "volume_db", -80.0, duration)
		_current_tween.tween_callback(player_to_stop.stop)
		_active_player = null

## Smoothly crossfades ambience audio stream
func play_ambience(stream: AudioStream, fade_time: float = -1.0, target_volume_db: float = 0.0) -> void:
	if not stream:
		stop_ambience(fade_time)
		return
		
	var duration = default_fade_duration if fade_time < 0.0 else fade_time
	var incoming = _ambience_player_b if _active_ambience_player == _ambience_player_a else _ambience_player_a
	var outgoing = _active_ambience_player
	
	if _ambience_tween and _ambience_tween.is_valid():
		_ambience_tween.kill()
		
	incoming.stream = stream
	incoming.volume_db = -80.0
	incoming.play()
	
	_ambience_tween = create_tween().set_parallel(true)
	_ambience_tween.tween_property(incoming, "volume_db", target_volume_db, duration)
	
	if outgoing and outgoing.playing:
		_ambience_tween.tween_property(outgoing, "volume_db", -80.0, duration)
		_ambience_tween.chain().tween_callback(outgoing.stop)
		
	_active_ambience_player = incoming

## Fades out ambience
func stop_ambience(fade_time: float = -1.0) -> void:
	var duration = default_fade_duration if fade_time < 0.0 else fade_time
	if _ambience_tween and _ambience_tween.is_valid():
		_ambience_tween.kill()
		
	if _active_ambience_player and _active_ambience_player.playing:
		var p = _active_ambience_player
		_ambience_tween = create_tween()
		_ambience_tween.tween_property(p, "volume_db", -80.0, duration)
		_ambience_tween.tween_callback(p.stop)
		_active_ambience_player = null
