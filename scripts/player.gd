extends CharacterBody2D

@export var speed := 180.0
@export var acceleration := 1400.0
@export var deceleration := 1800.0
@export var jump_velocity := -340.0
@export var gravity := 980.0
@export var coyote_time := 0.15
@export var jump_buffer_time := 0.1
@export var jump_cut := 0.5

var _coyote_timer := 0.0
var _jump_buffer_timer := 0.0

func _physics_process(delta: float) -> void:
	if is_on_floor():
		_coyote_timer = coyote_time
	else:
		_coyote_timer = maxf(_coyote_timer - delta, 0.0)
		velocity.y += gravity * delta

	if Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = jump_buffer_time
	else:
		_jump_buffer_timer = maxf(_jump_buffer_timer - delta, 0.0)

	var direction := Input.get_axis("move_left", "move_right")
	var rate := acceleration if direction != 0.0 else deceleration
	velocity.x = move_toward(velocity.x, direction * speed, rate * delta)

	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		velocity.y = jump_velocity
		_coyote_timer = 0.0
		_jump_buffer_timer = 0.0

	if Input.is_action_just_released("jump") and velocity.y < 0.0:
		velocity.y *= jump_cut

	move_and_slide()
