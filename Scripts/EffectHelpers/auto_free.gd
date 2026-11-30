@icon("res://addons/at-icons/node/alarm_clock.svg")
extends Node
class_name AutoFree

@export var when_effects_finish : bool = true
@export var after_time : float = 1.0

func _ready() -> void:
	var total_duration: float = after_time if !when_effects_finish else 0.0
	
	if when_effects_finish:
		var max_effect_time: float = 0.0
		
		for child in get_parent().get_children():
			var duration: float = 0.0
			
			# 1. Check for AudioStreamPlayers
			if child is AudioStreamPlayer or child is AudioStreamPlayer2D or child is AudioStreamPlayer3D:
				if child.stream:
					# We also account for the pitch scale (higher pitch = shorter sound)
					duration = child.stream.get_length() / child.pitch_scale
			
			# 2. Check for Particle Systems (CPU or GPU)
			elif child is CPUParticles2D or child is CPUParticles3D or \
				 child is GPUParticles2D or child is GPUParticles3D:
				# Particles last for their lifetime + how long the longest particle takes to fade
				duration = child.lifetime
				if not child.one_shot:
					push_warning("AutoFree: Child particle system is looping. It will never finish!")
			
			# 3. Check for AnimationPlayers
			elif child is AnimationPlayer:
				if child.current_animation != "":
					duration = child.get_animation(child.current_animation).length / child.speed_scale

			if duration > max_effect_time:
				max_effect_time = duration
		
		# Add the max effect time to our total wait
		total_duration = max(total_duration, max_effect_time)
	
	# Use a scene tree timer to handle the cleanup
	get_tree().create_timer(total_duration).timeout.connect(_on_timeout)

func _on_timeout() -> void:
	get_parent().queue_free()
