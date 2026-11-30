@icon("res://addons/at-icons/node/fire.svg")
class_name ShaderWarmup
extends Node

## Handles shader and GPU pipeline compilation warm-up to eliminate in-game stutters.
## Instantiates dummy meshes, canvas items, and particles during the loading screen
## so that the graphics driver compiles and caches Vulkan/OpenGL pipelines ahead of time.

signal warmup_started(total_items: int)
signal warmup_progress(current: int, total: int, status_message: String)
signal warmup_completed()

## Global cache of material instance IDs that have already been warmed up.
static var _warmed_materials: Dictionary = {}

## Check whether a material has already been warmed up in this session.
static func is_material_warmed(mat: Material) -> bool:
	if mat == null:
		return true
	var id = mat.get_instance_id()
	return _warmed_materials.has(id)

## Mark a material as warmed up.
static func mark_material_warmed(mat: Material) -> void:
	if mat == null:
		return
	var id = mat.get_instance_id()
	_warmed_materials[id] = true

## Clear the cached record of warmed-up materials.
static func clear_warmup_cache() -> void:
	_warmed_materials.clear()

## Get the count of unique warmed materials in cache.
static func get_warmed_count() -> int:
	return _warmed_materials.size()

## Harvest all unique materials from a scene/node hierarchy.
static func harvest_materials(node: Node) -> Array[Material]:
	var results: Array[Material] = []
	var visited: Dictionary = {}
	_collect_node_materials(node, results, visited)
	return results

static func _collect_node_materials(node: Node, results: Array[Material], visited: Dictionary) -> void:
	if node == null:
		return
		
	if node is GeometryInstance3D:
		_register_material(node.material_override, results, visited)
		_register_material(node.material_overlay, results, visited)
		if node is MeshInstance3D:
			if node.mesh:
				for i in range(node.mesh.get_surface_count()):
					_register_material(node.get_surface_override_material(i), results, visited)
					_register_material(node.mesh.surface_get_material(i), results, visited)
		elif "material" in node:
			_register_material(node.get("material") as Material, results, visited)
		elif node is GPUParticles3D:
			_register_material(node.process_material, results, visited)
			for i in range(node.draw_passes):
				var p = node.get_draw_pass_mesh(i)
				if p and p is Mesh:
					for s in range(p.get_surface_count()):
						_register_material(p.surface_get_material(s), results, visited)
	elif node is CanvasItem:
		_register_material(node.material, results, visited)
		if node is GPUParticles2D:
			_register_material(node.process_material, results, visited)
	elif node is WorldEnvironment:
		if node.environment and node.environment.sky:
			_register_material(node.environment.sky.sky_material, results, visited)
			
	for child in node.get_children():
		_collect_node_materials(child, results, visited)

static func _register_material(mat: Material, results: Array[Material], visited: Dictionary) -> void:
	if mat == null:
		return
	var id = mat.get_instance_id()
	if not visited.has(id):
		visited[id] = true
		results.append(mat)

## Determine shader target classification:
## 0: 3D Spatial
## 1: 2D CanvasItem
## 2: Particles
## 3: Sky / Environment
static func classify_material(mat: Material) -> int:
	if mat is BaseMaterial3D:
		return 0
	elif mat is ParticleProcessMaterial:
		return 2
	elif mat is CanvasItemMaterial:
		return 1
	elif mat is ShaderMaterial:
		if mat.shader != null:
			var mode = mat.shader.get_mode()
			match mode:
				Shader.MODE_SPATIAL:
					return 0
				Shader.MODE_CANVAS_ITEM:
					return 1
				Shader.MODE_PARTICLES:
					return 2
				Shader.MODE_SKY:
					return 3
				Shader.MODE_FOG:
					return 0
	elif mat is ProceduralSkyMaterial or mat is PanoramaSkyMaterial or mat is PhysicalSkyMaterial:
		return 3
	return 0

