@icon("res://addons/at-icons/node3d/person.svg")
class_name SurfaceFootstepAudio
extends Node

@export_category("Surface Audio Streams")
@export var grass_sounds: Array[AudioStream] = []
@export var metal_sounds: Array[AudioStream] = []
@export var stone_sounds: Array[AudioStream] = []
@export var wood_sounds: Array[AudioStream] = []
@export var default_sounds: Array[AudioStream] = []

@export_category("Configuration")
@export var min_pitch: float = 0.92
@export var max_pitch: float = 1.08
@export var volume_db: float = 0.0
@export var audio_bus: String = "Effects"

## Plays a footstep sound based on the floor surface beneath the given 3D node
func play_footstep_3d(character: CharacterBody3D, ray_length: float = 1.5) -> void:
	if not character:
		return
		
	var space_state = character.get_world_3d().direct_space_state
	var from = character.global_position + Vector3(0, 0.2, 0)
	var to = character.global_position + Vector3(0, -ray_length, 0)
	
	var query = PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [character.get_rid()]
	var result = space_state.intersect_ray(query)
	
	var surface_type := "default"
	if result:
		var collider = result.collider
		surface_type = _detect_surface(collider)
		
	var stream = _pick_sound(surface_type)
	if stream:
		var pitch = randf_range(min_pitch, max_pitch)
		if TreeRefs and is_instance_valid(AudioPool):
			AudioPool.play_3d(stream, character.global_position, audio_bus, volume_db, pitch)
		else:
			# Fallback if AudioPool is not registered as singleton
			var p = AudioStreamPlayer3D.new()
			character.get_parent().add_child(p)
			p.global_position = character.global_position
			p.stream = stream
			p.bus = audio_bus
			p.volume_db = volume_db
			p.pitch_scale = pitch
			p.finished.connect(p.queue_free)
			p.play()

## Plays a footstep sound based on the floor surface beneath the given 2D node
func play_footstep_2d(character: CharacterBody2D, ray_length: float = 20.0) -> void:
	if not character:
		return
		
	var space_state = character.get_world_2d().direct_space_state
	var from = character.global_position
	var to = character.global_position + Vector2(0, ray_length)
	
	var query = PhysicsRayQueryParameters2D.create(from, to)
	query.exclude = [character.get_rid()]
	var result = space_state.intersect_ray(query)
	
	var surface_type := "default"
	if result:
		var collider = result.collider
		surface_type = _detect_surface(collider)
		
	var stream = _pick_sound(surface_type)
	if stream:
		var pitch = randf_range(min_pitch, max_pitch)
		if is_instance_valid(AudioPool):
			AudioPool.play_2d(stream, character.global_position, audio_bus, volume_db, pitch)
		else:
			var p = AudioStreamPlayer2D.new()
			character.get_parent().add_child(p)
			p.global_position = character.global_position
			p.stream = stream
			p.bus = audio_bus
			p.volume_db = volume_db
			p.pitch_scale = pitch
			p.finished.connect(p.queue_free)
			p.play()

func _detect_surface(collider: Object) -> String:
	if not collider:
		return "default"
		
	if collider.has_meta("surface"):
		return str(collider.get_meta("surface")).to_lower()
		
	if collider is Node:
		var node = collider as Node
		for group in node.get_groups():
			var g = str(group).to_lower()
			if g in ["grass", "metal", "stone", "wood"]:
				return g
				
		var node_name = node.name.to_lower()
		if "grass" in node_name: return "grass"
		if "metal" in node_name: return "metal"
		if "stone" in node_name or "rock" in node_name or "concrete" in node_name: return "stone"
		if "wood" in node_name or "plank" in node_name: return "wood"
		
	return "default"

func _pick_sound(surface: String) -> AudioStream:
	var list: Array[AudioStream] = []
	match surface:
		"grass": list = grass_sounds
		"metal": list = metal_sounds
		"stone": list = stone_sounds
		"wood": list = wood_sounds
		_: list = default_sounds
		
	if list.is_empty():
		list = default_sounds
		
	if list.is_empty():
		return null
		
	return list[randi() % list.size()]
