extends Node

signal player_connected(peer_id: int)
signal player_disconnected(peer_id: int)
signal connection_failed
signal server_disconnected
signal players_updated # Signal to update player UI
signal lobby_info_updated # Signal to update lobby header/name in UI
signal lan_server_found(server_ip: String, server_info: Dictionary)
signal lan_server_lost(server_ip: String)
signal new_message_recieved

signal reconnecting_attempt(attempt: int, max_attempts: int)
signal reconnected_successfully
signal reconnect_failed
signal safe_room_teardown_completed(reason: String)
signal host_migrated(is_new_host: bool, new_host_name: String)

const DEFAULT_PORT = 7070
const MAX_PLAYERS = 8
const LAN_PORT = 7071
const BROADCAST_ADDRESS = "255.255.255.255"
const USERNAME_LENGTH_LIMIT = 16
const CONFIG_FILE_PATH = "user://server_config.json"

var udp_broadcaster: PacketPeerUDP
var udp_listener: PacketPeerUDP

var is_broadcasting: bool = false
var is_scanning: bool = false

# Id to username
var players: Dictionary[int, String] = {}

# Store local username and lobby details
var local_username: String = ""
var lobby_name: String = "Lobby"
var current_max_players: int = MAX_PLAYERS

# Track discovered servers and timestamps: { ip_string: { "info": Dictionary, "last_seen": float } }
var discovered_servers: Dictionary = {}
const SERVER_TIMEOUT: float = 3.0

var chat_history: String = ""
var chat_messages: Array[String] = []
const CHAT_MAX_LENGTH = 128

# Reliability, Reconnection & Host Migration Configuration
var auto_reconnect_enabled: bool = true
var max_reconnect_attempts: int = 3
var reconnect_delay_base: float = 2.0
var connection_timeout_seconds: float = 6.0
var host_migration_enabled: bool = false

var last_connected_ip: String = ""
var last_connected_port: int = DEFAULT_PORT
var _reconnect_attempt: int = 0
var _is_reconnecting: bool = false
var _is_intentional_disconnect: bool = false

var server_config: Dictionary = {
	"port": DEFAULT_PORT,
	"max_players": MAX_PLAYERS,
	"server_name": "Dedicated Server",
	"physics_tickrate": 60,
	"auto_host_on_headless": false
}

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	
	# Load or save server configuration
	_load_or_create_server_config()
	
	# Try to load username
	var file = FileAccess.open("user://username.txt", FileAccess.READ)
	if file:
		local_username = file.get_as_text()
		local_username = local_username.substr(0, USERNAME_LENGTH_LIMIT)
		
	# Check for dedicated server CLI flags or headless mode
	_check_headless_auto_host.call_deferred()

func _load_or_create_server_config() -> void:
	if FileAccess.file_exists(CONFIG_FILE_PATH):
		var file = FileAccess.open(CONFIG_FILE_PATH, FileAccess.READ)
		if file:
			var parsed = JSON.parse_string(file.get_as_text())
			if parsed is Dictionary:
				for k in parsed:
					server_config[k] = parsed[k]
	else:
		_save_server_config()

func _save_server_config() -> void:
	var file = FileAccess.open(CONFIG_FILE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(server_config, "\t"))
		file.close()

func _check_headless_auto_host() -> void:
	var is_headless = DisplayServer.get_name() == "headless"
	var all_args = OS.get_cmdline_args() + OS.get_cmdline_user_args()
	
	var should_host = false
	var port = int(server_config.get("port", DEFAULT_PORT))
	var s_name = str(server_config.get("server_name", "Dedicated Server"))
	var max_p = int(server_config.get("max_players", MAX_PLAYERS))
	var tickrate = int(server_config.get("physics_tickrate", 60))
	
	for arg in all_args:
		if arg == "--server" or arg == "--dedicated" or arg == "--host":
			should_host = true
		elif arg.begins_with("--port="):
			port = int(arg.trim_prefix("--port="))
		elif arg.begins_with("--name="):
			s_name = arg.trim_prefix("--name=")
		elif arg.begins_with("--max-players="):
			max_p = int(arg.trim_prefix("--max-players="))
		elif arg.begins_with("--tickrate="):
			tickrate = int(arg.trim_prefix("--tickrate="))

	if is_headless and (should_host or server_config.get("auto_host_on_headless", false)):
		should_host = true
		
	if should_host:
		Engine.physics_ticks_per_second = tickrate
		Engine.max_fps = tickrate
		print("Auto-hosting dedicated server on port %d (tickrate %d)..." % [port, tickrate])
		var err = host_game("Dedicated Server", s_name, port, max_p)
		if err == OK:
			start_lan_broadcast(s_name)

