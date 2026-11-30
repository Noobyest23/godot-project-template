@icon("res://addons/at-icons/node/cloud.svg")
class_name PlayServicesManager
extends Node

## Central Google Play Services & Android Services facade.
## Coordinates Authentication, Cloud Saves, Achievements, Leaderboards,
## In-App Reviews, In-App Updates, and Google Play Billing (IAP).

const PlayAuthManagerClass = preload("res://Scripts/Android/Auth/play_auth_manager.gd")
const PlayCloudSaveManagerClass = preload("res://Scripts/Android/CloudSave/play_cloud_save_manager.gd")
const PlayAchievementsManagerClass = preload("res://Scripts/Android/Achievements/play_achievements_manager.gd")
const PlayLeaderboardsManagerClass = preload("res://Scripts/Android/Leaderboards/play_leaderboards_manager.gd")
const PlayReviewManagerClass = preload("res://Scripts/Android/Reviews/play_review_manager.gd")
const PlayUpdateManagerClass = preload("res://Scripts/Android/Updates/play_update_manager.gd")
const PlayBillingManagerClass = preload("res://Scripts/Android/Billing/play_billing_manager.gd")
const IAPCatalogClass = preload("res://Scripts/Android/Billing/iap_catalog.gd")

signal services_initialized()
signal player_signed_in(player: PlayGamesPlayer)
signal player_signed_out()

@export var default_catalog: Resource = preload("res://Resources/Billing/default_iap_catalog.tres")
@export var enable_auth: bool = true
@export var enable_cloud_saves: bool = true
@export var enable_achievements: bool = true
@export var enable_leaderboards: bool = true
@export var enable_reviews: bool = true
@export var enable_updates: bool = true
@export var enable_billing: bool = true
@export var mock_in_editor: bool = true

var auth: Node
var cloud_saves: Node
var achievements: Node
var leaderboards: Node
var reviews: Node
var updates: Node
var billing: Node

func _enter_tree() -> void:
	if TreeRefs:
		TreeRefs.set("play_services", self)

func _ready() -> void:
	_initialize_subsystems()

func _initialize_subsystems() -> void:
	# 1. Authentication
	auth = PlayAuthManagerClass.new()
	auth.name = "PlayAuthManager"
	auth.set("mock_in_editor", mock_in_editor)
	add_child(auth)
	auth.connect("authenticated", _on_auth_success)
	auth.connect("signed_out", _on_auth_signed_out)

	# 2. Cloud Saves
	cloud_saves = PlayCloudSaveManagerClass.new()
	cloud_saves.name = "PlayCloudSaveManager"
	cloud_saves.set("mock_in_editor", mock_in_editor)
	add_child(cloud_saves)

	# 3. Achievements
	achievements = PlayAchievementsManagerClass.new()
	achievements.name = "PlayAchievementsManager"
	achievements.set("mock_in_editor", mock_in_editor)
	add_child(achievements)

	# 4. Leaderboards
	leaderboards = PlayLeaderboardsManagerClass.new()
	leaderboards.name = "PlayLeaderboardsManager"
	leaderboards.set("mock_in_editor", mock_in_editor)
	add_child(leaderboards)

	# 5. In-App Reviews
	reviews = PlayReviewManagerClass.new()
	reviews.name = "PlayReviewManager"
	reviews.set("mock_in_editor", mock_in_editor)
	add_child(reviews)

	# 6. In-App Updates
	updates = PlayUpdateManagerClass.new()
	updates.name = "PlayUpdateManager"
	updates.set("mock_in_editor", mock_in_editor)
	add_child(updates)

	# 7. Google Play Billing
	billing = PlayBillingManagerClass.new()
	billing.name = "PlayBillingManager"
	billing.set("catalog", default_catalog)
	billing.set("mock_in_editor", mock_in_editor)
	add_child(billing)

	print("[PlayServices] All Google Play Services subsystems initialized.")
	services_initialized.emit()

func _on_auth_success(player: PlayGamesPlayer) -> void:
	player_signed_in.emit(player)
	# Flush offline queues now that connection is established
	if achievements and achievements.has_method("flush_offline_queue"):
		achievements.flush_offline_queue()
	if leaderboards and leaderboards.has_method("flush_offline_scores"):
		leaderboards.flush_offline_scores()

func _on_auth_signed_out() -> void:
	player_signed_out.emit()

# --- Convenience Facade Methods ---

# Authentication
func sign_in() -> void:
	if auth: auth.sign_in()

func sign_out() -> void:
	if auth: auth.sign_out()

func is_authenticated() -> bool:
	return auth.is_authenticated if auth else false

func get_current_player() -> PlayGamesPlayer:
	return auth.current_player if auth else null

# Cloud Saves
func sync_save_to_cloud(slot: Variant = null, description: String = "") -> void:
	if cloud_saves: cloud_saves.sync_slot_to_cloud(slot, description)

func load_save_from_cloud(slot: Variant = null) -> void:
	if cloud_saves: cloud_saves.load_slot_from_cloud(slot)

func show_saved_games() -> void:
	if cloud_saves: cloud_saves.show_saved_games_ui()

# Achievements
func unlock_achievement(gpgs_id: String) -> void:
	if achievements: achievements.unlock(gpgs_id)

func increment_achievement(gpgs_id: String, amount: int = 1) -> void:
	if achievements: achievements.increment(gpgs_id, amount)

func show_achievements() -> void:
	if achievements: achievements.show_achievements_ui()

# Leaderboards
func submit_score(leaderboard_id: String, score: int) -> void:
	if leaderboards: leaderboards.submit_score(leaderboard_id, score)

func show_leaderboard(leaderboard_id: String) -> void:
	if leaderboards: leaderboards.show_leaderboard_ui(leaderboard_id)

func show_all_leaderboards() -> void:
	if leaderboards: leaderboards.show_all_leaderboards_ui()

# In-App Reviews
func request_review(force: bool = false) -> void:
	if reviews: reviews.request_review(force)

func record_milestone() -> void:
	if reviews: reviews.record_milestone()

# In-App Updates
func check_for_updates() -> void:
	if updates: updates.check_for_update()

func start_flexible_update() -> void:
	if updates: updates.start_flexible_update()

func start_immediate_update() -> void:
	if updates: updates.start_immediate_update()

func complete_update() -> void:
	if updates: updates.complete_flexible_update()

# Google Play Billing (IAP)
func purchase_product(product_id: String) -> void:
	if billing: billing.purchase(product_id)

func is_product_owned(product_id: String) -> bool:
	return billing.is_product_owned(product_id) if billing else false

func restore_purchases() -> void:
	if billing: billing.restore_purchases()
