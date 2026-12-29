class_name Player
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

@export_group("Vitals & Stamina")
@export var max_hp := 6
@export var max_stamina := 100.0
@export var light_stamina_cost := 0.0
@export var heavy_stamina_cost := 25.0
@export var dash_stamina_cost := 18.0
@export var roll_stamina_cost := 18.0
@export var stamina_regen_delay := 0.55
@export var stamina_regen_rate := 28.0

@export_group("Damage & Knockback")
@export var hurt_invulnerability := 0.65
@export var hurt_stun_duration := 0.18
@export var hurt_blink_interval := 0.06
@export var knockback_friction := 2600.0
@export var hurt_flash_duration := 0.10
@export var respawn_delay := 0.9

@export_group("Game Feel")
@export var hitstop_light := 0.035
@export var hitstop_heavy := 0.07
@export var hitstop_slow := 0.05
@export var hit_shake_light := 0.10
@export var hit_shake_heavy := 0.24
@export var hurt_shake := 0.35

signal hp_changed(current: int, maximum: int)
signal stamina_changed(current: float, maximum: float)
signal died

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var visual: CharacterVisual = $Visual
@onready var camera: CameraFeedback = $Camera2D
@onready var attack_pivot: Node2D = $AttackPivot
@onready var attack_hitbox: Area2D = $AttackPivot/Hitbox
@onready var attack_shape: CollisionShape2D = $AttackPivot/Hitbox/CollisionShape2D
@onready var attack_visual: Node2D = $AttackPivot/Hitbox/Visual

var hp: int = 0
var stamina: float = 0.0
var is_invulnerable: bool = false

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
var _attack_color := Color.WHITE
var _attack_is_heavy := false
var _hit_bodies: Array[Node2D] = []
var _swing_tween: Tween

var _hurt_invuln_timer := 0.0
var _hurt_stun_timer := 0.0
var _hurt_flash_timer := 0.0
var _stamina_regen_timer := 0.0
var _is_dead := false

func _ready() -> void:
	add_to_group("player")
	attack_shape.disabled = true
	attack_visual.visible = false
	attack_hitbox.body_entered.connect(_on_attack_hitbox_body_entered)

	var saved_hp: int = SceneTransition.get_saved_hp()
	hp = clampi(saved_hp, 1, maxi(max_hp, 1)) if saved_hp > 0 else maxi(max_hp, 1)
	var saved_stamina: float = SceneTransition.get_saved_stamina()
	stamina = clampf(saved_stamina, 0.0, maxf(max_stamina, 0.0)) if saved_stamina >= 0.0 else maxf(max_stamina, 0.0)

	visual.set_placeholder_crouch(false)
	_sync_facing_visuals()
	_update_visual_state()
	hp_changed.emit(hp, max_hp)
	stamina_changed.emit(stamina, max_stamina)
	SceneTransition.store_player_stats(hp, stamina)

func _physics_process(delta: float) -> void:
	_dash_cooldown_timer = maxf(_dash_cooldown_timer - delta, 0.0)
	_roll_cooldown_timer = maxf(_roll_cooldown_timer - delta, 0.0)
	_tick_status_timers(delta)

	if _is_dead:
		_tick_dead(delta)
		return

	if SceneTransition.is_busy():
		_apply_gravity(delta)
		velocity.x = move_toward(velocity.x, 0.0, deceleration * delta)
		move_and_slide()
		_update_visual_state()
		return

	if _hurt_stun_timer > 0.0:
		_hurt_stun_timer = maxf(_hurt_stun_timer - delta, 0.0)
		_apply_gravity(delta)
		velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
		move_and_slide()
		_update_visual_state()
		return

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
	if direction != 0.0 and _attack_state == AttackState.NONE and _roll_timer <= 0.0:
		_facing = signf(direction)
	_sync_facing_visuals()

	# Active Dash (horizontal burst, pauses gravity briefly)
	if _dash_timer > 0.0:
		_dash_timer = maxf(_dash_timer - delta, 0.0)
		velocity = Vector2(_dash_direction * dash_speed, 0.0)
		if _dash_timer == 0.0:
			velocity.x = _dash_direction * speed * 0.5
		move_and_slide()
		_update_visual_state()
		return

	# Trigger Dash (ground or 1 mid-air dash; cancels Roll & Attack cleanly)
	if has_dash and _dash_cooldown_timer == 0.0 and _can_spend(dash_stamina_cost) and Input.is_action_just_pressed("dash"):
		if is_on_floor() or _can_air_dash:
			if not is_on_floor():
				_can_air_dash = false
			_cancel_roll_if_active()
			_cancel_attack()
			_set_low_hitbox(false)
			_spend_stamina(dash_stamina_cost)
			_dash_direction = _facing
			_dash_timer = dash_duration
			_dash_cooldown_timer = dash_cooldown
			velocity = Vector2(_dash_direction * dash_speed, 0.0)
			move_and_slide()
			_update_visual_state()
			return

	if not is_on_floor():
		velocity.y += gravity * delta

	# Trigger Roll (grounded only, brief i-frames + low hitbox; cancels Attack cleanly)
	if has_roll and is_on_floor() and _roll_timer == 0.0 and _roll_cooldown_timer == 0.0 and _can_spend(roll_stamina_cost) and Input.is_action_just_pressed("roll"):
		_cancel_attack()
		_spend_stamina(roll_stamina_cost)
		_roll_direction = _facing
		_roll_timer = roll_duration
		_roll_cooldown_timer = roll_cooldown
		is_invulnerable = true
		_set_low_hitbox(true)

	var is_crouching := false
	if _roll_timer > 0.0:
		_roll_timer = maxf(_roll_timer - delta, 0.0)
		velocity.x = _roll_direction * roll_speed
		if _roll_timer == 0.0:
			is_invulnerable = false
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
	_update_visual_state()

