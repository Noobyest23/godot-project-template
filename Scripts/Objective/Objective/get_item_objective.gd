@icon("res://addons/at-icons/node/chest.svg")
class_name GetItemObjective
extends Objective

@export var item: InvItem
@export var amount: int = 1

var inv: Inv

func _ready() -> void:
	super._ready()
	
	var loaded_inv = load("res://player_inv.tres")
	if loaded_inv is Inv:
		inv = loaded_inv.duplicate()
		inv.changed.connect(_inv_updated)

func _inv_updated() -> void:
	if inv.has_amount(item, amount):
		send_reward()

func _get_objective_json() -> String:
	var flavor = "Find " + str(amount) + " " + item.name + "s."
	var current_count := inv.search(item).amount
	var data := {
		"title": title,
		"description": desc,
		"flavor": flavor,
		"progress": {
			"min": 0,
			"max": amount,
			"current": mini(current_count, amount)
		}
	}
	return JSON.stringify(data)
