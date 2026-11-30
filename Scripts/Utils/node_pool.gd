@icon("res://addons/at-icons/node/archive.svg")
class_name NodePool
extends Node

## Reusable scene object pool to avoid constant instantiate/free cycles

@export var scene: PackedScene
@export var initial_pool_size: int = 16
@export var max_pool_size: int = 64
@export var auto_expand: bool = true

var _available: Array[Node] = []
var _in_use: Array[Node] = []

# Static cache for global pooling across multiple scenes
static var _global_pools: Dictionary = {}

func _ready() -> void:
	if scene:
		prewarm(initial_pool_size)

## Pre-instantiates a given count of nodes into the pool
func prewarm(count: int) -> void:
	if not scene:
		push_error("NodePool: Cannot prewarm without a valid PackedScene.")
		return
		
	for i in range(count):
		if max_pool_size > 0 and (_available.size() + _in_use.size()) >= max_pool_size:
			break
		var inst = scene.instantiate()
		inst.set_process(false)
		inst.set_physics_process(false)
		if inst is CanvasItem:
			inst.visible = false
		elif inst is Node3D:
			inst.visible = false
		add_child(inst)
		_available.append(inst)

## Acquires an instance from the pool and adds it to the target parent
func acquire(target_parent: Node = null) -> Node:
	var inst: Node = null
	
	while not _available.is_empty():
		var candidate = _available.pop_back()
		if is_instance_valid(candidate):
			inst = candidate
			break
			
	if not inst:
		if auto_expand or (_available.size() + _in_use.size()) < max_pool_size:
			if scene:
				inst = scene.instantiate()
			else:
				push_error("NodePool: Cannot instantiate empty scene.")
				return null
		else:
			# Pool exhausted and max size reached; reuse oldest in use
			if not _in_use.is_empty():
				inst = _in_use.pop_front()
				_reset_node(inst)
			else:
				return null

	_in_use.append(inst)
	
	if target_parent and inst.get_parent() != target_parent:
		if inst.get_parent():
			inst.get_parent().remove_child(inst)
		target_parent.add_child(inst)
	elif not inst.get_parent():
		add_child(inst)
		
	_activate_node(inst)
	return inst

## Releases an active instance back to the pool
func release(node: Node) -> void:
	if not is_instance_valid(node):
		return
		
	_in_use.erase(node)
	_reset_node(node)
	
	if node.get_parent() != self:
		if node.get_parent():
			node.get_parent().remove_child(node)
		add_child(node)
		
	if not _available.has(node):
		_available.append(node)

func _activate_node(node: Node) -> void:
	node.set_process(true)
	node.set_physics_process(true)
	if node is CanvasItem:
		node.visible = true
	elif node is Node3D:
		node.visible = true
	if node.has_method("_on_pool_acquire"):
		node._on_pool_acquire()

func _reset_node(node: Node) -> void:
	node.set_process(false)
	node.set_physics_process(false)
	if node is CanvasItem:
		node.visible = false
	elif node is Node3D:
		node.visible = false
	if node.has_method("_on_pool_release"):
		node._on_pool_release()

## Clears all instances in the pool
func clear() -> void:
	for node in _available:
		if is_instance_valid(node):
			node.queue_free()
	for node in _in_use:
		if is_instance_valid(node):
			node.queue_free()
	_available.clear()
	_in_use.clear()

## Static helper to get or create a global pool for a specific PackedScene
static func get_global_pool(caller: Node, packed_scene: PackedScene) -> NodePool:
	var path = packed_scene.resource_path
	if _global_pools.has(path) and is_instance_valid(_global_pools[path]):
		return _global_pools[path]
		
	var pool = NodePool.new()
	pool.name = "Pool_" + path.get_file().get_basename()
	pool.scene = packed_scene
	caller.get_tree().root.add_child(pool)
	_global_pools[path] = pool
	return pool