## Starts a host server with a custom room/lobby name
func host_game(username: String = "Host", new_lobby_name: String = "My Game", port: int = DEFAULT_PORT, max_players_override: int = -1) -> Error:
	disconnect_network()
	var peer = ENetMultiplayerPeer.new()
	var target_max = max_players_override if max_players_override > 0 else MAX_PLAYERS
	current_max_players = target_max
	
	var error = peer.create_server(port, target_max)
	
	if new_lobby_name == "":
		new_lobby_name = "Lobby"
	
	if error != OK:
		print("Failed to host: ", error)
		return error
		
	multiplayer.multiplayer_peer = peer
	
	# Set host properties
	lobby_name = new_lobby_name
	players.clear()
	players[1] = username
	
	players_updated.emit()
	lobby_info_updated.emit()
	
	print("Server started on port ", port, " with lobby name: ", lobby_name)
	return OK

## Connects to a host as a client
func join_game(username: String, address: String, port: int = DEFAULT_PORT, is_reconnect: bool = false) -> Error:
	if not is_reconnect:
		_reconnect_attempt = 0
		_is_reconnecting = false
		_is_intentional_disconnect = false
		last_connected_ip = address
		last_connected_port = port
	
	_disconnect_peer_only()
	local_username = username
	var peer = ENetMultiplayerPeer.new()
	var error = peer.create_client(address, port)
	
	if error != OK:
		print("Failed to create client: ", error, " ", address, " ", username)
		if auto_reconnect_enabled and not _is_intentional_disconnect and last_connected_ip != "":
			_start_reconnect_flow()
		return error
		
	multiplayer.multiplayer_peer = peer
	print("Connecting to ", address, ":", port, " (attempt %d)" % (_reconnect_attempt if is_reconnect else 1))
	_start_connection_timeout_check()
	return OK

## Cleanly disconnects from the network
func disconnect_network() -> void:
	_is_intentional_disconnect = true
	_is_reconnecting = false
	_reconnect_attempt = 0
	_disconnect_peer_only()
	players.clear()
	lobby_name = "Lobby"
	players_updated.emit()
	lobby_info_updated.emit()
	print("Disconnected from network.")

func _disconnect_peer_only() -> void:
	stop_lan_broadcast()
	stop_lan_scan()
	multiplayer.multiplayer_peer = null

## Tears down network session safely, resets UI state, and navigates back to Main Menu
func safe_room_teardown(reason: String = "Host disconnected.") -> void:
	print("[Network] Safe room teardown: ", reason)
	disconnect_network()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if get_tree():
		get_tree().paused = false
	
	_toast(null, reason)
	safe_room_teardown_completed.emit(reason)
	
	var lm = _get_level_manager()
	if lm and lm.has_method("switch_level"):
		lm.switch_level("res://Scenes/Levels/main_menu.tscn")
	elif get_tree() and get_tree().current_scene:
		get_tree().change_scene_to_file("res://Scenes/Levels/main_menu.tscn")

func _get_tree_refs() -> Node:
	return get_node_or_null("/root/TreeRefs")

func _get_level_manager() -> Node:
	var tr = _get_tree_refs()
	return tr.level_manager if tr and "level_manager" in tr else null

func _toast(icon: Texture2D, message: String) -> void:
	var tr = _get_tree_refs()
	if tr and "toaster" in tr and tr.toaster and tr.toaster.has_method("toast"):
		tr.toaster.toast(icon, message)

## Network Statistics: Round-trip time (ping) in milliseconds
func get_rtt_ms(peer_id: int = 1) -> int:
	if not multiplayer.has_multiplayer_peer():
		return 0
	var enet_peer = multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if not enet_peer:
		return 0
	var target = enet_peer.get_peer(peer_id)
	if target:
		return target.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)
	return 0

## Network Statistics: Packet loss ratio
func get_packet_loss_percentage(peer_id: int = 1) -> float:
	if not multiplayer.has_multiplayer_peer():
		return 0.0
	var enet_peer = multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if not enet_peer:
		return 0.0
	var target = enet_peer.get_peer(peer_id)
	if target:
		return float(target.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS))
	return 0.0

## Returns all valid local IPv4 addresses (excluding loopback) for direct connections
func get_local_ipv4_addresses() -> Array[String]:
	var result: Array[String] = []
	for addr in IP.get_local_addresses():
		if addr.contains(".") and not addr.begins_with("127."):
			result.append(addr)
	return result