## Execute warm-up sequence for a warmup scene, harvested target scene materials, and extra materials.
func run_warmup(
	tree: SceneTree,
	target_scene: Node = null,
	warmup_scene: PackedScene = null,
	extra_materials: Array[Material] = [],
	batch_size: int = 15,
	on_progress: Callable = Callable()
) -> void:
	# 1. Warm up dedicated warmup scene if provided
	if warmup_scene != null:
		await _warmup_scene_instance(tree, warmup_scene)
		
	# 2. Collect unwarmed materials
	var candidate_materials: Array[Material] = []
	var visited: Dictionary = {}
	
	for mat in extra_materials:
		if mat and not is_material_warmed(mat):
			var id = mat.get_instance_id()
			if not visited.has(id):
				visited[id] = true
				candidate_materials.append(mat)
				
	if target_scene != null:
		var harvested = harvest_materials(target_scene)
		for mat in harvested:
			if mat and not is_material_warmed(mat):
				var id = mat.get_instance_id()
				if not visited.has(id):
					visited[id] = true
					candidate_materials.append(mat)
					
	var total_candidates = candidate_materials.size()
	warmup_started.emit(total_candidates)
	
	if total_candidates == 0:
		warmup_completed.emit()
		return
		
	# 3. Process candidates in batches
	var current_idx = 0
	var actual_batch_size = max(1, batch_size) if batch_size > 0 else total_candidates
	
	while current_idx < total_candidates:
		var end_idx = min(current_idx + actual_batch_size, total_candidates)
		var batch: Array[Material] = []
		for i in range(current_idx, end_idx):
			batch.append(candidate_materials[i])
			
		var msg = "Precompiling shaders..."
		warmup_progress.emit(end_idx, total_candidates, msg)
		if on_progress.is_valid():
			on_progress.call(end_idx, total_candidates, msg)
			
		await _render_dummy_batch(tree, batch)
		
		for mat in batch:
			mark_material_warmed(mat)
			
		current_idx = end_idx
		
	warmup_completed.emit()

func _warmup_scene_instance(tree: SceneTree, packed_scene: PackedScene) -> void:
	var instance = packed_scene.instantiate()
	if not instance:
		return
		
	# Auto-register any materials contained within the warm-up scene
	var scene_materials = harvest_materials(instance)
	for mat in scene_materials:
		mark_material_warmed(mat)
		
	tree.root.add_child(instance)
	await _wait_render_frame(tree)
	instance.queue_free()
	await _wait_render_frame(tree)

