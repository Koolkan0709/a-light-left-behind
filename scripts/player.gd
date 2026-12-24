extends CharacterBody2D

@export_group("Movement (1920x1080 / 3x Scale)")
@export var speed := 540.0
@export var crouch_speed_multiplier := 0.5
@export var acceleration := 4200.0
@export var deceleration := 5400.0
@export var jump_velocity := -1020.0
@export var double_jump_velocity := -960.0
@export var gravity := 2940.0
@export var coyote_time := 0.15
@export var jump_buffer_time := 0.1
@export var jump_cut := 0.5

@export_group("Movement Techs & Unlockables")
@export var has_dash := true
@export var dash_speed := 1350.0
@export var dash_duration := 0.18
@export var dash_cooldown := 0.45
@export var has_roll := true
@export var roll_speed := 720.0
@export var roll_duration := 0.26
@export var roll_cooldown := 0.35
@export var has_double_jump := true
@export var max_air_jumps := 1

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var visual: ColorRect = $ColorRect

var is_invulnerable := false

var _facing := 1.0
var _dash_direction := 1.0
var _roll_direction := 1.0
var _coyote_timer := 0.0
var _jump_buffer_timer := 0.0
var _air_jumps_left := 0
var _can_air_dash := true

var _dash_timer := 0.0
var _dash_cooldown_timer := 0.0
var _roll_timer := 0.0
var _roll_cooldown_timer := 0.0
var _is_low_hitbox := false

func _ready() -> void:
	add_to_group("player")

func _physics_process(delta: float) -> void:
	_dash_cooldown_timer = maxf(_dash_cooldown_timer - delta, 0.0)
	_roll_cooldown_timer = maxf(_roll_cooldown_timer - delta, 0.0)

	if is_on_floor():
		_coyote_timer = coyote_time
		_air_jumps_left = max_air_jumps
		_can_air_dash = true
	else:
		_coyote_timer = maxf(_coyote_timer - delta, 0.0)

	if Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = jump_buffer_time
	else:
		_jump_buffer_timer = maxf(_jump_buffer_timer - delta, 0.0)

	var direction := Input.get_axis("move_left", "move_right")
	if direction != 0.0:
		_facing = signf(direction)

	# Active Dash (horizontal burst, pauses gravity briefly)
	if _dash_timer > 0.0:
		_dash_timer = maxf(_dash_timer - delta, 0.0)
		velocity = Vector2(_dash_direction * dash_speed, 0.0)
		if _dash_timer == 0.0:
			velocity.x = _dash_direction * speed * 0.5
			visual.modulate.a = 1.0
		move_and_slide()
		return

	# Trigger Dash (Shift / L — ground or 1 mid-air dash)
	if has_dash and _dash_cooldown_timer == 0.0 and Input.is_action_just_pressed("dash"):
		if is_on_floor() or _can_air_dash:
			if not is_on_floor():
				_can_air_dash = false
			_cancel_roll_if_active()
			_set_low_hitbox(false)
			_dash_direction = _facing
			_dash_timer = dash_duration
			_dash_cooldown_timer = dash_cooldown
			visual.modulate.a = 0.7
			velocity = Vector2(_dash_direction * dash_speed, 0.0)
			move_and_slide()
			return

	if not is_on_floor():
		velocity.y += gravity * delta

	# Trigger Roll (C / Q — grounded only, brief i-frames + low hitbox)
	if has_roll and is_on_floor() and _roll_timer == 0.0 and _roll_cooldown_timer == 0.0 and Input.is_action_just_pressed("roll"):
		_roll_direction = _facing
		_roll_timer = roll_duration
		_roll_cooldown_timer = roll_cooldown
		is_invulnerable = true
		_set_low_hitbox(true)
		visual.modulate.a = 0.45

	var is_crouching := false
	if _roll_timer > 0.0:
		_roll_timer = maxf(_roll_timer - delta, 0.0)
		velocity.x = _roll_direction * roll_speed
		if _roll_timer == 0.0:
			is_invulnerable = false
			visual.modulate.a = 1.0
			is_crouching = is_on_floor() and Input.is_action_pressed("crouch")
			_set_low_hitbox(is_crouching)
	else:
		is_crouching = is_on_floor() and Input.is_action_pressed("crouch")
		_set_low_hitbox(is_crouching)
		var target_speed := speed * crouch_speed_multiplier if is_crouching else speed
		var rate := acceleration if direction != 0.0 else deceleration
		velocity.x = move_toward(velocity.x, direction * target_speed, rate * delta)

	# Jump & Double Jump (reuses "jump"; cancels Roll cleanly)
	if _jump_buffer_timer > 0.0:
		if _coyote_timer > 0.0:
			_cancel_roll_if_active()
			velocity.y = jump_velocity
			_coyote_timer = 0.0
			_jump_buffer_timer = 0.0
			_set_low_hitbox(false)
		elif has_double_jump and _air_jumps_left > 0:
			_cancel_roll_if_active()
			velocity.y = double_jump_velocity
			_air_jumps_left -= 1
			_jump_buffer_timer = 0.0
			_set_low_hitbox(false)

	if Input.is_action_just_released("jump") and velocity.y < 0.0:
		velocity.y *= jump_cut

	move_and_slide()

func _cancel_roll_if_active() -> void:
	if _roll_timer > 0.0:
		_roll_timer = 0.0
		is_invulnerable = false
		visual.modulate.a = 1.0

func _set_low_hitbox(active: bool) -> void:
	if active == _is_low_hitbox:
		return
	_is_low_hitbox = active
	var rect := collision_shape.shape as RectangleShape2D
	if _is_low_hitbox:
		rect.size = Vector2(48, 42)
		collision_shape.position = Vector2(0, 21)
		visual.size = Vector2(48, 42)
		visual.position = Vector2(-24, 0)
	else:
		rect.size = Vector2(48, 84)
		collision_shape.position = Vector2(0, 0)
		visual.size = Vector2(48, 84)
		visual.position = Vector2(-24, -42)
