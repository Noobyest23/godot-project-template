@icon("res://addons/at-icons/control/bell.svg")
class_name Toaster
extends Control

@onready var texture_rect: TextureRect = $PanelContainer/HBoxContainer/TextureRect
@onready var label: Label = $PanelContainer/HBoxContainer/Label
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var gpu_particles_2d: GPUParticles2D = $GPUParticles2D

@export var toast_rare_test = false:
	set(_a):
		toast_rare(load("res://Sprites/kenney_game-icons/PNG/White/2x/medal2.png"), "Test!")

func _ready() -> void:
	TreeRefs.toaster = self

func toast(icon: Texture, text: String) -> void:
	texture_rect.texture = icon
	label.text = text
	animation_player.stop()
	animation_player.play("flair")

func toast_rare(icon: Texture, text: String) -> void:
	texture_rect.texture = icon
	label.text = text
	animation_player.stop()
	animation_player.play("flair_rare")
