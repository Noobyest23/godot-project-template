@icon("res://addons/at-icons/node/archive.svg")
class_name IAPCatalog
extends Resource

const IAPProduct = preload("res://Scripts/Android/Billing/iap_product.gd")

@export var products: Array[Resource] = []

func get_product(product_id: String) -> Resource:
	for prod in products:
		if prod and "id" in prod and prod.id == product_id:
			return prod
	return null

func get_product_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for prod in products:
		if prod and "id" in prod and prod.id != "":
			ids.append(prod.id)
	return ids

func get_consumable_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for prod in products:
		if prod and "is_consumable" in prod and prod.is_consumable() and prod.id != "":
			ids.append(prod.id)
	return ids

func get_non_consumable_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for prod in products:
		if prod and "is_non_consumable" in prod and (prod.is_non_consumable() or prod.is_subscription()) and prod.id != "":
			ids.append(prod.id)
	return ids
