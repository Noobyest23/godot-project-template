extends Control

@onready var main_panel: Panel = %MainPanel
@onready var browser_panel: Panel = %BrowserPanel
@onready var room_name_input: LineEdit = %RoomNameInput
@onready var server_list_container: VBoxContainer = %ServerListContainer
@export_file var next_level: String

func _ready() -> void:
	if TreeRefs and TreeRefs.pause_menu:
		TreeRefs.pause_menu.ignore_keybind = true
	%Singleplayer.connect("pressed", _enter_game)
	%Multiplayer.connect("pressed", _open_server_panel)
	%Settings.connect("pressed", _open_settings)
	%RandomizeName.connect("pressed", _randomize_username)
	
	%HostLan.connect("pressed", _host_game)
	%StartMultiplayer.connect("pressed", _enter_game.rpc)
	%LeaveLobby.connect("pressed", _leave_lobby)
	
	%ExitServerList.connect("pressed", _close_server_panel)
	%UsernameInput.max_length = NetworkHandler.USERNAME_LENGTH_LIMIT
	
	%Quit.connect("pressed", get_tree().quit)
	
	NetworkHandler.players_updated.connect(_player_list_updated)
	
	NetworkHandler.lan_server_found.connect(func(_ip, _info): _server_list_updated())
	NetworkHandler.lan_server_lost.connect(func(_ip): _server_list_updated())
	
	if NetworkHandler.local_username == "":
		_randomize_username()
		var file = FileAccess.open("user://username.txt", FileAccess.WRITE)
		file.store_string(NetworkHandler.local_username)
	
	%UsernameInput.text = NetworkHandler.local_username
	
	%MainLayer.connect("visibility_changed", _on_main_panel_visiblity_changed)
	%BrowserLayer.connect("visibility_changed", _on_server_panel_visibility_changed)
	
	%MainLayer.show()
	%Singleplayer.grab_focus()
	%LobbyMenu.hide()
	_setup_direct_connect_ui()
	
	%Itch.pressed.connect(_open_itch_link)
	%Discord.pressed.connect(_open_discord_link)
	
	%Credits.pressed.connect(_on_credits_pressed)
	if has_node("%ExitCredits"):
		%ExitCredits.pressed.connect(_close_credits)
	_update_credits_ui()
	
	

@rpc("any_peer", "call_local")
func _enter_game() -> void:
	if NetworkHandler.is_scanning:
		NetworkHandler.stop_lan_scan()
	TreeRefs.level_manager.switch_level(next_level)
	TreeRefs.pause_menu.ignore_keybind = false

func _open_server_panel() -> void:
	%BrowserLayer.active_layer = true
	%HostLan.grab_focus()
	NetworkHandler.start_lan_scan()

func _close_server_panel() -> void:
	%MainLayer.active_layer = true
	main_panel.show()
	NetworkHandler.stop_lan_scan()
	%Singleplayer.grab_focus()

func _open_settings() -> void:
	TreeRefs.pause_menu._open()

func _on_main_panel_visiblity_changed() -> void:
	if %MainLayer.visible:
		%Singleplayer.grab_focus()

func _on_server_panel_visibility_changed() -> void:
	if %BrowserLayer.visible:
		%HostLan.grab_focus()

func _server_list_updated() -> void:
	for child in server_list_container.get_children():
		child.queue_free()
	
	for ip in NetworkHandler.discovered_servers.keys():
		var server_data = NetworkHandler.discovered_servers[ip]["info"]
		var button = Button.new()
		button.text = "%s (%d/%d)" % [server_data["name"], server_data["players"], server_data["max_players"]]
		
		# Value-bound lambda fix for iterators
		button.pressed.connect(
			func(target_ip = ip): 
				NetworkHandler.join_game(%UsernameInput.text, target_ip)
				%LobbyMenu.show()
		)
		server_list_container.add_child(button)

func _sync_lobby() -> void:
	%LobbyName.text = NetworkHandler.lobby_name
	%LobbyMenu.show()
	
	var children = %PlayerList.get_children()
	for child in children:
		child.queue_free()
	
	var player_ids = NetworkHandler.players.keys()
	
	for id in player_ids:
		var label = Label.new()
		%PlayerList.add_child(label)
		label.text = NetworkHandler.players[id] + (" (Host)" if id == 1 else "")
	
	if player_ids.is_empty():
		return
	# Only able to start if we are host
	%StartMultiplayer.disabled = true if NetworkHandler.local_username != NetworkHandler.players[1] else false
	
	

func _randomize_username() -> void:
	var a = word_pairs.keys()
	var b = word_pairs.values()
	%UsernameInput.text = a.pick_random().capitalize() + b.pick_random().capitalize() + str(randi_range(1000, 9999))
	NetworkHandler.local_username = %UsernameInput.text
	var file = FileAccess.open("user://username.txt", FileAccess.WRITE)
	file.store_string(NetworkHandler.local_username)

