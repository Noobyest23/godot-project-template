extends MultiplayerSpawner

## Path to your Player scene (e.g. "res://scenes/player.tscn")
@export var player_scene: PackedScene

## Node where spawned players will be added (Defaults to current scene/parent)
@export var spawn_parent: NodePath


func _ready() -> void:
	# 1. Register the player scene so Godot knows what it's allowed to spawn
	if player_scene:
		add_spawnable_scene(player_scene.resource_path)
	
	# 2. Tell the spawner how to construct the player when custom spawn data is passed
	spawn_function = _spawn_custom_player

	# 3. If we are the server/host, spawn players for everyone currently connected
	if multiplayer.is_server():
		# Connect signal to handle players joining late/during the game
		multiplayer.peer_connected.connect(_on_peer_connected)
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
		
		# Spawn players for existing peers (including host ID: 1)
		# Call deferred to ensure the scene tree is fully loaded
		call_deferred("_spawn_players_for_all_connected")


## Spawns player instances for all connected peers
func _spawn_players_for_all_connected() -> void:
	for id in multiplayer.get_peers():
		spawn_player_for_id(id)
	
	# Spawn player for the host (ID 1)
	spawn_player_for_id(1)


## Spawns a player node assigned to a specific peer ID
func spawn_player_for_id(id: int) -> void:
	# Prevent spawning duplicate players for the same peer ID
	var target_parent = get_node_or_null(spawn_parent) if spawn_parent else get_parent()
	if target_parent and target_parent.has_node(str(id)):
		return

	# Calling spawn() triggers the custom `spawn_function` across server + all clients
	spawn(id)


## Custom factory function called automatically by MultiplayerSpawner when spawn() is invoked
func _spawn_custom_player(id: int) -> Node:
	if player_scene == null:
		push_error("PlayerSpawner: No player_scene assigned!")
		return null

	var player_instance = player_scene.instantiate()
	
	# Set node name to peer ID (e.g. "1", "10239482")
	player_instance.name = str(id)

	# Assign multiplayer authority to controlling peer ID
	player_instance.set_multiplayer_authority(id)

	return player_instance


func _on_peer_connected(id: int) -> void:
	spawn_player_for_id(id)


func _on_peer_disconnected(id: int) -> void:
	# Find and free the disconnected player's node
	var target_parent = get_node_or_null(spawn_parent) if spawn_parent else get_parent()
	if target_parent and target_parent.has_node(str(id)):
		var player_node = target_parent.get_node(str(id))
		player_node.queue_free()
