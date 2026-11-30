@icon("res://addons/at-icons/node/bullseye.svg")
extends Node
class_name Damageable

@export_category("Stats")
@export var max_health: float = 100.0
@export var defense: float = 0.0
@export var god_mode: bool = false

var _health : float:
	set(h):
		_health = h
		health_ratio_changed.emit(_health / max_health)

signal died()
signal damaged(amount : float)
signal healed(amount : float)
signal health_ratio_changed(ratio : float)

func _ready() -> void:
	_health = max_health

func damage(damage_value : float) -> void:
	if god_mode:
		return
	var mitigated_damage = max(damage_value - defense, 1.0)
	_health -= mitigated_damage
	damaged.emit(mitigated_damage)
	if GameplaySettings and is_multiplayer_authority():
		GameplaySettings.trigger_damage_feedback(mitigated_damage / 30.0)
	if (_health <= 0):
		died.emit()

func heal(amount : float) -> void:
	_health += amount
	if (_health > max_health):
		_health = max_health
	
	healed.emit(amount)
