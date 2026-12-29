extends CharacterBody2D

enum AttackState { NONE, WINDUP, ACTIVE, COOLDOWN }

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
@export var has_double_jump := false
@export var max_air_jumps := 1

@export_group("Combat (3x Scale)")
@export var light_damage := 1
@export var light_knockback := 450.0
@export var light_windup := 0.0
@export var light_active := 0.10
@export var light_cooldown := 0.15

@export var heavy_damage := 3
@export var heavy_knockback := 900.0
@export var heavy_windup := 0.15
@export var heavy_active := 0.15
@export var heavy_cooldown := 0.30

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var visual: ColorRect = $ColorRect
@onready var attack_pivot: Node2D = $AttackPivot
@onready var attack_hitbox: Area2D = $AttackPivot/Hitbox
@onready var attack_shape: CollisionShape2D = $AttackPivot/Hitbox/CollisionShape2D
@onready var attack_visual: ColorRect = $AttackPivot/Hitbox/ColorRect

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

var _attack_state := AttackState.NONE
var _attack_timer := 0.0
var _attack_damage := 0
var _attack_knockback := 0.0
var _attack_active_time := 0.0
var _attack_cooldown_time := 0.0
var _attack_facing := 1.0
var _hit_bodies: Array[Node2D] = []

func _ready() -> void:
	add_to_group("player")
	attack_shape.disabled = true
	attack_visual.visible = false
	attack_hitbox.body_entered.connect(_on_attack_hitbox_body_entered)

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
	if _attack_state == AttackState.NONE:
		attack_pivot.scale.x = _facing

	# Active Dash (horizontal burst, pauses gravity briefly)
	if _dash_timer > 0.0:
		_dash_timer = maxf(_dash_timer - delta, 0.0)
		velocity = Vector2(_dash_direction * dash_speed, 0.0)
		if _dash_timer == 0.0:
			velocity.x = _dash_direction * speed * 0.5
			visual.modulate.a = 1.0
		move_and_slide()
		return

	# Trigger Dash (ground or 1 mid-air dash; cancels Roll & Attack cleanly)
	if has_dash and _dash_cooldown_timer == 0.0 and Input.is_action_just_pressed("dash"):
		if is_on_floor() or _can_air_dash:
			if not is_on_floor():
				_can_air_dash = false
			_cancel_roll_if_active()
			_cancel_attack()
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

	# Trigger Roll (grounded only, brief i-frames + low hitbox; cancels Attack cleanly)
	if has_roll and is_on_floor() and _roll_timer == 0.0 and _roll_cooldown_timer == 0.0 and Input.is_action_just_pressed("roll"):
		_cancel_attack()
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

	_update_attack(delta)
	move_and_slide()

func _update_attack(delta: float) -> void:
	if _attack_state == AttackState.NONE:
		if _roll_timer > 0.0:
			return
		if Input.is_action_just_pressed("light_attack"):
			_start_attack(light_damage, light_knockback, light_windup, light_active, light_cooldown, Color(1.0, 0.9, 0.25))
		elif Input.is_action_just_pressed("heavy_attack"):
			_start_attack(heavy_damage, heavy_knockback, heavy_windup, heavy_active, heavy_cooldown, Color(1.0, 0.4, 0.2))
		return

	_attack_timer = maxf(_attack_timer - delta, 0.0)
	if _attack_timer > 0.0:
		return

	match _attack_state:
		AttackState.WINDUP:
			_attack_state = AttackState.ACTIVE
			_attack_timer = _attack_active_time
			attack_shape.set_deferred("disabled", false)
			attack_visual.visible = true
		AttackState.ACTIVE:
			_attack_state = AttackState.COOLDOWN
			_attack_timer = _attack_cooldown_time
			attack_shape.set_deferred("disabled", true)
			attack_visual.visible = false
		AttackState.COOLDOWN:
			_attack_state = AttackState.NONE

func _start_attack(dmg: int, knockback: float, windup: float, active: float, cooldown: float, swing_color: Color) -> void:
	_attack_damage = dmg
	_attack_knockback = knockback
	_attack_active_time = active
	_attack_cooldown_time = cooldown
	_attack_facing = _facing
	_hit_bodies.clear()
	attack_pivot.scale.x = _attack_facing
	attack_visual.color = swing_color

	if windup > 0.0:
		_attack_state = AttackState.WINDUP
		_attack_timer = windup
		attack_shape.set_deferred("disabled", true)
		attack_visual.visible = false
	else:
		_attack_state = AttackState.ACTIVE
		_attack_timer = active
		attack_shape.set_deferred("disabled", false)
		attack_visual.visible = true

func _cancel_attack() -> void:
	if _attack_state == AttackState.NONE:
		return
	_attack_state = AttackState.NONE
	_attack_timer = 0.0
	_hit_bodies.clear()
	attack_shape.set_deferred("disabled", true)
	attack_visual.visible = false

func _on_attack_hitbox_body_entered(body: Node2D) -> void:
	if _attack_state != AttackState.ACTIVE or body in _hit_bodies:
		return
	if body.has_method("take_damage"):
		_hit_bodies.append(body)
		body.take_damage(_attack_damage, _attack_facing * _attack_knockback)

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