## Returns the primary local IP address (prioritizing WiFi Direct / Hotspot subnets)
func get_primary_local_ip() -> String:
	var addrs = get_local_ipv4_addresses()
	for a in addrs:
		if a.begins_with("192.168.49.") or a.begins_with("192.168.43."):
			return a
	if addrs.size() > 0:
		return addrs[0]
	return "127.0.0.1"

# --- MULTIPLAYER CALLBACKS & SYNC LOGIC ---

func _on_peer_connected(id: int) -> void:
	print("Peer connected: ", id)
	player_connected.emit(id)

func _on_peer_disconnected(id: int) -> void:
	print("Peer disconnected: ", id)
	if multiplayer.is_server():
		if players.has(id):
			var leaving_name = players[id]
			players.erase(id)
			_rpc_remove_player.rpc(id, leaving_name)
			players_updated.emit()
			
	player_disconnected.emit(id)

func _on_connection_failed() -> void:
	print("Failed to connect to the server.")
	players.clear()
	connection_failed.emit()
	if auto_reconnect_enabled and not _is_intentional_disconnect and last_connected_ip != "":
		_start_reconnect_flow()
	else:
		safe_room_teardown("Failed to connect to server!")

func _on_server_disconnected() -> void:
	print("Server shut down or disconnected.")
	server_disconnected.emit()
	
	# 1. Check for host migration if enabled
	if host_migration_enabled and not multiplayer.is_server():
		var candidates: Array = []
		for id in players.keys():
			if id > 1:
				candidates.append(id)
		candidates.sort()
		
		if candidates.size() > 0:
			var new_host_id = candidates[0]
			if multiplayer.get_unique_id() == new_host_id:
				print("[Network] Local client promoted to Host!")
				host_game(local_username, lobby_name, DEFAULT_PORT)
				start_lan_broadcast(lobby_name)
				host_migrated.emit(true, local_username)
				_toast(null, "Host left. You are now the host!")
				return
			else:
				var new_host_name = players.get(new_host_id, "Player %d" % new_host_id)
				print("[Network] Host migrated to: ", new_host_name)
				host_migrated.emit(false, new_host_name)
				_toast(null, "Host migrated to %s" % new_host_name)
				return

	# 2. Reconnect attempt or safe teardown
	if auto_reconnect_enabled and not _is_intentional_disconnect and last_connected_ip != "":
		_start_reconnect_flow()
	else:
		safe_room_teardown("Host disconnected. Returning to main menu.")

func _on_connected_to_server() -> void:
	if _is_reconnecting:
		_is_reconnecting = false
		_reconnect_attempt = 0
		reconnected_successfully.emit()
		_toast(null, "Reconnected to server successfully!")
	_rpc_register_player.rpc_id(1, local_username)

func _start_reconnect_flow() -> void:
	if _is_intentional_disconnect:
		return
	
	_is_reconnecting = true
	_reconnect_attempt += 1
	
	if _reconnect_attempt <= max_reconnect_attempts:
		var delay = reconnect_delay_base * _reconnect_attempt
		reconnecting_attempt.emit(_reconnect_attempt, max_reconnect_attempts)
		print("[Network] Reconnecting in %.1fs (attempt %d/%d)..." % [delay, _reconnect_attempt, max_reconnect_attempts])
		_toast(null, "Connection lost. Reconnecting (%d/%d)..." % [_reconnect_attempt, max_reconnect_attempts])
		
		await get_tree().create_timer(delay).timeout
		if _is_intentional_disconnect:
			return
		join_game(local_username, last_connected_ip, last_connected_port, true)
	else:
		_is_reconnecting = false
		_reconnect_attempt = 0
		reconnect_failed.emit()
		safe_room_teardown("Could not reconnect to server after %d attempts." % max_reconnect_attempts)

func _start_connection_timeout_check() -> void:
	await get_tree().create_timer(connection_timeout_seconds).timeout
	if _is_intentional_disconnect:
		return
	if multiplayer.has_multiplayer_peer() and multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		if multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTING:
			print("[Network] Connection attempt timed out after %.1fs" % connection_timeout_seconds)
			_on_connection_failed()

# --- RPCS FOR PLAYERS AND LOBBY SYNC ---

func set_lobby_name(new_name: String) -> void:
	if multiplayer.is_server():
		lobby_name = new_name
		_rpc_update_lobby_name.rpc(new_name)
		lobby_info_updated.emit()

