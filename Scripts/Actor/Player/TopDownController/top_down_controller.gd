extends Actor2D

enum Direction8 {
	DOWN,
	DOWN_RIGHT,
	RIGHT,
	UP_RIGHT,
	UP,
	UP_LEFT,
	LEFT,
	DOWN_LEFT
}

const DIRECTION_NAMES: Array[String] = [
	"down",
	"down_right",
	"right",
	"up_right",
	"up",
	"up_left",
	"left",
	"down_left"
]

@export var speed: float = 300.0
@export var friction: float = 1.0

@export_category("Dash / Dodge Roll")
@export var dash_speed: float = 750.0
@export var dash_duration: float = 0.2
@export var dash_cooldown: float = 0.6

var is_dashing: bool = false
var facing_direction: Direction8 = Direction8.DOWN
var facing_direction_name: String = "down"

var _dash_timer: float = 0.0
var _dash_cooldown_timer: float = 0.0
var _dash_direction: Vector2 = Vector2.DOWN

signal facing_direction_changed(dir_name: String)
signal dashed()

func _ready() -> void:
	TreeRefs.player = self

func _physics_process(delta: float) -> void:
	# Update timers
	if _dash_cooldown_timer > 0.0:
		_dash_cooldown_timer = max(_dash_cooldown_timer - delta, 0.0)
		
	if is_dashing:
		_dash_timer -= delta
		velocity = _dash_direction * dash_speed
		move_and_slide()
		if _dash_timer <= 0.0:
			is_dashing = false
		return

	# Normal movement
	var raw_dir = Vector2(Input.get_axis("Move Left", "Move Right"), Input.get_axis("Move Forward", "Move Backward"))
	if raw_dir.length_squared() > 0.01:
		direction = raw_dir.normalized()
		_update_facing_direction(direction)
		velocity = direction * speed
	else:
		direction = Vector2.ZERO
		velocity = lerp(velocity, Vector2.ZERO, friction * delta)

	# Trigger dash / dodge-roll
	if Input.is_action_just_pressed("Dash") and _dash_cooldown_timer <= 0.0:
		_perform_dash()

	move_and_slide()

func _perform_dash() -> void:
	is_dashing = true
	_dash_timer = dash_duration
	_dash_cooldown_timer = dash_cooldown
	_dash_direction = direction if direction != Vector2.ZERO else _get_facing_vector()
	
	if GameplaySettings:
		GameplaySettings.soft_feedback(0.6, 0.1)
		
	dashed.emit()

func _update_facing_direction(dir: Vector2) -> void:
	var angle = dir.angle() # [-PI, PI]
	var octant = roundi(8.0 * angle / (2.0 * PI))
	if octant < 0:
		octant += 8
	octant = octant % 8
	
	var new_dir: Direction8
	match octant:
		0: new_dir = Direction8.RIGHT
		1: new_dir = Direction8.DOWN_RIGHT
		2: new_dir = Direction8.DOWN
		3: new_dir = Direction8.DOWN_LEFT
		4: new_dir = Direction8.LEFT
		5: new_dir = Direction8.UP_LEFT
		6: new_dir = Direction8.UP
		7: new_dir = Direction8.UP_RIGHT
		_: new_dir = Direction8.DOWN
		
	if new_dir != facing_direction:
		facing_direction = new_dir
		facing_direction_name = DIRECTION_NAMES[int(facing_direction)]
		facing_direction_changed.emit(facing_direction_name)

func _get_facing_vector() -> Vector2:
	match facing_direction:
		Direction8.RIGHT: return Vector2.RIGHT
		Direction8.DOWN_RIGHT: return Vector2(1, 1).normalized()
		Direction8.DOWN: return Vector2.DOWN
		Direction8.DOWN_LEFT: return Vector2(-1, 1).normalized()
		Direction8.LEFT: return Vector2.LEFT
		Direction8.UP_LEFT: return Vector2(-1, -1).normalized()
		Direction8.UP: return Vector2.UP
		Direction8.UP_RIGHT: return Vector2(1, -1).normalized()
	return Vector2.DOWN
