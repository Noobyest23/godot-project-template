extends Node

func _ready() -> void:
	if multiplayer.is_server():
		NetworkHandler.player_connected.connect(_on_player_connected)

func _on_player_connected(peer_id: int) -> void:
	var networked_inventory = NetworkedInv.new()
	networked_inventory.player_id = peer_id
	add_child(networked_inventory)
	
	var savable = Savable.new()
	savable.node = networked_inventory
	savable.properties.push_back("inv")
