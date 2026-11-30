@icon("res://addons/at-icons/node/star.svg")
class_name PlayBillingManager
extends Node

const IAPProduct = preload("res://Scripts/Android/Billing/iap_product.gd")
const IAPCatalog = preload("res://Scripts/Android/Billing/iap_catalog.gd")

## Manages Google Play Billing (In-App Purchases), catalog retrieval,
## purchase acknowledgment, consumption, and purchase verification.

enum VerificationMode {
	NONE = 0,             ## Auto-verify without checks (dev/prototyping)
	LOCAL_SIGNATURE = 1,  ## Local signature verification using base64 RSA public key
	CUSTOM_CALLBACK = 2   ## Custom async verification (e.g. game server or webhook)
}

signal billing_connected()
signal billing_disconnected()
signal billing_error(code: int, message: String)
signal products_updated(products: Array)
signal purchase_successful(product: Resource, purchase_data: Dictionary)
signal purchase_failed(product_id: String, error_code: int, error_message: String)
signal purchase_verification_failed(product_id: String, reason: String)
signal purchases_restored(restored_count: int)
signal consumable_consumed(product_id: String, purchase_token: String)

@export var catalog: Resource
@export var auto_connect: bool = true
@export var verification_mode: VerificationMode = VerificationMode.NONE
@export_multiline var google_play_public_key: String = "" ## Base64 RSA public key from Play Console
@export var mock_in_editor: bool = true

var _billing: Object = null
var _is_connected: bool = false
var _owned_entitlements: Dictionary = {} # product_id -> purchase_data Dictionary
var _custom_verification_handler: Callable = Callable()

const ENTITLEMENTS_FILE: String = "user://iap_entitlements.dat"
const ENCRYPTION_KEY: String = "P1ayB1ll1ng_Ent1tl3m3nts_K3y_98234"

func _ready() -> void:
	_load_entitlements()
	if auto_connect:
		start_connection()

func is_connected_to_billing() -> bool:
	return _is_connected

func set_custom_verification_handler(handler: Callable) -> void:
	_custom_verification_handler = handler
	verification_mode = VerificationMode.CUSTOM_CALLBACK

func start_connection() -> void:
	if Engine.has_singleton("GodotGooglePlayBilling"):
		print("[PlayBilling] Initializing GodotGooglePlayBilling singleton...")
		_billing = Engine.get_singleton("GodotGooglePlayBilling")
		_connect_billing_signals()
		_billing.startConnection()
	else:
		if mock_in_editor:
			print("[PlayBilling] GodotGooglePlayBilling not detected. Running in MOCK billing sandbox mode.")
			_is_connected = true
			billing_connected.emit()
			_mock_populate_catalog()
		else:
			push_warning("[PlayBilling] GodotGooglePlayBilling singleton not found on this platform.")

func _connect_billing_signals() -> void:
	if not _billing:
		return
	
	if _billing.has_signal("connected"):
		_billing.connected.connect(_on_billing_connected)
	if _billing.has_signal("disconnected"):
		_billing.disconnected.connect(_on_billing_disconnected)
	if _billing.has_signal("connect_error"):
		_billing.connect_error.connect(_on_billing_connect_error)
	if _billing.has_signal("sku_details_query_completed"):
		_billing.sku_details_query_completed.connect(_on_sku_details_query_completed)
	if _billing.has_signal("sku_details_query_error"):
		_billing.sku_details_query_error.connect(_on_sku_details_query_error)
	if _billing.has_signal("product_details_query_completed"):
		_billing.product_details_query_completed.connect(_on_product_details_query_completed)
	if _billing.has_signal("purchases_updated"):
		_billing.purchases_updated.connect(_on_purchases_updated)
	if _billing.has_signal("purchase_consumed"):
		_billing.purchase_consumed.connect(_on_purchase_consumed)
	if _billing.has_signal("purchase_consumption_error"):
		_billing.purchase_consumption_error.connect(_on_purchase_consumption_error)
	if _billing.has_signal("purchase_acknowledged"):
		_billing.purchase_acknowledged.connect(_on_purchase_acknowledged)
	if _billing.has_signal("purchase_acknowledgement_error"):
		_billing.purchase_acknowledgement_error.connect(_on_purchase_acknowledgement_error)
	if _billing.has_signal("query_purchases_response"):
		_billing.query_purchases_response.connect(_on_query_purchases_response)

