@icon("res://addons/at-icons/node/trophy.svg")
class_name Achievement
extends Resource

@export var icon: Texture
@export var title: String
@export_multiline() var description: String
@export var rare: bool
@export var unlocked: bool

## Google Play Games Services achievement ID (from Play Console)
@export var gpgs_id: String = ""

## True if this is an incremental achievement (e.g., collect 100 coins)
@export var incremental: bool = false

## Total steps required to unlock an incremental achievement
@export var steps_required: int = 1

## Current completed steps for this player
@export var current_steps: int = 0
