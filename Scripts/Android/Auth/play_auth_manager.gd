@icon("res://addons/at-icons/node/user.svg")
class_name PlayAuthManager
extends Node

## Manages Google Play Games Services authentication, silent sign-in,
## player profile loading, and account linking.

signal authenticated(player: PlayGamesPlayer)
signal authentication_failed(error_message: String)
signal signed_out()
signal account_linked(player_id: String, display_name: String)
signal server_side_access_token_received(token: String)

@export var auto_silent_sign_in: bool = true
@export var auto_link_username_to_network: bool = true
@export var mock_in_editor: bool = true

var current_player: PlayGamesPlayer = null
var is_authenticated: bool = false

var _sign_in_client: PlayGamesSignInClient = null
var _players_client: PlayGamesPlayersClient = null

func _enter_tree() -> void:
	# Ensure GodotPlayGameServices is initialized early
	if GodotPlayGameServices:
		GodotPlayGameServices.initialize()

func _ready() -> void:
	_setup_clients()
	if auto_silent_sign_in:
		silent_sign_in()

func _setup_clients() -> void:
	_sign_in_client = PlayGamesSignInClient.new()
	add_child(_sign_in_client)
	_sign_in_client.user_authenticated.connect(_on_user_authenticated)
	_sign_in_client.server_side_access_requested.connect(_on_server_side_access_requested)

	_players_client = PlayGamesPlayersClient.new()
	add_child(_players_client)
	_players_client.current_player_loaded.connect(_on_current_player_loaded)

## Initiates silent sign-in check on startup
func silent_sign_in() -> void:
	print("[PlayAuth] Checking Google Play Games silent sign-in...")
	if GodotPlayGameServices.android_plugin:
		_sign_in_client.is_authenticated()
	else:
		if mock_in_editor:
			_mock_sign_in()
		else:
			is_authenticated = false
			authentication_failed.emit("Google Play Games Services plugin not found on this platform.")

## Explicit manual sign-in (e.g., from UI button)
func sign_in() -> void:
	print("[PlayAuth] Requesting manual Google Play sign-in...")
	if GodotPlayGameServices.android_plugin:
		_sign_in_client.sign_in()
	else:
		if mock_in_editor:
			_mock_sign_in()
		else:
			authentication_failed.emit("Google Play Games Services plugin not available.")

## Signs out / resets local auth session
func sign_out() -> void:
	print("[PlayAuth] Signing out...")
	is_authenticated = false
	current_player = null
	signed_out.emit()
	if TreeRefs.toaster:
		TreeRefs.toaster.toast(null, "Signed out of Google Play")

func _on_user_authenticated(authenticated_status: bool) -> void:
	print("[PlayAuth] Google Play user authenticated status: ", authenticated_status)
	is_authenticated = authenticated_status
	if is_authenticated:
		# Fetch the full player profile
		_players_client.load_current_player(false)
	else:
		authentication_failed.emit("Player is not authenticated with Google Play Games.")

func _on_current_player_loaded(player: PlayGamesPlayer) -> void:
	if not player:
		printerr("[PlayAuth] Player profile returned null.")
		authentication_failed.emit("Failed to load player profile.")
		return
	
	current_player = player
	print("[PlayAuth] Signed in as: %s (ID: %s)" % [player.display_name, player.player_id])
	authenticated.emit(current_player)

	if auto_link_username_to_network:
		link_account_to_local_username()

	if TreeRefs.toaster:
		TreeRefs.toaster.toast(null, "Google Play: Welcome, %s!" % player.display_name)

## Links the Google Play player tag to NetworkHandler's local username
func link_account_to_local_username() -> void:
	if not current_player:
		return
	
	var sanitized_name = current_player.display_name.strip_edges()
	if sanitized_name != "":
		if NetworkHandler:
			NetworkHandler.local_username = sanitized_name
		
		var file = FileAccess.open("user://username.txt", FileAccess.WRITE)
		if file:
			file.store_string(sanitized_name)
			file.close()
		
		print("[PlayAuth] Linked Google Play profile '%s' to local username." % sanitized_name)
		account_linked.emit(current_player.player_id, sanitized_name)

## Requests OAuth 2.0 auth code for server-side account linking
func request_server_side_access(server_client_id: String, force_refresh_token: bool = false) -> void:
	if GodotPlayGameServices.android_plugin and _sign_in_client:
		_sign_in_client.request_server_side_access(server_client_id, force_refresh_token)
	elif mock_in_editor:
		_on_server_side_access_requested("MOCK_SERVER_AUTH_CODE_" + str(Time.get_ticks_msec()))

func _on_server_side_access_requested(token: String) -> void:
	print("[PlayAuth] Server-side access token received.")
	server_side_access_token_received.emit(token)

# --- Mock Authentication for Testing ---
func _mock_sign_in() -> void:
	print("[PlayAuth Mock] Simulating Google Play sign-in.")
	var mock_dict := {
		"playerId": "MOCK_GPGS_PLAYER_777",
		"displayName": "PlayGamesTester",
		"title": "Challenger",
		"friendStatus": "NO_RELATIONSHIP",
		"friendsListVisibilityStatus": "VISIBLE",
		"retrievedTimestamp": int(Time.get_unix_time_from_system())
	}
	var mock_player := PlayGamesPlayer.new(mock_dict)
	is_authenticated = true
	current_player = mock_player
	authenticated.emit(mock_player)

	if auto_link_username_to_network:
		link_account_to_local_username()

	if TreeRefs.toaster:
		TreeRefs.toaster.toast(null, "Google Play: Signed In as %s (Mock)" % mock_player.display_name)