func _update_attack(delta: float) -> void:
	if _attack_state == AttackState.NONE:
		if _roll_timer > 0.0:
			return
		if Input.is_action_just_pressed("light_attack"):
			if _can_spend(light_stamina_cost):
				_spend_stamina(light_stamina_cost)
				_start_attack(light_damage, light_knockback, light_windup, light_active, light_cooldown, Color(1.0, 0.9, 0.25), false)
		elif Input.is_action_just_pressed("heavy_attack"):
			if _can_spend(heavy_stamina_cost):
				_spend_stamina(heavy_stamina_cost)
				_start_attack(heavy_damage, heavy_knockback, heavy_windup, heavy_active, heavy_cooldown, Color(1.0, 0.4, 0.2), true)
		return

	_attack_timer = maxf(_attack_timer - delta, 0.0)
	if _attack_timer <= 0.0:
		match _attack_state:
			AttackState.WINDUP:
				_enter_attack_active()
			AttackState.ACTIVE:
				_enter_attack_cooldown()
			AttackState.COOLDOWN:
				_enter_attack_none()
	if _attack_state == AttackState.ACTIVE:
		for body in attack_hitbox.get_overlapping_bodies():
			_try_hit(body as Node2D)

func _start_attack(dmg: int, knockback: float, windup: float, active: float, cooldown: float, swing_color: Color, is_heavy: bool) -> void:
	_attack_damage = dmg
	_attack_knockback = knockback
	_attack_active_time = active
	_attack_cooldown_time = cooldown
	_attack_color = swing_color
	_attack_is_heavy = is_heavy
	_attack_facing = _facing
	_hit_bodies.clear()
	attack_pivot.scale.x = _attack_facing

	if windup > 0.0:
		_attack_state = AttackState.WINDUP
		_attack_timer = windup
		attack_shape.set_deferred("disabled", true)
		_show_swing_visual(swing_color, true)
	else:
		_enter_attack_active()

func _enter_attack_active() -> void:
	_attack_state = AttackState.ACTIVE
	_attack_timer = _attack_active_time
	attack_shape.set_deferred("disabled", false)
	_show_swing_visual(_attack_color, false)

func _enter_attack_cooldown() -> void:
	_attack_state = AttackState.COOLDOWN
	_attack_timer = _attack_cooldown_time
	attack_shape.set_deferred("disabled", true)
	_hide_swing_visual()

func _enter_attack_none() -> void:
	_attack_state = AttackState.NONE
	_attack_timer = 0.0
	_hit_bodies.clear()
	attack_shape.set_deferred("disabled", true)
	_hide_swing_visual()

func _cancel_attack() -> void:
	if _attack_state == AttackState.NONE:
		return
	_attack_state = AttackState.NONE
	_attack_timer = 0.0
	_hit_bodies.clear()
	attack_shape.set_deferred("disabled", true)
	_hide_swing_visual()

