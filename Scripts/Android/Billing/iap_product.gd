@icon("res://addons/at-icons/node/star.svg")
class_name IAPProduct
extends Resource

enum ProductType {
	CONSUMABLE = 0,
	NON_CONSUMABLE = 1,
	SUBSCRIPTION = 2
}

## Unique Google Play product ID (e.g. "coins_100", "remove_ads", "season_pass")
@export var id: String = ""

## Type of product
@export var product_type: ProductType = ProductType.CONSUMABLE

## Display title of the product
@export var title: String = ""

## Description of the product
@export_multiline var description: String = ""

## Fallback display price if store query is unavailable (e.g. "$0.99")
@export var default_price: String = "$0.99"

## Optional product icon
@export var icon: Texture2D

## Amount of currency/items to grant if consumable (0 if not applicable)
@export var consumable_amount: int = 1

# Runtime properties queried from Google Play Store:
var formatted_price: String = ""
var price_currency_code: String = "USD"
var price_amount_micros: int = 0
var is_available_in_store: bool = false
var original_json: String = ""

func get_display_price() -> String:
	if formatted_price != "":
		return formatted_price
	return default_price

func is_consumable() -> bool:
	return product_type == ProductType.CONSUMABLE

func is_non_consumable() -> bool:
	return product_type == ProductType.NON_CONSUMABLE

func is_subscription() -> bool:
	return product_type == ProductType.SUBSCRIPTION
