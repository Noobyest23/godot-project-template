@icon("res://addons/at-icons/control/reticle.svg")
class_name HUD
extends Control

@export_category("Health & Stamina")
@export var damageable_node: Damageable
@export var health_bar: ProgressBar
@export var health_label: Label
@export var stamina_bar: ProgressBar
@export var stamina_label: Label

@export_category("Crosshair")
@export var show_crosshair: bool = true
@export var crosshair_texture: Texture2D = preload("res://addons/at-icons/node/reticle.svg")
@export var crosshair_color: Color = Color(1, 1, 1, 0.75)
@export var crosshair_size: Vector2 = Vector2(16, 16)

@export_category("Objective Tracker")
@export var objective_container: Control
@export var objective_title_label: Label
@export var objective_desc_label: Label
@export var objective_progress_bar: ProgressBar

@export_category("Inventory")
@export var inventory_ui: InventoryUI

var _crosshair_rect: TextureRect

func _ready() -> void:
	_setup_crosshair()
	_setup_damageable_binding()
	if not inventory_ui and has_node("InventoryUI"):
		inventory_ui = $InventoryUI as InventoryUI

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory"):
		if inventory_ui:
			inventory_ui.toggle()
			get_viewport().set_input_as_handled()

func _setup_crosshair() -> void:
	if not show_crosshair:
		return
		
	_crosshair_rect = TextureRect.new()
	_crosshair_rect.name = "Crosshair"
	_crosshair_rect.texture = crosshair_texture
	_crosshair_rect.modulate = crosshair_color
	_crosshair_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_crosshair_rect.custom_minimum_size = crosshair_size
	_crosshair_rect.size = crosshair_size
	_crosshair_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair_rect.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_crosshair_rect.position -= crosshair_size / 2.0
	add_child(_crosshair_rect)

func _setup_damageable_binding() -> void:
	if not damageable_node:
		# Auto-detect from parent or TreeRefs.player
		if get_parent() and get_parent().has_node("Damageable"):
			damageable_node = get_parent().get_node("Damageable") as Damageable
		else:
			var tr = get_node_or_null("/root/TreeRefs")
			if tr and tr.player and tr.player.get_parent():
				var p = tr.player.get_parent()
				if p.has_node("Damageable"):
					damageable_node = p.get_node("Damageable") as Damageable
				
	if damageable_node:
		bind_damageable(damageable_node)

func bind_damageable(dmg: Damageable) -> void:
	damageable_node = dmg
	dmg.health_ratio_changed.connect(_on_health_ratio_changed)
	dmg.damaged.connect(_on_damaged)
	dmg.healed.connect(_on_healed)
	_on_health_ratio_changed(dmg._health / dmg.max_health if dmg.max_health > 0 else 1.0)

func _on_health_ratio_changed(ratio: float) -> void:
	if health_bar:
		var tween = create_tween()
		tween.tween_property(health_bar, "value", ratio * 100.0, 0.2)
	if health_label and damageable_node:
		health_label.text = "%d / %d" % [roundi(damageable_node._health), roundi(damageable_node.max_health)]

func _on_damaged(amount: float) -> void:
	if health_bar:
		var flash = create_tween()
		flash.tween_property(health_bar, "modulate", Color.RED, 0.08)
		flash.tween_property(health_bar, "modulate", Color.WHITE, 0.15)

func _on_healed(amount: float) -> void:
	if health_bar:
		var flash = create_tween()
		flash.tween_property(health_bar, "modulate", Color.GREEN, 0.08)
		flash.tween_property(health_bar, "modulate", Color.WHITE, 0.15)

func set_stamina(current: float, maximum: float) -> void:
	if stamina_bar:
		stamina_bar.max_value = maximum
		stamina_bar.value = current
	if stamina_label:
		stamina_label.text = "%d / %d" % [roundi(current), roundi(maximum)]

func update_objective(title: String, desc: String, progress: float = -1.0) -> void:
	if objective_container:
		objective_container.visible = true
	if objective_title_label:
		objective_title_label.text = title
	if objective_desc_label:
		objective_desc_label.text = desc
	if objective_progress_bar:
		if progress >= 0.0:
			objective_progress_bar.visible = true
			objective_progress_bar.value = progress
		else:
			objective_progress_bar.visible = false
