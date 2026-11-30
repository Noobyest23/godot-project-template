extends Control

@onready var performance_overview_label: Label = %PerformanceOverviewLabel
@onready var debug_view_mode: OptionButton = %DebugViewMode
@onready var switch_level_box: OptionButton = %SwitchLevelBox
@onready var give_item_box: OptionButton = %GiveItemBox
@onready var clear_item_box: OptionButton = %ClearItemBox
@onready var give_item_count: SpinBox = %GiveItemCount
@onready var clear_item_count: SpinBox = %ClearItemCount

# Memory Graph Sliders Array for easy iteration
@onready var mem_sliders: Array[VSlider] = [
	%MemGraphSlider1, %MemGraphSlider2, %MemGraphSlider3, %MemGraphSlider4, %MemGraphSlider5,
	%MemGraphSlider6, %MemGraphSlider7, %MemGraphSlider8, %MemGraphSlider9, %MemGraphSlider10
]
@onready var graph_peak: Label = %GraphPeak

var update_timer: float = 0.0
const UPDATE_INTERVAL: float = 0.2 # Text refresh interval (5 times per second)

# Separate timer and interval for the memory graph (e.g., update every 1.0 second)
var graph_update_timer: float = 0.0
const GRAPH_UPDATE_INTERVAL: float = 3.0 

# Rolling history for the 10 memory graph bars/sliders
var mem_history: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]

func _ready() -> void:
	debug_view_mode.item_selected.connect(_debug_render_mode_changed)
	
	%Freecam.toggled.connect(_freecam)
	%TP.pressed.connect(_tp)
	%Godmode.toggled.connect(_godmode)
	
	var levels = DirAccess.get_files_at("res://Scenes/Levels/")
	for level in levels:
		if level.ends_with(".tscn") or level.ends_with(".scn"):
			var level_name = level.get_file()
			switch_level_box.add_item(level_name)
	
	%SwitchLevelConfirm.pressed.connect(_level_select)
	
	## Items cheats
	var items = DirAccess.get_files_at("res://Resources/Items/")
	if items.size() == 0:
		$TabContainer/Cheats/Items.visible = false
	else:
		for item in items:
			if item.ends_with(".tres") or item.ends_with(".res"):
				var item_file_name = item.get_file()
				give_item_box.add_item(item_file_name)
				clear_item_box.add_item(item_file_name)
		
		%GiveConfirm.pressed.connect(_give_item)
		%ClearConfirm.pressed.connect(_clear_item)
	
	TreeRefs.level_manager.level_changed.connect(_on_level_manager_level_changed)
	_setup_play_services_tab()
	_setup_shader_benchmark_ui()

var is_mouse_captured : bool = false

func _on_level_manager_level_changed() -> void:
	var player = _get_player()
	if player:
		var inv = player.find_child("Inv")
		if !inv:
			$TabContainer/Cheats/Items.visible = false
		else:
			$TabContainer/Cheats/Items.visible = true

func _process(delta: float) -> void:
	if not performance_overview_label:
		return

	var mem_usage_mb = float(OS.get_static_memory_usage()) / 1048576.0
	var mem_peak_mb = float(OS.get_static_memory_peak_usage()) / 1048576.0

	# 1. Update text fields frequently (smooth text readout)
	update_timer += delta
	if update_timer >= UPDATE_INTERVAL:
		update_timer = 0.0
		
		var fps = Engine.get_frames_per_second()
		var frame_time_ms = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		var physics_time_ms = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		var draw_calls = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var vram_mb = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0

		var net_info = ""
		if multiplayer.has_multiplayer_peer() and NetworkHandler:
			var rtt = NetworkHandler.get_rtt_ms(1)
			var loss = NetworkHandler.get_packet_loss_percentage(1)
			net_info = "\nPing (RTT): %d ms | Packet Loss: %.1f%%" % [rtt, loss]

		performance_overview_label.text = "FPS: %d (%.2f ms) | Physics: %.2f ms\nDraw Calls: %s | VRAM: %s MB\nRAM: %s MB (Peak: %s MB)%s" % [
			fps,
			frame_time_ms,
			physics_time_ms,
			format_with_commas(draw_calls),
			format_with_commas(int(vram_mb)),
			format_with_commas(int(mem_usage_mb)), 
			format_with_commas(int(mem_peak_mb)),
			net_info
		]
		graph_peak.text = "Peak: " + format_with_commas(int(mem_peak_mb)) + " MB"

	# 2. Update memory graph sliders less frequently (slower graph scrolling)
	graph_update_timer += delta
	if graph_update_timer >= GRAPH_UPDATE_INTERVAL:
		graph_update_timer = 0.0
		
		# Update memory graph history (push new value, pop oldest)
		mem_history.pop_front()
		mem_history.append(mem_usage_mb)
		
		# Determine current ceiling (use peak memory or at least 1MB to avoid division by zero)
		var graph_max = max(mem_peak_mb, 1.0)
		
		# Update each slider's max value and current value to reflect history
		for i in range(mem_sliders.size()):
			var slider = mem_sliders[i]
			if slider:
				slider.max_value = graph_max
				slider.value = mem_history[i]

