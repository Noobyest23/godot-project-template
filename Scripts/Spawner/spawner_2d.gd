@icon("res://addons/at-icons/node2d/emitter.svg")
class_name Spawner2D
extends Node2D

enum SpawnMode {
	MANUAL,
	INTERVAL,
	WAVE
}

@export var spawn_on: Node
@export var scene: PackedScene
@export var force_readable_name: bool = false

@export_category("Spawning Mode")
@export var spawn_mode: SpawnMode = SpawnMode.MANUAL
@export var auto_start: bool = false

@export_category("Interval Settings")
@export var interval: float = 2.0
@export var max_interval_spawns: int = 0

@export_category("Wave Settings")
@export var total_waves: int = 3
@export var spawns_per_wave: int = 5
@export var time_between_wave_spawns: float = 0.5
@export var time_between_waves: float = 4.0

var is_active: bool = false
var current_wave: int = 0
var total_spawned_count: int = 0

var _timer: float = 0.0
var _wave_spawn_count: int = 0
var _is_waiting_for_next_wave: bool = false

signal spawned(instance: Node)
signal wave_started(wave_number: int)
signal wave_completed(wave_number: int)
signal all_waves_completed()

func _ready() -> void:
	if not spawn_on:
		spawn_on = get_parent()
	if auto_start:
		start()

func start() -> void:
	is_active = true
	_timer = 0.0
	current_wave = 1
	_wave_spawn_count = 0
	_is_waiting_for_next_wave = false
	if spawn_mode == SpawnMode.WAVE:
		wave_started.emit(current_wave)

func stop() -> void:
	is_active = false

func _process(delta: float) -> void:
	if not is_active:
		return
		
	if spawn_mode == SpawnMode.INTERVAL:
		_process_interval(delta)
	elif spawn_mode == SpawnMode.WAVE:
		_process_wave(delta)

func _process_interval(delta: float) -> void:
	_timer += delta
	if _timer >= interval:
		_timer = 0.0
		spawn()
		if max_interval_spawns > 0 and total_spawned_count >= max_interval_spawns:
			stop()

func _process_wave(delta: float) -> void:
	_timer += delta
	if _is_waiting_for_next_wave:
		if _timer >= time_between_waves:
			_timer = 0.0
			_is_waiting_for_next_wave = false
			current_wave += 1
			_wave_spawn_count = 0
			wave_started.emit(current_wave)
		return

	if _timer >= time_between_wave_spawns:
		_timer = 0.0
		spawn()
		_wave_spawn_count += 1
		
		if _wave_spawn_count >= spawns_per_wave:
			wave_completed.emit(current_wave)
			if total_waves > 0 and current_wave >= total_waves:
				all_waves_completed.emit()
				stop()
			else:
				_is_waiting_for_next_wave = true
				_timer = 0.0

@rpc("any_peer", "call_local", "reliable")
func spawn(properties: Dictionary[String, Variant] = {}) -> Node:
	if not scene:
		push_error("Spawner2D: No scene assigned to spawn.")
		return null
		
	var target = spawn_on if spawn_on else get_parent()
	var inst = scene.instantiate()
	if inst is Node2D:
		inst.global_position = global_position
		inst.global_rotation = global_rotation
		
	target.add_child(inst, force_readable_name)
	
	for prop in properties:
		inst.set(prop, properties[prop])
		
	total_spawned_count += 1
	spawned.emit(inst)
	return inst