func _host_game() -> void:
	NetworkHandler.host_game(%UsernameInput.text, %RoomNameInput.text)
	NetworkHandler.start_lan_broadcast()
	_sync_lobby()

func _player_list_updated() -> void:
	_sync_lobby()

func _leave_lobby() -> void:
	NetworkHandler.disconnect_network()
	%LobbyMenu.hide()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_menu_open") or event.is_action_pressed("ui_cancel"):
		if %BrowserLayer.active_layer:
			_close_server_panel()
			get_viewport().set_input_as_handled()
		elif %CreditsLayer.active_layer:
			_close_credits()
			get_viewport().set_input_as_handled()

var word_pairs: Dictionary = {
	"Swift": "Falcon",
	"Silent": "Forest",
	"Golden": "Sunlight",
	"Ancient": "Temple",
	"Brave": "Knight",
	"Crimson": "Banner",
	"Heavy": "Hammer",
	"Bright": "Beacon",
	"Dark": "Shadow",
	"Fierce": "Dragon",
	"Gentle": "Breeze",
	"Hollow": "Echo",
	"Iron": "Shield",
	"Jolly": "Sailor",
	"Keen": "Blade",
	"Loud": "Thunder",
	"Mystic": "Rune",
	"Noble": "Steed",
	"Outer": "Space",
	"Proud": "Lion",
	"Resonant": "Whisper",
	"Rough": "Ocean",
	"Silver": "Moon",
	"Tiny": "Spark",
	"Urban": "Street",
	"Vast": "Desert",
	"Wild": "River",
	"Young": "Sprout",
	"Zealous": "Scholar",
	"Bitter": "Frost",
	"Calm": "Harbor",
	"Distant": "Star",
	"Eager": "Scout",
	"Frozen": "Lake",
	"Giant": "Redwood",
	"Buried": "Treasure",
	"Infinite": "Void",
	"Jagged": "Cliff",
	"Kind": "Stranger",
	"Luminous": "Orb",
	"Mighty": "Tower",
	"Nimble": "Rogue",
	"Old": "Scroll",
	"Peaceful": "Valley",
	"Quick": "Fox",
	"Radiant": "Dawn",
	"Serene": "Meadow",
	"Stormy": "Sky",
	"Twinkling": "Lantern",
	"Unseen": "Path",
	"Astral": "Comet",
	"Blazing": "Phoenix",
	"Celestial": "Realm",
	"Daring": "Explorer",
	"Electric": "Storm",
	"Fearless": "Captain",
	"Glorious": "Crown",
	"Hidden": "Passage",
	"Ivory": "Throne",
	"Jade": "Amulet",
	"Knightly": "Honor",
	"Lunar": "Eclipse",
	"Midnight": "Stalker",
	"Nebular": "Cloud",
	"Obsidian": "Shard",
	"Prismatic": "Prism",
	"Quantum": "Core",
	"Restless": "Wanderer",
	"Starlight": "Glimmer",
	"Thunderous": "Roar",
	"Untamed": "Wilderness",
	"Valiant": "Hero",
	"Wandering": "Minstrel",
	"Xanthic": "Amber",
	"Yawning": "Chasm",
	"Zenith": "Peak",
	"Amber": "Glow",
	"Boundless": "Horizon",
	"Cosmic": "Dust",
	"Dazzling": "Gem",
	"Ethereal": "Spirit",
	"Frosty": "Tundra",
	"Gilded": "Chalice",
	"Howling": "Wind",
	"Imperial": "Guard",
	"Jubilant": "Crowd",
	"Kinetic": "Energy",
	"Legendary": "Sword",
	"Majestic": "Eagle",
	"Northern": "Light",
	"Opal": "Ring",
	"Phantom": "Ship",
	"Quiet": "Haven",
	"Roaring": "Flame",
	"Shattered": "Mirror",
	"Timeless": "Relic",
	"Uncharted": "Island",
	"Velvet": "Night",
	"Wicked": "Sorcerer",
	"Zephyr": "Wind"
}