# Helper function to add comma separators to numbers
func format_with_commas(number: int) -> String:
	var s = str(number)
	var out = ""
	var count = 0
	for i in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "," + out
		out = s[i] + out
		count += 1
	return out

func _debug_render_mode_changed(option: int):
	var viewport = get_viewport()
	viewport.debug_draw = option

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_panel"):
		if visible:
			visible = false
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if is_mouse_captured else Input.MOUSE_MODE_VISIBLE
		else:
			is_mouse_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
			visible = true
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _get_player() -> Node:
	if TreeRefs.player:
		return TreeRefs.player.get_parent()
	else:
		printerr("'Player' has not been set yet")
		return null

func _freecam(enabled: bool) -> void:
	var player = _get_player()
	if player:
		var camera = player.find_child("Camera2D")
		if camera:
			camera.current = !enabled
		else:
			camera = player.find_child("Camera3D")
			camera.current = !enabled
		
		if !camera:
			return
		
		if (enabled):
			var new_camera = Camera2D.new()
			new_camera.current = true
			add_child(camera, true)
		else:
			var c_cam = find_child("Camera2D")
			if c_cam:
				c_cam.queue_free()
			else:
				c_cam = find_child("Camera3D")
				c_cam.queue_free()

func _godmode(enabled: bool) -> void:
	var player = _get_player()
	if player:
		var damageable = player.get_node_or_null("Damageable")
		if damageable:
			damageable.god_mode = enabled

func _tp() -> void:
	var player = _get_player()
	if player:
		player.global_position = Vector3(%TPX.value, %TPY.value, %TPZ.value)

func _level_select() -> void:
	var option = switch_level_box.selected
	var level = switch_level_box.get_item_text(option)
	if FileAccess.file_exists("res://Scenes/Levels/" + level):
		TreeRefs.level_manager.switch_level("res://Scenes/Levels/" + level)
		visible = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if is_mouse_captured else Input.MOUSE_MODE_VISIBLE

func _give_item() -> void:
	var option = give_item_box.selected
	var item = give_item_box.get_item_text(option)
	if FileAccess.file_exists("res://Resources/Items/" + item):
		var inv = _get_player().find_child("Inv")
		inv.request_insert.rpc("res://Resources/Items/" + item, give_item_count.value)

func _clear_item() -> void:
	var option = give_item_box.selected
	var item = give_item_box.get_item_text(option)
	if option == 0:
		var inv = _get_player().find_child("Inv")
		inv.clear()
		return
	if FileAccess.file_exists("res://Resources/Items/" + item):
		var inv = _get_player().find_child("Inv")
		inv.request_remove.rpc("res://Resources/Items/" + item, give_item_count.value)

var _services_auth_label: Label
var _services_owned_label: Label
var _test_score: int = 100