func _render_dummy_batch(tree: SceneTree, batch: Array[Material]) -> void:
	var rig_3d: Node3D = null
	var canvas_2d: CanvasLayer = null
	var shared_box: BoxMesh = null
	
	var has_3d = false
	var has_2d = false
	
	for mat in batch:
		var kind = classify_material(mat)
		if kind == 1:
			has_2d = true
		else:
			has_3d = true
			
	if has_3d:
		rig_3d = Node3D.new()
		rig_3d.name = "DummyWarmupRig3D"
		
		var cam = Camera3D.new()
		cam.name = "DummyWarmupCam"
		cam.current = true
		cam.position = Vector3(0, 0, 0)
		cam.fov = 75.0
		cam.near = 0.05
		cam.far = 100.0
		rig_3d.add_child(cam)
		
		var light = DirectionalLight3D.new()
		light.name = "DummyWarmupLight"
		light.shadow_enabled = true
		light.rotation_degrees = Vector3(-45, 45, 0)
		rig_3d.add_child(light)
		
		var omni = OmniLight3D.new()
		omni.name = "DummyWarmupOmni"
		omni.position = Vector3(0, 1, -1)
		omni.omni_range = 10.0
		rig_3d.add_child(omni)
		
		shared_box = BoxMesh.new()
		shared_box.size = Vector3(0.1, 0.1, 0.1)
		
		var mesh_idx = 0
		for mat in batch:
			var kind = classify_material(mat)
			if kind == 0: # 3D Spatial
				var mesh_inst = MeshInstance3D.new()
				mesh_inst.mesh = shared_box
				mesh_inst.material_override = mat
				mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				# Place in grid in front of camera (Z = -1.5)
				var col = mesh_idx % 5
				var row = mesh_idx / 5
				mesh_inst.position = Vector3((col - 2) * 0.2, (row - 2) * 0.2, -1.5)
				rig_3d.add_child(mesh_inst)
				mesh_idx += 1
			elif kind == 2: # Particles
				var particles = GPUParticles3D.new()
				particles.process_material = mat
				particles.amount = 1
				particles.one_shot = true
				particles.emitting = true
				particles.position = Vector3(0, 0, -1.5)
				rig_3d.add_child(particles)
			elif kind == 3: # Sky
				var env = Environment.new()
				var sky = Sky.new()
				sky.sky_material = mat
				env.sky = sky
				env.background_mode = Environment.BG_SKY
				var we = WorldEnvironment.new()
				we.environment = env
				rig_3d.add_child(we)
				
		tree.root.add_child(rig_3d)

	if has_2d:
		canvas_2d = CanvasLayer.new()
		canvas_2d.name = "DummyWarmupCanvas2D"
		canvas_2d.layer = 1 # Behind loading screen (layer >= 10)
		
		for mat in batch:
			var kind = classify_material(mat)
			if kind == 1: # 2D CanvasItem
				var rect = ColorRect.new()
				rect.material = mat
				rect.custom_minimum_size = Vector2(32, 32)
				rect.size = Vector2(32, 32)
				if mat is ShaderMaterial and mat.shader and mat.shader.code.find("hint_screen_texture") != -1:
					rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				canvas_2d.add_child(rect)
				
		tree.root.add_child(canvas_2d)
		
	# Wait for GPU pipeline compilation draw pass
	await _wait_render_frame(tree)
	
	# Clean up temporary dummy nodes
	if is_instance_valid(rig_3d):
		rig_3d.queue_free()
	if is_instance_valid(canvas_2d):
		canvas_2d.queue_free()
		
	await _wait_render_frame(tree)

func _wait_render_frame(tree: SceneTree) -> void:
	await tree.process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw

## Runs a comprehensive shader compilation benchmark and saves results to disk.
func run_benchmark(tree: SceneTree, test_materials: Array[Material] = []) -> Dictionary:
	var mats = test_materials
	if mats.is_empty():
		mats = harvest_materials(tree.root)
	
	clear_warmup_cache()
	var start_time = Time.get_ticks_usec()
	var max_frame_time_ms = 0.0
	var frames_counted = 0
	
	# Warm up materials while profiling frames
	await run_warmup(tree, null, null, mats, 10, func(_cur, _tot, _msg):
		frames_counted += 1
		var frame_ms = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		if frame_ms > max_frame_time_ms:
			max_frame_time_ms = frame_ms
	)
	
	var total_duration_ms = (Time.get_ticks_usec() - start_time) / 1000.0
	var avg_ms = total_duration_ms / max(1, mats.size())
	
	var device_name = "Compatibility"
	if RenderingServer.get_rendering_device():
		device_name = RenderingServer.get_rendering_device().get_device_name()
	
	var result = {
		"platform": OS.get_name(),
		"renderer": device_name,
		"total_materials": mats.size(),
		"total_duration_ms": total_duration_ms,
		"avg_ms_per_material": avg_ms,
		"peak_frame_ms": max_frame_time_ms,
		"timestamp": Time.get_datetime_string_from_system()
	}
	
	# Save report
	var file = FileAccess.open("user://shader_benchmark_report.json", FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(result, "\t"))
		file.close()
	
	print("[ShaderBenchmark] Results: ", JSON.stringify(result))
	return result