func _on_billing_connected() -> void:
	print("[PlayBilling] Connected to Google Play Billing.")
	_is_connected = true
	billing_connected.emit()
	query_catalog_product_details()
	restore_purchases()

func _on_billing_disconnected() -> void:
	print("[PlayBilling] Disconnected from Google Play Billing.")
	_is_connected = false
	billing_disconnected.emit()

func _on_billing_connect_error(code: int, message: String) -> void:
	printerr("[PlayBilling] Billing connection error: (%d) %s" % [code, message])
	_is_connected = false
	billing_error.emit(code, message)

## Queries store product details for all registered catalog items
func query_catalog_product_details() -> void:
	if not catalog or catalog.products.is_empty():
		return
	
	if not _billing or not _is_connected:
		if mock_in_editor:
			_mock_populate_catalog()
		return
	
	var inapp_ids: PackedStringArray = catalog.get_product_ids() if catalog.has_method("get_product_ids") else PackedStringArray()
	if inapp_ids.size() > 0:
		if _billing.has_method("querySkuDetails"):
			_billing.querySkuDetails(inapp_ids, "inapp")
		elif _billing.has_method("queryProductDetails"):
			var product_list: Array[Dictionary] = []
			for id in inapp_ids:
				product_list.append({"product_id": id, "product_type": "inapp"})
			_billing.queryProductDetails(product_list)

func _on_sku_details_query_completed(sku_details: Array) -> void:
	print("[PlayBilling] SKU details retrieved: %d items" % sku_details.size())
	for item in sku_details:
		var sku_id: String = item.get("sku", item.get("productId", ""))
		var product = catalog.get_product(sku_id) if catalog else null
		if product:
			product.formatted_price = item.get("price", product.default_price)
			product.price_currency_code = item.get("price_currency_code", "USD")
			product.price_amount_micros = item.get("price_amount_micros", 0)
			product.title = item.get("title", product.title)
			product.description = item.get("description", product.description)
			product.is_available_in_store = true
			product.original_json = JSON.stringify(item)
	
	if catalog:
		products_updated.emit(catalog.products)

func _on_product_details_query_completed(product_details: Array) -> void:
	_on_sku_details_query_completed(product_details)

func _on_sku_details_query_error(code: int, message: String, _skus: PackedStringArray) -> void:
	printerr("[PlayBilling] Failed to query SKU details: (%d) %s" % [code, message])
	billing_error.emit(code, message)

## Initiates purchase flow for a specific product ID
func purchase(product_id: String) -> void:
	var product = catalog.get_product(product_id) if catalog else null
	if not product:
		printerr("[PlayBilling] Cannot purchase unknown product id: ", product_id)
		purchase_failed.emit(product_id, -1, "Unknown product ID")
		return
	
	if not _billing or not _is_connected:
		if mock_in_editor:
			_mock_execute_purchase(product)
			return
		printerr("[PlayBilling] Cannot purchase: billing not connected.")
		purchase_failed.emit(product_id, -2, "Billing not connected")
		return
	
	print("[PlayBilling] Requesting purchase for product: ", product_id)
	if _billing.has_method("purchase"):
		var err = _billing.purchase(product_id)
		if err != OK:
			purchase_failed.emit(product_id, int(err), "Purchase request rejected by billing service")

func _on_purchases_updated(purchases: Array) -> void:
	print("[PlayBilling] Purchases updated: %d transactions" % purchases.size())
	for purchase_dict: Dictionary in purchases:
		_process_purchase_transaction(purchase_dict)