func _setup_play_services_tab() -> void:
	var scroll = ScrollContainer.new()
	scroll.name = "Play Services"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	
	var vbox = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(vbox)
	
	# 1. Authentication
	var auth_header = Label.new()
	auth_header.text = "Google Play Authentication"
	auth_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(auth_header)
	
	_services_auth_label = Label.new()
	_services_auth_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_services_auth_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_services_auth_label.text = "Status: Initializing..."
	vbox.add_child(_services_auth_label)
	
	var auth_hbox = HBoxContainer.new()
	var btn_sign_in = Button.new()
	btn_sign_in.text = "Sign In"
	btn_sign_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_sign_in.pressed.connect(func():
		var ps = get_node_or_null("/root/PlayServices")
		if ps and ps.has_method("sign_in"):
			ps.sign_in()
			_update_services_ui()
	)
	auth_hbox.add_child(btn_sign_in)
	
	var btn_sign_out = Button.new()
	btn_sign_out.text = "Sign Out"
	btn_sign_out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_sign_out.pressed.connect(func():
		var ps = get_node_or_null("/root/PlayServices")
		if ps and ps.has_method("sign_out"):
			ps.sign_out()
			_update_services_ui()
	)
	auth_hbox.add_child(btn_sign_out)
	vbox.add_child(auth_hbox)
	
	# 2. Cloud Saves
	var cs_header = Label.new()
	cs_header.text = "Cloud Saves (Google Play Snapshots)"
	cs_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(cs_header)
	
	var cs_hbox = HBoxContainer.new()
	var btn_cloud_save = Button.new()
	btn_cloud_save.text = "Sync Slot to Cloud"
	btn_cloud_save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_cloud_save.pressed.connect(func():
		var ps = get_node_or_null("/root/PlayServices")
		if ps and ps.has_method("sync_save_to_cloud"):
			ps.sync_save_to_cloud()
	)
	cs_hbox.add_child(btn_cloud_save)
	
	var btn_cloud_load = Button.new()
	btn_cloud_load.text = "Load from Cloud"
	btn_cloud_load.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_cloud_load.pressed.connect(func():
		var ps = get_node_or_null("/root/PlayServices")
		if ps and ps.has_method("load_save_from_cloud"):
			ps.load_save_from_cloud()
	)
	cs_hbox.add_child(btn_cloud_load)
	vbox.add_child(cs_hbox)
	
	var btn_show_saves = Button.new()
	btn_show_saves.text = "Show Cloud Saves UI"
	btn_show_saves.pressed.connect(func():
		var ps = get_node_or_null("/root/PlayServices")
		if ps and ps.has_method("show_saved_games"):
			ps.show_saved_games()
	)
	vbox.add_child(btn_show_saves)
	
	# 3. Achievements & Leaderboards
	var ach_header = Label.new()
	ach_header.text = "Achievements & Leaderboards"
	ach_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(ach_header)
	
	var ach_hbox = HBoxContainer.new()
	var btn_ach = Button.new()
	btn_ach.text = "Unlock 'First Steps'"
	btn_ach.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_ach.pressed.connect(func():
		var ps = get_node_or_null("/root/PlayServices")
		if ps and ps.has_method("unlock_achievement"):
			ps.unlock_achievement("CgkI_mock_first_steps")
	)
	ach_hbox.add_child(btn_ach)
	
	var btn_show_ach = Button.new()
	btn_show_ach.text = "Show GPGS UI"
	btn_show_ach.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_show_ach.pressed.connect(func():
		var ps = get_node_or_null("/root/PlayServices")
		if ps and ps.has_method("show_achievements"):
			ps.show_achievements()
	)
	ach_hbox.add_child(btn_show_ach)
	vbox.add_child(ach_hbox)
	
	var lb_hbox = HBoxContainer.new()
	var btn_submit_score = Button.new()
	btn_submit_score.text = "Submit Score (+100)"
	btn_submit_score.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_submit_score.pressed.connect(func():
		_test_score += 100
		var ps = get_node_or_null("/root/PlayServices")
		if ps and ps.has_method("submit_score"):
			ps.submit_score("leaderboard_high_scores", _test_score)
	)
	lb_hbox.add_child(btn_submit_score)
	
	var btn_show_lb = Button.new()
	btn_show_lb.text = "Show Leaderboards"
	btn_show_lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_show_lb.pressed.connect(func():
		var ps = get_node_or_null("/root/PlayServices")
		if ps and ps.has_method("show_all_leaderboards"):
			ps.show_all_leaderboards()
	)
	lb_hbox.add_child(btn_show_lb)
	vbox.add_child(lb_hbox)
	
	# 4. In-App Reviews & Updates
	var ru_header = Label.new()
	ru_header.text = "Reviews & In-App Updates"
	ru_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(ru_header)
	
	var ru_hbox = HBoxContainer.new()
	var btn_review = Button.new()
	btn_review.text = "Prompt Review (Force)"
	btn_review.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_review.pressed.connect(func():
		var ps = get_node_or_null("/root/PlayServices")
		if ps and ps.has_method("request_review"):
			ps.request_review(true)
	)
	ru_hbox.add_child(btn_review)
	
	var btn_update = Button.new()
	btn_update.text = "Check Update"
	btn_update.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_update.pressed.connect(func():
		var ps = get_node_or_null("/root/PlayServices")
		if ps and ps.has_method("check_for_updates"):
			ps.check_for_updates()
	)
	ru_hbox.add_child(btn_update)
	vbox.add_child(ru_hbox)
	
	# 5. Billing (IAP)
	var iap_header = Label.new()
	iap_header.text = "Google Play Billing (IAP)"
	iap_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(iap_header)
	
	var iap_hbox = HBoxContainer.new()
	var btn_buy_coins = Button.new()
	btn_buy_coins.text = "Buy 100 Coins ($0.99)"
	btn_buy_coins.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_buy_coins.pressed.connect(func():
		var ps = get_node_or_null("/root/PlayServices")
		if ps and ps.has_method("purchase_product"):
			ps.purchase_product("coins_100")
			_update_services_ui()
	)
	iap_hbox.add_child(btn_buy_coins)
	
	var btn_buy_ads = Button.new()
	btn_buy_ads.text = "Buy Remove Ads ($2.99)"
	btn_buy_ads.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_buy_ads.pressed.connect(func():
		var ps = get_node_or_null("/root/PlayServices")
		if ps and ps.has_method("purchase_product"):
			ps.purchase_product("remove_ads")
			_update_services_ui()
	)
	iap_hbox.add_child(btn_buy_ads)
	vbox.add_child(iap_hbox)
	
	var btn_restore = Button.new()
	btn_restore.text = "Restore Purchases"
	btn_restore.pressed.connect(func():
		var ps = get_node_or_null("/root/PlayServices")
		if ps and ps.has_method("restore_purchases"):
			ps.restore_purchases()
			_update_services_ui()
	)
	vbox.add_child(btn_restore)
	
	_services_owned_label = Label.new()
	_services_owned_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_services_owned_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_services_owned_label.text = "Owned Entitlements: None"
	vbox.add_child(_services_owned_label)
	
	$TabContainer.add_child(scroll)
	_update_services_ui()

