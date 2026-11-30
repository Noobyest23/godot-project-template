@tool
@icon("res://addons/at-icons/node/flag_checkered.svg")
class_name LevelManager
extends Node

const SHADER_WARMUP = preload("res://Scripts/LevelManager/shader_warmup.gd")

@export_category("Debug & Triggers")
@export var restart: bool:
	set(_r):
		if current_level_path != "":
			switch_level(current_level_path)

@export_file("*.tscn") var switch_to: String:
	set(path):
		if path != "":
			switch_level(path)

@export_file("*.tscn") var debug_starting_level: String

@export_category("Loading Configuration")
@export var threaded_loading: bool = true
@export var progress_bar: ProgressBar
@export var loading_screen: CanvasLayer
@export var loading_label: Label
@export var min_loading_screen_time: float = 1.0

enum TransitionType {
	NONE,
	FADE_TO_BLACK
}

@export_category("Screen Transitions")
@export var transition_type: TransitionType = TransitionType.FADE_TO_BLACK
@export var transition_duration: float = 0.35
@export var transition_color: Color = Color.BLACK

var _transition_layer: CanvasLayer = null
var _transition_rect: ColorRect = null

@export_category("Shader Warm-Up")
@export var enable_shader_warmup: bool = true
@export var warmup_scene: PackedScene = preload("res://Scenes/LevelManager/shader_warmup.tscn")
@export var warmup_materials: Array[Material] = []
@export var auto_harvest_level_materials: bool = true
@export var warmup_batch_size: int = 15
@export var show_warmup_status: bool = true
@export var preload_screen_shaders: bool = true

@onready var current_level: Node = get_child(0) if get_child_count() > 0 else null
var current_level_path: String = ""
var threaded_load_path: String = ""

var _load_start_time: float = 0.0
var _target_progress: float = 0.0
var _is_loaded: bool = false
var _loaded_packed_scene: PackedScene = null
var _loaded_path: String = ""
var _is_transitioning: bool = false

signal level_changed()

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	TreeRefs.level_manager = self
	_setup_transition_overlay()
	_cache_expensive_materials()
	_resolve_loading_nodes()
	
	if current_level and current_level.scene_file_path:
		current_level_path = current_level.scene_file_path
		
	if debug_starting_level != "":
		switch_level(debug_starting_level)

func _cache_expensive_materials() -> void:
	if preload_screen_shaders:
		var gamma_shader = load("res://Shaders/gamma_screen_shader.gdshader")
		if gamma_shader:
			var mat = ShaderMaterial.new()
			mat.shader = gamma_shader
			if not warmup_materials.has(mat):
				warmup_materials.append(mat)

func _setup_transition_overlay() -> void:
	if Engine.is_editor_hint():
		return
	_transition_layer = CanvasLayer.new()
	_transition_layer.name = "ScreenTransitionLayer"
	_transition_layer.layer = 125
	
	_transition_rect = ColorRect.new()
	_transition_rect.name = "TransitionRect"
	_transition_rect.color = transition_color
	_transition_rect.modulate.a = 0.0
	_transition_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transition_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	
	_transition_layer.add_child(_transition_rect)
	add_child(_transition_layer)

func _play_fade_out() -> void:
	if transition_type == TransitionType.NONE or not _transition_rect:
		return
	_transition_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween = create_tween()
	tween.tween_property(_transition_rect, "modulate:a", 1.0, transition_duration)
	await tween.finished

func _play_fade_in() -> void:
	if transition_type == TransitionType.NONE or not _transition_rect:
		return
	var tween = create_tween()
	tween.tween_property(_transition_rect, "modulate:a", 0.0, transition_duration)
	await tween.finished
	_transition_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _resolve_loading_nodes() -> void:
	if not loading_screen and progress_bar:
		var p = progress_bar.get_parent()
		while p:
			if p is CanvasLayer:
				loading_screen = p
				break
			p = p.get_parent()
	if not loading_label and loading_screen:
		loading_label = loading_screen.find_child("Label", true, false) as Label

func _show_loading_screen() -> void:
	_resolve_loading_nodes()
	if loading_screen:
		if loading_screen is UILayer:
			loading_screen.active_layer = true
		else:
			loading_screen.show()
	if progress_bar:
		progress_bar.value = 0.0
		progress_bar.visible = true
	if loading_label:
		loading_label.text = "Loading... 0%"

func _hide_loading_screen() -> void:
	if progress_bar:
		progress_bar.value = 1.0
		progress_bar.visible = false
	if loading_screen:
		if loading_screen is UILayer:
			loading_screen.active_layer = false
		else:
			loading_screen.hide()

func switch_level(path: String) -> void:
	if _is_transitioning:
		return
	_switch_level_async(path)