func _show_swing_visual(color: Color, windup: bool) -> void:
	attack_visual.visible = true
	if _swing_tween != null and _swing_tween.is_valid():
		_swing_tween.kill()
	if windup:
		attack_visual.modulate = Color(color.r, color.g, color.b, 0.45)
		attack_visual.scale = Vector2(0.55, 0.8)
	else:
		attack_visual.modulate = color
		attack_visual.scale = Vector2(0.8, 0.9)
		_swing_tween = create_tween()
		_swing_tween.set_ignore_time_scale(true)
		_swing_tween.tween_property(attack_visual, "scale", Vector2(1.12, 1.0), 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _hide_swing_visual() -> void:
	if _swing_tween != null and _swing_tween.is_valid():
		_swing_tween.kill()
	attack_visual.visible = false
	attack_visual.scale = Vector2.ONE
	attack_visual.modulate = Color.WHITE

func _on_attack_hitbox_body_entered(body: Node2D) -> void:
	_try_hit(body)

func _try_hit(body: Node2D) -> void:
	if _attack_state != AttackState.ACTIVE or body == null or not is_instance_valid(body):
		return
	if body in _hit_bodies:
		return
	if not body.has_method("take_damage"):
		return
	_hit_bodies.append(body)
	var result: Variant = body.call("take_damage", _attack_damage, _attack_facing * _attack_knockback)
	if result is bool and result:
		_on_attack_landed()

func _on_attack_landed() -> void:
	var stop_time := hitstop_heavy if _attack_is_heavy else hitstop_light
	if stop_time > 0.0:
		SceneTransition.hit_stop(stop_time, hitstop_slow)
	var shake := hit_shake_heavy if _attack_is_heavy else hit_shake_light
	camera.add_trauma(shake)

func take_damage(amount: int, knockback: Vector2) -> bool:
	if amount <= 0 or _is_dead or SceneTransition.is_busy():
		return false
	if is_invulnerable or _hurt_invuln_timer > 0.0:
		return false
	_cancel_attack()
	_cancel_roll_if_active()
	_cancel_dash_if_active()
	_set_low_hitbox(false)
	_hurt_stun_timer = hurt_stun_duration
	_hurt_invuln_timer = hurt_invulnerability
	if hurt_flash_duration > 0.0:
		_hurt_flash_timer = hurt_flash_duration
		visual.set_flash(true)
	else:
		visual.set_flash(false)
	velocity = knockback
	camera.add_trauma(hurt_shake)
	_set_hp(hp - amount)
	if hp <= 0:
		_die()
	else:
		_update_visual_state()
	return true

func begin_transition() -> void:
	if _is_dead:
		return
	_cancel_attack()
	_cancel_roll_if_active()
	_cancel_dash_if_active()
	_set_low_hitbox(false)
	_jump_buffer_timer = 0.0
	velocity.x = 0.0
	_update_visual_state()

func is_alive() -> bool:
	return not _is_dead and not SceneTransition.is_busy()

func get_facing() -> float:
	return _facing

func _die() -> void:
	if _is_dead:
		return
	_is_dead = true
	_cancel_attack()
	_cancel_roll_if_active()
	_cancel_dash_if_active()
	_set_low_hitbox(false)
	_hurt_stun_timer = 0.0
	visual.set_flash(false)
	visual.set_tint(Color(1.0, 0.55, 0.55))
	_update_visual_state()
	died.emit()
	SceneTransition.request_respawn(respawn_delay)

func _tick_dead(delta: float) -> void:
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	_update_visual_state()

func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravity * delta

func _tick_status_timers(delta: float) -> void:
	if _hurt_invuln_timer > 0.0:
		_hurt_invuln_timer = maxf(_hurt_invuln_timer - delta, 0.0)
	if _hurt_flash_timer > 0.0:
		_hurt_flash_timer = maxf(_hurt_flash_timer - delta, 0.0)
		if _hurt_flash_timer <= 0.0 and not _is_dead:
			visual.set_flash(false)
	if _stamina_regen_timer > 0.0:
		_stamina_regen_timer = maxf(_stamina_regen_timer - delta, 0.0)
	elif not _is_dead and max_stamina > 0.0 and stamina < max_stamina:
		_change_stamina(stamina + stamina_regen_rate * delta)

func _update_visual_state() -> void:
	var alpha := 1.0
	if _is_dead:
		alpha = 0.55
	elif _roll_timer > 0.0:
		alpha = 0.45
	elif _dash_timer > 0.0:
		alpha = 0.7
	elif _hurt_invuln_timer > 0.0:
		var blink := maxf(hurt_blink_interval, 0.01)
		alpha = 0.45 if fmod(_hurt_invuln_timer, blink * 2.0) < blink else 1.0
	visual.set_alpha(alpha)

func _sync_facing_visuals() -> void:
	visual.set_facing(_facing)
	attack_pivot.scale.x = _facing

func _set_hp(new_hp: int) -> void:
	var clamped := clampi(new_hp, 0, max_hp)
	if clamped == hp:
		return
	hp = clamped
	hp_changed.emit(hp, max_hp)
	SceneTransition.store_player_stats(hp, stamina)

func _change_stamina(new_value: float) -> void:
	var clamped := clampf(new_value, 0.0, maxf(max_stamina, 0.0))
	if is_equal_approx(clamped, stamina):
		return
	stamina = clamped
	stamina_changed.emit(stamina, max_stamina)
	SceneTransition.store_player_stats(hp, stamina)

func _can_spend(cost: float) -> bool:
	return cost <= 0.0 or stamina >= cost

func _spend_stamina(cost: float) -> void:
	if cost <= 0.0:
		return
	_change_stamina(stamina - cost)
	_stamina_regen_timer = stamina_regen_delay

func _cancel_roll_if_active() -> void:
	if _roll_timer > 0.0:
		_roll_timer = 0.0
		is_invulnerable = false

func _cancel_dash_if_active() -> void:
	_dash_timer = 0.0

func _set_low_hitbox(active: bool) -> void:
	if active == _is_low_hitbox:
		return
	_is_low_hitbox = active
	var rect := collision_shape.shape as RectangleShape2D
	if rect == null:
		return
	if _is_low_hitbox:
		rect.size = Vector2(48, 42)
		collision_shape.position = Vector2(0, 21)
	else:
		rect.size = Vector2(48, 84)
		collision_shape.position = Vector2(0, 0)
	visual.set_placeholder_crouch(_is_low_hitbox)
