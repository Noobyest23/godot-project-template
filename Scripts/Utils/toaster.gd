@icon("res://addons/at-icons/control/bell.svg")
class_name Toaster
extends Control

@onready var texture_rect: TextureRect = $CenterContainer/PanelContainer/HBoxContainer/TextureRect
@onready var label: Label = $CenterContainer/PanelContainer/HBoxContainer/Label
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var gpu_particles_2d: GPUParticles2D = $CenterAnchor/GPUParticles2D

@export var toast_rare_test = false:
	set(_a):
		toast_rare(load("res://Sprites/kenney_game-icons/PNG/White/2x/medal2.png"), "Test!")

func _ready() -> void:
	TreeRefs.toaster = self

func toast(icon: Texture, text: String) -> void:
	_show_toast(icon, text, "flair")

func toast_rare(icon: Texture, text: String) -> void:
	_show_toast(icon, text, "flair_rare")

func _show_toast(icon: Texture, text: String, anim_name: String) -> void:
	texture_rect.texture = icon
	texture_rect.visible = icon != null
	label.text = text
	animation_player.stop()
	animation_player.play(anim_name)