func _update_services_ui() -> void:
	var ps = get_node_or_null("/root/PlayServices")
	if not ps:
		return
	if _services_auth_label:
		if ps.has_method("is_authenticated") and ps.is_authenticated():
			var player = ps.get_current_player()
			var p_name = player.display_name if player else "Authenticated"
			_services_auth_label.text = "Status: Signed In (%s)" % p_name
		else:
			_services_auth_label.text = "Status: Signed Out / Guest"
	
	if _services_owned_label:
		if "billing" in ps and ps.billing and ps.billing.has_method("get_owned_product_ids"):
			var owned = ps.billing.get_owned_product_ids()
			_services_owned_label.text = "Owned Entitlements: " + (", ".join(owned) if owned.size() > 0 else "None")

func _setup_shader_benchmark_ui() -> void:
	var perf_tab = get_node_or_null("TabContainer/Performance")
	if not perf_tab:
		return
	
	var box = HBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	
	var btn = Button.new()
	btn.text = "Benchmark Shader Compilation"
	btn.custom_minimum_size = Vector2(200, 28)
	box.add_child(btn)
	
	var status_label = Label.new()
	status_label.text = "Ready to profile shader warm-up"
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	
	btn.pressed.connect(func():
		status_label.text = "Profiling shader compilation..."
		btn.disabled = true
		var warmup = ShaderWarmup.new()
		add_child(warmup)
		var report = await warmup.run_benchmark(get_tree())
		warmup.queue_free()
		
		status_label.text = "Warmed %d mats in %.1fms (avg %.2fms, peak frame %.1fms)" % [
			report.get("total_materials", 0),
			report.get("total_duration_ms", 0.0),
			report.get("avg_ms_per_material", 0.0),
			report.get("peak_frame_ms", 0.0)
		]
		btn.disabled = false
		if TreeRefs and TreeRefs.toaster:
			TreeRefs.toaster.toast(null, "Shader benchmark complete!")
	)
	
	perf_tab.add_child(box)
	perf_tab.add_child(status_label)