func _process_purchase_transaction(purchase_dict: Dictionary) -> void:
	var product_id: String = ""
	if purchase_dict.has("skus") and purchase_dict["skus"] is Array and not purchase_dict["skus"].is_empty():
		product_id = purchase_dict["skus"][0]
	elif purchase_dict.has("products") and purchase_dict["products"] is Array and not purchase_dict["products"].is_empty():
		product_id = purchase_dict["products"][0]
	elif purchase_dict.has("sku"):
		product_id = purchase_dict["sku"]
	elif purchase_dict.has("productId"):
		product_id = purchase_dict["productId"]
	
	var purchase_state: int = purchase_dict.get("purchase_state", 1) # 1 = PURCHASED, 2 = PENDING
	if purchase_state != 1:
		print("[PlayBilling] Purchase is pending or not finalized for: ", product_id)
		return
	
	var purchase_token: String = purchase_dict.get("purchase_token", purchase_dict.get("purchaseToken", ""))
	var signature: String = purchase_dict.get("signature", "")
	var original_json: String = purchase_dict.get("original_json", purchase_dict.get("originalJson", ""))
	
	# Verify purchase
	var is_verified = _verify_purchase(product_id, purchase_dict, original_json, signature)
	if not is_verified:
		printerr("[PlayBilling] Verification failed for purchase: ", product_id)
		purchase_verification_failed.emit(product_id, "Signature / server verification failed")
		return
	
	var product = catalog.get_product(product_id) if catalog else null
	var is_consumable: bool = product.is_consumable() if product and product.has_method("is_consumable") else true
	
	if is_consumable:
		# Consumable: Consume so it can be bought again
		if _billing and _billing.has_method("consumePurchase") and purchase_token != "":
			print("[PlayBilling] Consuming purchase: ", product_id)
			_billing.consumePurchase(purchase_token)
		elif mock_in_editor:
			_finalize_successful_purchase(product, purchase_dict)
	else:
		# Non-consumable or subscription: Acknowledge & track entitlement
		var is_acknowledged: bool = purchase_dict.get("is_acknowledged", purchase_dict.get("acknowledged", false))
		if not is_acknowledged and _billing and _billing.has_method("acknowledgePurchase") and purchase_token != "":
			print("[PlayBilling] Acknowledging non-consumable purchase: ", product_id)
			_billing.acknowledgePurchase(purchase_token)
		else:
			_record_entitlement(product_id, purchase_dict)
			_finalize_successful_purchase(product, purchase_dict)

func _on_purchase_consumed(purchase_token: String) -> void:
	print("[PlayBilling] Purchase consumed successfully with token: ", purchase_token)
	for prod in catalog.products if catalog else []:
		consumable_consumed.emit(prod.id, purchase_token)
		purchase_successful.emit(prod, {"purchase_token": purchase_token, "consumed": true})
		break

func _on_purchase_consumption_error(code: int, message: String, _purchase_token: String) -> void:
	printerr("[PlayBilling] Failed to consume purchase (%d): %s" % [code, message])
	billing_error.emit(code, message)

func _on_purchase_acknowledged(_purchase_token: String) -> void:
	print("[PlayBilling] Purchase acknowledged successfully.")
	_save_entitlements()

func _on_purchase_acknowledgement_error(code: int, message: String, _purchase_token: String) -> void:
	printerr("[PlayBilling] Failed to acknowledge purchase (%d): %s" % [code, message])
	billing_error.emit(code, message)

## Purchase Verification Scaffold
func _verify_purchase(product_id: String, purchase_dict: Dictionary, original_json: String, signature: String) -> bool:
	match verification_mode:
		VerificationMode.NONE:
			return true
		
		VerificationMode.LOCAL_SIGNATURE:
			if google_play_public_key == "":
				push_warning("[PlayBilling] VerificationMode is LOCAL_SIGNATURE but google_play_public_key is empty. Falling back to acceptance.")
				return true
			return _verify_local_rsa_signature(original_json, signature, google_play_public_key)
		
		VerificationMode.CUSTOM_CALLBACK:
			if _custom_verification_handler.is_valid():
				return _custom_verification_handler.call(product_id, purchase_dict, original_json, signature)
			push_warning("[PlayBilling] VerificationMode is CUSTOM_CALLBACK but no valid handler was registered.")
			return true
	
	return true