func _setup_direct_connect_ui() -> void:
	var vbox = %BrowserPanel.get_node_or_null("VBoxContainer")
	if not vbox:
		return
	
	var direct_box = HBoxContainer.new()
	direct_box.name = "DirectConnectBar"
	direct_box.add_theme_constant_override("separation", 6)
	
	var label = Label.new()
	label.text = "Direct / WiFi IP:"
	direct_box.add_child(label)
	
	var ip_input = LineEdit.new()
	ip_input.placeholder_text = "e.g. 192.168.49.1:7070"
	ip_input.custom_minimum_size = Vector2(180, 0)
	direct_box.add_child(ip_input)
	
	var join_btn = Button.new()
	join_btn.text = "Direct Join"
	join_btn.pressed.connect(func():
		var target = ip_input.text.strip_edges()
		if target == "":
			target = "127.0.0.1"
		var port = NetworkHandler.DEFAULT_PORT
		if target.contains(":"):
			var parts = target.split(":")
			target = parts[0]
			port = int(parts[1]) if parts[1].is_valid_int() else port
		NetworkHandler.join_game(%UsernameInput.text, target, port)
		%LobbyMenu.show()
	)
	direct_box.add_child(join_btn)
	
	var wifi_direct_btn = Button.new()
	wifi_direct_btn.text = "WiFi Direct Preset"
	wifi_direct_btn.tooltip_text = "Quickly sets IP to Android WiFi Direct / Hotspot default (192.168.49.1)"
	wifi_direct_btn.pressed.connect(func():
		ip_input.text = "192.168.49.1"
		NetworkHandler.join_game(%UsernameInput.text, "192.168.49.1")
		%LobbyMenu.show()
	)
	direct_box.add_child(wifi_direct_btn)
	
	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	direct_box.add_child(spacer)
	
	var my_ip = NetworkHandler.get_primary_local_ip()
	var my_ip_label = Label.new()
	my_ip_label.text = "My IP: %s" % my_ip
	my_ip_label.modulate = Color(0.7, 0.85, 1.0)
	direct_box.add_child(my_ip_label)
	
	var copy_btn = Button.new()
	copy_btn.text = "Copy"
	copy_btn.pressed.connect(func():
		DisplayServer.clipboard_set(my_ip)
		if TreeRefs and TreeRefs.toaster:
			TreeRefs.toaster.toast(null, "Local IP copied: %s" % my_ip)
	)
	direct_box.add_child(copy_btn)
	
	vbox.add_child(direct_box)
	vbox.move_child(direct_box, 1)

func _open_itch_link() -> void:
	OS.shell_open("https://noobyest.itch.io")

func _open_discord_link() -> void:
	OS.shell_open("https://discord.gg/jgqNbfaM8H")

func _on_credits_pressed() -> void:
	_update_credits_ui()
	%CreditsLayer.active_layer = true
	if has_node("%ExitCredits"):
		%ExitCredits.grab_focus()

func _close_credits() -> void:
	%MainLayer.active_layer = true
	%Credits.grab_focus()

func _update_credits_ui() -> void:
	if not has_node("%CreditsContainer"):
		return
	var container = %CreditsContainer
	for child in container.get_children():
		child.queue_free()
	
	var file = FileAccess.open("res://credits.txt", FileAccess.READ)
	if not file:
		printerr("Could not open res://credits.txt")
		_add_godot_credit_entry(container)
		return
	
	var is_first_section = true
	while not file.eof_reached():
		var raw_line = file.get_line()
		var line = raw_line.strip_edges()
		if line.is_empty():
			continue
		
		var url_pos = line.find("http://")
		if url_pos == -1:
			url_pos = line.find("https://")
		
		if url_pos != -1:
			var text_part = line.substr(0, url_pos).strip_edges()
			if text_part.ends_with(","):
				text_part = text_part.trim_suffix(",").strip_edges()
			elif text_part.ends_with("-"):
				text_part = text_part.trim_suffix("-").strip_edges()
			
			var url_part = line.substr(url_pos).strip_edges()
			
			var link_btn = LinkButton.new()
			link_btn.text = text_part if not text_part.is_empty() else url_part
			link_btn.uri = url_part
			link_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			link_btn.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
			link_btn.add_theme_font_size_override("font_size", 24)
			container.add_child(link_btn)
		else:
			# Section Header (e.g. "Images & Textures", "Code", "Fonts")
			if not is_first_section:
				var spacer = Control.new()
				spacer.custom_minimum_size = Vector2(0, 10)
				container.add_child(spacer)
			is_first_section = false
			
			var header_label = Label.new()
			header_label.text = line
			header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			header_label.add_theme_font_size_override("font_size", 20)
			header_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.44))
			container.add_child(header_label)
	
	file.close()
	
	# Keep Godot entry even though it's not in credits.txt
	_add_godot_credit_entry(container)

func _add_godot_credit_entry(container: VFlowContainer) -> void:
	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(0, 10)
	container.add_child(spacer)
	
	var hbox = HBoxContainer.new()
	hbox.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hbox.add_theme_constant_override("separation", 8)
	
	var godot_btn = LinkButton.new()
	godot_btn.text = "Godot Engine"
	godot_btn.uri = "https://godotengine.org/"
	godot_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	godot_btn.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	godot_btn.add_theme_font_size_override("font_size", 16)
	hbox.add_child(godot_btn)
	
	var logo_tex = load("res://Sprites/logos/godot(1).svg")
	if logo_tex:
		var tex_rect = TextureRect.new()
		tex_rect.texture = logo_tex
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.custom_minimum_size = Vector2(24, 24)
		tex_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hbox.add_child(tex_rect)
	
	container.add_child(hbox)