@rpc("any_peer", "call_remote", "reliable")
func _rpc_register_player(username: String) -> void:
	if not multiplayer.is_server():
		return
		
	var sender_id = multiplayer.get_remote_sender_id()
	players[sender_id] = username
	
	_rpc_sync_lobby_state.rpc(players, lobby_name)
	players_updated.emit()
	_toast(load("res://Sprites/kenney_game-icons/PNG/White/2x/singleplayer.png"), players[sender_id] + " joined the game")

@rpc("authority", "call_remote", "reliable")
func _rpc_sync_lobby_state(updated_players: Dictionary, server_lobby_name: String) -> void:
	players = updated_players
	lobby_name = server_lobby_name
	players_updated.emit()
	lobby_info_updated.emit()

@rpc("authority", "call_remote", "reliable")
func _rpc_update_lobby_name(new_name: String) -> void:
	lobby_name = new_name
	lobby_info_updated.emit()

@rpc("authority", "call_remote", "reliable")
func _rpc_remove_player(peer_id: int, leaving_name: String = "") -> void:
	var name_to_show = leaving_name if leaving_name != "" else (players.get(peer_id, "Player"))
	if players.has(peer_id):
		players.erase(peer_id)
		players_updated.emit()
	_toast(load("res://Sprites/kenney_game-icons/PNG/White/2x/singleplayer.png"), name_to_show + " left the game")

# --- BROADCASTER & LISTENER CODE ---

func _process(_delta: float) -> void:
	if is_broadcasting:
		_run_broadcaster()
	if is_scanning:
		_run_listener()

func start_lan_broadcast(room_name: String = "") -> void:
	if room_name != "":
		lobby_name = room_name
		
	udp_broadcaster = PacketPeerUDP.new()
	udp_broadcaster.set_broadcast_enabled(true)
	udp_broadcaster.set_dest_address(BROADCAST_ADDRESS, LAN_PORT)
	
	is_broadcasting = true
	print("LAN Broadcasting started...")

func stop_lan_broadcast() -> void:
	is_broadcasting = false
	if udp_broadcaster:
		udp_broadcaster.close()

var broadcast_timer = 0.0
func _run_broadcaster() -> void:
	broadcast_timer += get_process_delta_time()
	if broadcast_timer >= 1.0:
		broadcast_timer = 0.0
		
		var server_data = {
			"name": lobby_name,
			"port": DEFAULT_PORT,
			"players": players.size(),
			"max_players": current_max_players
		}
		var packet_string = JSON.stringify(server_data)
		udp_broadcaster.put_packet(packet_string.to_utf8_buffer())

func start_lan_scan() -> void:
	discovered_servers.clear()
	udp_listener = PacketPeerUDP.new()
	if udp_listener.bind(LAN_PORT) == OK:
		is_scanning = true
		print("Scanning for LAN games...")
	else:
		print("Failed to start LAN scanner.")

func stop_lan_scan() -> void:
	is_scanning = false
	discovered_servers.clear()
	if udp_listener:
		udp_listener.close()

func _run_listener() -> void:
	var current_time = Time.get_ticks_msec() / 1000.0
	
	while udp_listener.get_available_packet_count() > 0:
		var server_ip = udp_listener.get_packet_ip()
		var packet_bytes = udp_listener.get_packet()
		
		if server_ip.is_empty():
			continue
			
		var packet_string = packet_bytes.get_string_from_utf8()
		var json = JSON.new()
		if json.parse(packet_string) == OK:
			var server_info = json.data
			
			if not discovered_servers.has(server_ip):
				discovered_servers[server_ip] = {
					"info": server_info,
					"last_seen": current_time
				}
				lan_server_found.emit(server_ip, server_info)
				
			discovered_servers[server_ip] = {
				"info": server_info,
				"last_seen": current_time
			}
	
	var to_remove: Array[String] = []
	for ip in discovered_servers.keys():
		if current_time - discovered_servers[ip]["last_seen"] > SERVER_TIMEOUT:
			to_remove.append(ip)

	for ip in to_remove:
		discovered_servers.erase(ip)
		lan_server_lost.emit(ip)

## CHAT
@rpc("any_peer", "call_local", "reliable")
func send_message(msg: String, username: String) -> void:
	chat_messages.append("[%s]: %s" % [username, msg])
	
	if chat_messages.size() > CHAT_MAX_LENGTH:
		chat_messages.pop_front()
	
	chat_history = "\n".join(chat_messages)
	new_message_recieved.emit()