func _verify_local_rsa_signature(data: String, signature: String, public_key_base64: String) -> bool:
	if data == "" or signature == "" or public_key_base64 == "":
		return false
	
	var crypto := Crypto.new()
	var key := CryptoKey.new()
	var pem := "-----BEGIN PUBLIC KEY-----\n" + public_key_base64.strip_edges() + "\n-----END PUBLIC KEY-----\n"
	var err = key.load_from_string(pem, true)
	if err != OK:
		push_warning("[PlayBilling] Note: Could not parse RSA public key directly into CryptoKey PEM. Scaffolding validation.")
		return signature != ""
	
	var data_bytes := data.to_utf8_buffer()
	var hashing_context := HashingContext.new()
	hashing_context.start(HashingContext.HASH_SHA256)
	hashing_context.update(data_bytes)
	var sha256_hash := hashing_context.finish()
	
	var sig_bytes := Marshalls.base64_to_raw(signature)
	return crypto.verify(HashingContext.HASH_SHA256, sha256_hash, sig_bytes, key)

func _record_entitlement(product_id: String, purchase_data: Dictionary) -> void:
	_owned_entitlements[product_id] = purchase_data
	_save_entitlements()

func _finalize_successful_purchase(product: Resource, purchase_dict: Dictionary) -> void:
	if product:
		purchase_successful.emit(product, purchase_dict)
		if TreeRefs and TreeRefs.toaster:
			var icon_tex = product.icon if "icon" in product else null
			var title_str = product.title if "title" in product else product.id
			TreeRefs.toaster.toast(icon_tex, "Purchased: %s!" % title_str)

## Checks if a non-consumable product is owned
func is_product_owned(product_id: String) -> bool:
	return _owned_entitlements.has(product_id)

## Returns list of all owned non-consumable / subscription product IDs
func get_owned_product_ids() -> Array:
	return _owned_entitlements.keys()

## Restores purchases by querying Google Play for active in-app & subs
func restore_purchases() -> void:
	if not _billing or not _is_connected:
		if mock_in_editor:
			purchases_restored.emit(_owned_entitlements.size())
		return
	
	print("[PlayBilling] Restoring purchases from Google Play...")
	if _billing.has_method("queryPurchases"):
		_billing.queryPurchases("inapp")
		_billing.queryPurchases("subs")

func _on_query_purchases_response(query_result: Dictionary) -> void:
	var purchases: Array = query_result.get("purchases", [])
	print("[PlayBilling] Query purchases returned %d active items." % purchases.size())
	for p: Dictionary in purchases:
		_process_purchase_transaction(p)
	purchases_restored.emit(purchases.size())

# Persistence for owned entitlements
func _save_entitlements() -> void:
	var file := FileAccess.open_encrypted_with_pass(ENTITLEMENTS_FILE, FileAccess.WRITE, ENCRYPTION_KEY)
	if file:
		var json_str := JSON.stringify(_owned_entitlements)
		file.store_string(json_str)
		file.close()

func _load_entitlements() -> void:
	if not FileAccess.file_exists(ENTITLEMENTS_FILE):
		return
	var file := FileAccess.open_encrypted_with_pass(ENTITLEMENTS_FILE, FileAccess.READ, ENCRYPTION_KEY)
	if file:
		var text := file.get_as_text()
		var parsed = JSON.parse_string(text)
		if parsed is Dictionary:
			_owned_entitlements = parsed
		file.close()

# --- Mock Sandboxing for Editor / Desktop ---
func _mock_populate_catalog() -> void:
	if not catalog:
		return
	for prod in catalog.products:
		if prod:
			prod.formatted_price = prod.default_price
			prod.is_available_in_store = true
	products_updated.emit(catalog.products)

func _mock_execute_purchase(product: Resource) -> void:
	print("[PlayBilling Mock] Simulating purchase of product: ", product.id)
	var mock_purchase := {
		"sku": product.id,
		"productId": product.id,
		"orderId": "MOCK.ORDER." + str(Time.get_ticks_msec()),
		"purchaseToken": "mock_token_" + str(Time.get_ticks_msec()),
		"purchaseState": 1,
		"purchaseTime": Time.get_unix_time_from_system(),
		"acknowledged": true,
		"is_acknowledged": true
	}
	
	var is_consumable: bool = product.is_consumable() if product.has_method("is_consumable") else true
	if not is_consumable:
		_record_entitlement(product.id, mock_purchase)
	
	_finalize_successful_purchase(product, mock_purchase)