func _switch_level_async(path: String) -> void:
	if transition_type != TransitionType.NONE and _transition_rect:
		await _play_fade_out()
	if threaded_loading:
		_start_threaded_load(path)
	else: 
		_load_instantly(path)

func _load_instantly(path: String) -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	_show_loading_screen()
	var packed_scene = load(path) as PackedScene
	if packed_scene:
		var inst = packed_scene.instantiate()
		await _end_load_async(inst, path)
	else:
		printerr("Failed to load scene instantly from path: ", path)
		_hide_loading_screen()
	_is_transitioning = false

func _start_threaded_load(path: String) -> void:
	threaded_load_path = path
	var err = ResourceLoader.load_threaded_request(threaded_load_path)
	
	if err == OK:
		_load_start_time = Time.get_ticks_msec() / 1000.0
		_target_progress = 0.0
		_is_loaded = false
		_loaded_packed_scene = null
		_loaded_path = ""
		_show_loading_screen()
		return
		
	printerr("Failed to request threaded load for: ", path, ". Falling back to instant load.")
	threaded_load_path = ""
	_load_instantly(path)

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
		
	if threaded_load_path != "":
		if not _is_loaded:
			var progress := [0.0]
			var status = ResourceLoader.load_threaded_get_status(threaded_load_path, progress)
			
			match status:
				ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
					printerr("Invalid scene resource or not requested properly: ", threaded_load_path)
					var path_to_load = threaded_load_path
					_cleanup_threaded_load()
					_load_instantly(path_to_load)
					_hide_loading_screen()
					return
					
				ResourceLoader.THREAD_LOAD_FAILED:
					printerr("Threaded load failed for: ", threaded_load_path)
					var path_to_load = threaded_load_path
					_cleanup_threaded_load()
					_load_instantly(path_to_load)
					_hide_loading_screen()
					return
					
				ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					_target_progress = max(_target_progress, progress[0])
					
				ResourceLoader.THREAD_LOAD_LOADED:
					_is_loaded = true
					_loaded_packed_scene = ResourceLoader.load_threaded_get(threaded_load_path)
					_loaded_path = threaded_load_path
					_target_progress = 1.0

		# Smoothly move progress_bar value toward target
		if progress_bar:
			var fill_speed = 1.5 if not _is_loaded else 2.5
			progress_bar.value = move_toward(progress_bar.value, _target_progress, delta * fill_speed)
			if loading_label:
				loading_label.text = "Loading... %d%%" % int(progress_bar.value * 100.0)

		# When resource is loaded and visual progress has completed, transition
		var elapsed = (Time.get_ticks_msec() / 1000.0) - _load_start_time
		if _is_loaded and not _is_transitioning and (not progress_bar or progress_bar.value >= 1.0) and elapsed >= min_loading_screen_time:
			_is_transitioning = true
			var packed_scene = _loaded_packed_scene
			var path_to_load = _loaded_path
			_cleanup_threaded_load()
			
			if packed_scene:
				var inst = packed_scene.instantiate()
				await _end_load_async(inst, path_to_load)
			else:
				printerr("Successfully retrieved threaded status, but scene resource was null: ", path_to_load)
				_load_instantly(path_to_load)
				
			_is_transitioning = false

func _cleanup_threaded_load() -> void:
	threaded_load_path = ""
	_is_loaded = false
	_loaded_packed_scene = null
	_loaded_path = ""

func _end_load(inst: Node, path: String) -> void:
	_end_load_async(inst, path)

func _end_load_async(inst: Node, path: String) -> void:
	if current_level and current_level != inst:
		current_level.queue_free()
	current_level = inst
	current_level_path = path
	
	add_child(inst)
	move_child(inst, 0)
	
	if enable_shader_warmup:
		if loading_label and show_warmup_status:
			loading_label.text = "Precompiling shaders..."
			
		var warmup = ShaderWarmup.new()
		add_child(warmup)
		
		var on_progress = func(current: int, total: int, msg: String):
			if loading_label and show_warmup_status:
				loading_label.text = "%s (%d/%d)" % [msg, current, total]
				
		var target_scene = inst if auto_harvest_level_materials else null
		await warmup.run_warmup(
			get_tree(),
			target_scene,
			warmup_scene,
			warmup_materials,
			warmup_batch_size,
			on_progress
		)
		
		warmup.queue_free()
		
	# Wait for the newly loaded level to render its initial frame behind the loading screen
	await _wait_render_frame()
	
	_hide_loading_screen()
	if transition_type != TransitionType.NONE and _transition_rect:
		await _play_fade_in()
	level_changed.emit()

func _wait_render_frame() -> void:
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
