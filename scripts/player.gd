class_name Player
extends CharacterBody2D

enum AttackState { NONE, WINDUP, ACTIVE, COOLDOWN }
enum AttackKind { LIGHT, HEAVY }
enum AttackDir { HORIZONTAL, DOWN, UP }

@export_group("Movement (1920x1080 / 3x Scale)")
@export var speed := 540.0
@export var crouch_speed_multiplier := 0.5
@export var acceleration := 4200.0
@export var deceleration := 5400.0
@export var jump_velocity := -1020.0
@export var gravity := 2940.0
@export var coyote_time := 0.15
@export var jump_buffer_time := 0.1
@export var jump_cut := 0.5

@export_group("Crouch Safety")
@export var stand_size := Vector2(48, 84)
@export var crouch_size := Vector2(48, 42)
@export var crouch_offset_y := 21.0
@export var crouch_ceiling_mask := 1

@export_group("Movement Techs & Unlockables")
@export var has_dash := true
@export var dash_speed := 1350.0
@export var dash_duration := 0.18
@export var dash_cooldown := 0.75
@export var air_dashes_per_airtime := 1
@export var has_roll := true
@export var roll_speed := 720.0
@export var roll_duration := 0.26
@export var roll_cooldown := 0.60
@export var has_weapon := false
@export var has_heavy := false
## Sandbox/test scenes opt in so every ability can be tried without a run.
@export var unlock_all_for_test := false
## Arena rooms block healing; retry restores full HP from the pre-arena shrine.
@export var healing_disabled := false
## Double jump is cut from Part 1; permanently locked off.
@export var has_double_jump := false

@export_group("Wall Slide & Wall Jump")
## Driven by GameState.has_climbing_gear (armory pickup) in refresh_unlocks().
@export var has_wall_jump := false
@export var wall_slide_max_speed := 180.0
@export var wall_jump_velocity := Vector2(620.0, -980.0)
@export var wall_jump_lock_time := 0.14
@export var wall_jump_hop_velocity := Vector2(250.0, -1060.0)
@export var wall_jump_hop_lock_time := 0.06
@export var wall_coyote_time := 0.12
@export var wall_slide_dust_interval := 0.18

@export_group("Input Buffering")
@export var attack_buffer_time := 0.16
@export var dash_buffer_time := 0.12
@export var roll_buffer_time := 0.14

@export_group("Light Attack Combo")
@export var light_damage_combo: Array[int] = [1, 1, 2]
@export var light_knockback_combo: Array[float] = [450.0, 520.0, 760.0]
@export var light_reach_combo: Array[float] = [69.12, 73.44, 83.16]
@export var light_windup_combo: Array[float] = [0.0, 0.03, 0.05]
@export var light_active_combo: Array[float] = [0.09, 0.09, 0.12]
@export var light_cooldown_combo: Array[float] = [0.25, 0.25, 0.40]
@export var light_lunge_combo: Array[float] = [0.0, 0.0, 0.0]
@export var light_hitstop_combo: Array[float] = [0.035, 0.045, 0.07]
@export var light_shake_combo: Array[float] = [0.10, 0.14, 0.20]
@export var combo_reset_window := 0.30

@export_group("Heavy Attack")
@export var heavy_damage := 3
@export var heavy_knockback := 900.0
@export var heavy_windup := 0.30
@export var heavy_active := 0.15
@export var heavy_cooldown := 0.60
@export var heavy_lunge := 0.0
@export var heavy_reach := 75.6
@export var heavy_hitstop := 0.07
@export var heavy_shake := 0.24

@export_group("Attack Recoil")
## Push back on the player when a sideways hit lands (ground or air). 0 turns it off.
@export var light_recoil_speed := 220.0
@export var light_recoil_time := 0.08
@export var heavy_recoil_speed := 300.0
@export var heavy_recoil_time := 0.09

@export_group("Air Attacks & Pogo")
@export var air_down_attack_enabled := true
@export var air_attack_damage := 1
@export var air_attack_knockback := 420.0
@export var air_down_attack_damage := 1
@export var air_down_attack_knockback := 260.0
@export var pogo_bounce_enabled := true
@export var pogo_bounce_velocity := -780.0
@export var pogo_resets_air_dash := true

@export_group("Vitals")
@export var max_hp := 6

@export_group("Death Zones")
@export var death_zone_damage := 1
## How clear of a pit's spikes the body must be before a spot counts as safe.
@export var safe_ledge_margin := 24.0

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
@export var pogo_shake := 0.12

signal hp_changed(current: int, maximum: int)
signal died

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var visual: CharacterVisual = $Visual
@onready var camera: CameraFeedback = $Camera2D
@onready var attack_pivot: Node2D = $AttackPivot
@onready var attack_hitbox: Area2D = $AttackPivot/Hitbox
@onready var attack_shape: CollisionShape2D = $AttackPivot/Hitbox/CollisionShape2D
@onready var attack_visual: Node2D = $AttackPivot/Hitbox/Visual
@onready var down_visual: Node2D = $AttackPivot/Hitbox/DownVisual
@onready var up_visual: Node2D = $AttackPivot/Hitbox/UpVisual

var hp: int = 0
var is_invulnerable: bool = false

var _facing := 1.0
var _dash_direction := 1.0
var _roll_direction := 1.0
var _coyote_timer := 0.0
var _jump_buffer_timer := 0.0
var _air_dashes_left := 1
var _was_on_floor := true

var _dash_timer := 0.0
var _dash_cooldown_timer := 0.0
var _roll_timer := 0.0
var _roll_cooldown_timer := 0.0
var _light_cooldown_timer := 0.0
var _heavy_cooldown_timer := 0.0
var _is_low_hitbox := false
var _wall_dir := 0.0
var _last_wall_dir := 0.0
var _wall_coyote_timer := 0.0
var _wall_jump_lock_timer := 0.0
var _is_wall_sliding := false
var _wall_dust_timer := 0.0

var _buffer_light := 0.0
var _buffer_heavy := 0.0
var _buffer_dash := 0.0
var _buffer_roll := 0.0

var _attack_state := AttackState.NONE
var _attack_kind := AttackKind.LIGHT
var _attack_dir := AttackDir.HORIZONTAL
var _attack_timer := 0.0
var _attack_damage := 0
var _attack_knockback := 0.0
var _attack_active_time := 0.0
var _attack_cooldown_time := 0.0
var _attack_hitstop := 0.0
var _attack_shake := 0.0
var _attack_facing := 1.0
var _attack_color := Color.WHITE
var _attack_is_heavy := false
var _attack_reach := 54.0
var _attack_lunge := 0.0
var _recoil_timer := 0.0
var _recoil_velocity := 0.0
var _combo_index := -1
var _combo_window_timer := 0.0
var _hit_bodies: Array[Node2D] = []

var _hurt_invuln_timer := 0.0
var _hurt_stun_timer := 0.0
var _hurt_flash_timer := 0.0
var _is_dead := false
var _step_dust_timer := 0.0
var _last_safe_position := Vector2.ZERO
var _has_safe_position := false

func _ready() -> void:
	add_to_group("player")
	attack_shape.disabled = true
	attack_visual.visible = false
	down_visual.visible = false
	up_visual.visible = false
	attack_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	attack_hitbox.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	attack_visual.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	down_visual.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	up_visual.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if attack_shape.shape != null:
		attack_shape.shape = attack_shape.shape.duplicate()
	attack_hitbox.body_entered.connect(_on_attack_hitbox_body_entered)
	attack_visual.reset_physics_interpolation()
	down_visual.reset_physics_interpolation()
	up_visual.reset_physics_interpolation()
	refresh_unlocks()

	var saved_hp: int = SceneTransition.get_saved_hp()
	hp = clampi(saved_hp, 1, maxi(max_hp, 1)) if saved_hp > 0 else maxi(max_hp, 1)

	_air_dashes_left = air_dashes_per_airtime
	visual.set_placeholder_crouch(false)
	_sync_facing_visuals()
	_update_visual_state()
	hp_changed.emit(hp, max_hp)
	_remember_hp()
	reset_physics_interpolation()

func refresh_unlocks() -> void:
	if unlock_all_for_test:
		has_dash = true
		has_roll = true
		has_weapon = true
		has_heavy = true
		has_wall_jump = true
	else:
		has_dash = GameState.has_dash
		has_roll = GameState.has_roll
		has_weapon = GameState.brother_weapon_1
		has_heavy = GameState.brother_weapon_2
		has_wall_jump = GameState.has_climbing_gear
	has_double_jump = false

func _physics_process(delta: float) -> void:
	_tick_status_timers(delta)

	if not _is_dead and not SceneTransition.is_busy() and is_on_floor():
		_track_safe_ledge()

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
		_air_dashes_left = air_dashes_per_airtime
		_wall_dir = 0.0
		_wall_coyote_timer = 0.0
		_wall_jump_lock_timer = 0.0
		_is_wall_sliding = false
	else:
		_coyote_timer = maxf(_coyote_timer - delta, 0.0)
		_wall_dir = _detect_wall_dir()
		if has_wall_jump and _wall_dir != 0.0 and not _is_low_hitbox:
			_last_wall_dir = _wall_dir
			_wall_coyote_timer = wall_coyote_time

	if Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = jump_buffer_time
	if Input.is_action_just_pressed("light_attack"):
		_buffer_light = attack_buffer_time
	if Input.is_action_just_pressed("heavy_attack"):
		_buffer_heavy = attack_buffer_time
	if Input.is_action_just_pressed("dash"):
		_buffer_dash = dash_buffer_time
	if Input.is_action_just_pressed("roll"):
		_buffer_roll = roll_buffer_time

	var direction := Input.get_axis("move_left", "move_right")
	var can_turn := _attack_state == AttackState.NONE or _attack_state == AttackState.COOLDOWN
	if direction != 0.0 and can_turn and _roll_timer <= 0.0 and _dash_timer <= 0.0 and _wall_jump_lock_timer <= 0.0:
		_facing = signf(direction)
	_sync_facing_visuals()

	# Active Dash (horizontal burst, pauses gravity briefly)
	if _dash_timer > 0.0:
		_is_wall_sliding = false
		_dash_timer = maxf(_dash_timer - delta, 0.0)
		velocity = Vector2(_dash_direction * dash_speed, 0.0)
		if _dash_timer == 0.0:
			velocity.x = _dash_direction * speed * 0.5
		move_and_slide()
		_update_visual_state()
		return

	# Trigger Dash (ground or limited mid-air dashes; cancels Roll & Attack cleanly)
	if _buffer_dash > 0.0 and has_dash and _dash_cooldown_timer == 0.0:
		var grounded := is_on_floor()
		if grounded or _air_dashes_left > 0:
			_buffer_dash = 0.0
			if not grounded:
				_air_dashes_left -= 1
			_cancel_roll_if_active()
			_cancel_attack(true)
			_reset_wall_state()
			_set_low_hitbox(false)
			_dash_direction = signf(direction) if direction != 0.0 else _facing
			_facing = _dash_direction
			_sync_facing_visuals()
			_dash_timer = dash_duration
			_dash_cooldown_timer = dash_cooldown
			velocity = Vector2(_dash_direction * dash_speed, 0.0)
			_on_dash_started()
			move_and_slide()
			_update_visual_state()
			return

	if not is_on_floor():
		velocity.y += gravity * delta

	# Trigger Roll (grounded only, brief i-frames + low hitbox; cancels Attack cleanly)
	if _buffer_roll > 0.0 and has_roll and is_on_floor() and _roll_timer == 0.0 and _roll_cooldown_timer == 0.0:
		_buffer_roll = 0.0
		_cancel_attack(true)
		_roll_direction = signf(direction) if direction != 0.0 else _facing
		_facing = _roll_direction
		_sync_facing_visuals()
		_roll_timer = roll_duration
		_roll_cooldown_timer = roll_cooldown
		_set_low_hitbox(true)
		_on_roll_started()

	if _roll_timer > 0.0:
		_roll_timer = maxf(_roll_timer - delta, 0.0)
		velocity.x = _roll_direction * roll_speed
		if _roll_timer == 0.0:
			var still_crouched := is_on_floor() and Input.is_action_pressed("crouch")
			_set_low_hitbox(still_crouched)
	else:
		var want_crouch := is_on_floor() and Input.is_action_pressed("crouch")
		if want_crouch:
			_set_low_hitbox(true)
		elif _is_low_hitbox:
			_set_low_hitbox(false)

	# Wall slide (only when enabled, airborne, falling, and pressing into the wall)
	if has_wall_jump and not is_on_floor() and _wall_dir != 0.0 and not _is_low_hitbox and velocity.y > 0.0 and _roll_timer <= 0.0 and _attack_state == AttackState.NONE and (direction * _wall_dir > 0.1):
		_is_wall_sliding = true
		velocity.y = minf(velocity.y, wall_slide_max_speed)
		_tick_wall_slide_dust(delta)
	else:
		_is_wall_sliding = false

	# Jump (coyote + buffered; wall jump when enabled; double jump intentionally absent)
	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0 and not _is_wall_sliding:
		if not _is_low_hitbox or _can_stand_up():
			_cancel_roll_if_active()
			velocity.y = jump_velocity
			_coyote_timer = 0.0
			_jump_buffer_timer = 0.0
			_set_low_hitbox(false)
			_on_jumped()
	elif _jump_buffer_timer > 0.0 and has_wall_jump and not is_on_floor() and _wall_coyote_timer > 0.0 and not _is_low_hitbox:
		var push_dir := -_last_wall_dir
		# Holding toward the wall gives a short hop so the same wall can be climbed;
		# holding away (or no input) keeps the long leap.
		var toward_wall := direction * _last_wall_dir > 0.1
		var jump_vel := wall_jump_hop_velocity if toward_wall else wall_jump_velocity
		_cancel_attack(true)
		velocity = Vector2(push_dir * jump_vel.x, jump_vel.y)
		_facing = push_dir
		_wall_jump_lock_timer = wall_jump_hop_lock_time if toward_wall else wall_jump_lock_time
		_wall_coyote_timer = 0.0
		_coyote_timer = 0.0
		_jump_buffer_timer = 0.0
		_is_wall_sliding = false
		_sync_facing_visuals()
		_on_jumped()

	if Input.is_action_just_released("jump") and velocity.y < 0.0:
		velocity.y *= jump_cut

	# Horizontal control (crouch slow, wall-jump lock, attack locks: windup brakes, active keeps lunge)
	if _recoil_timer > 0.0 and _roll_timer <= 0.0 and _wall_jump_lock_timer <= 0.0:
		# Recoil briefly wins over a held direction.
		_recoil_timer = maxf(_recoil_timer - delta, 0.0)
		velocity.x = _recoil_velocity if _recoil_timer > 0.0 else 0.0
	elif _roll_timer <= 0.0:
		if _attack_state == AttackState.WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, deceleration * delta)
		elif _attack_state == AttackState.ACTIVE:
			pass
		elif _wall_jump_lock_timer > 0.0:
			pass
		else:
			var target_speed := speed * crouch_speed_multiplier if _is_low_hitbox else speed
			var rate := acceleration if direction != 0.0 else deceleration
			velocity.x = move_toward(velocity.x, direction * target_speed, rate * delta)

	var fall_speed := velocity.y
	_update_attack(delta)
	move_and_slide()
	if is_on_floor() and not _was_on_floor:
		_on_landed(fall_speed)
	_was_on_floor = is_on_floor()
	_tick_footstep_dust(delta)
	_update_visual_state()

# --- Attacks -----------------------------------------------------------------

func _update_attack(delta: float) -> void:
	if _roll_timer > 0.0 or _dash_timer > 0.0:
		return
	match _attack_state:
		AttackState.NONE:
			if _combo_window_timer > 0.0:
				_combo_window_timer = maxf(_combo_window_timer - delta, 0.0)
				if _combo_window_timer <= 0.0:
					_combo_index = -1
			if _buffer_light > 0.0:
				_try_start_light()
			elif _buffer_heavy > 0.0:
				_try_start_heavy()
		AttackState.WINDUP:
			_attack_timer = maxf(_attack_timer - delta, 0.0)
			if _attack_timer <= 0.0:
				_enter_attack_active()
		AttackState.ACTIVE:
			_attack_timer = maxf(_attack_timer - delta, 0.0)
			for body in attack_hitbox.get_overlapping_bodies():
				_try_hit(body as Node2D)
			if _attack_timer <= 0.0:
				_enter_attack_cooldown()
		AttackState.COOLDOWN:
			_attack_timer = maxf(_attack_timer - delta, 0.0)
			if _attack_timer <= 0.0:
				_enter_attack_none()

func _try_start_light() -> bool:
	if _roll_timer > 0.0 or _dash_timer > 0.0 or _light_cooldown_timer > 0.0:
		return false
	_buffer_light = 0.0
	if Input.is_action_pressed("aim_up"):
		_combo_index = -1
		_combo_window_timer = 0.0
		_start_attack(AttackKind.LIGHT, AttackDir.UP, air_attack_damage, air_attack_knockback, 0.0, _cf(light_active_combo, 0), _cf(light_cooldown_combo, 0), 64.8, _cf(light_hitstop_combo, 0), _cf(light_shake_combo, 0), Color(1.0, 0.9, 0.25), 0.0, 0.0, -1)
		return true
	if not is_on_floor():
		_combo_index = -1
		_combo_window_timer = 0.0
		var can_down_air := air_down_attack_enabled and has_weapon
		var dir := AttackDir.DOWN if can_down_air and Input.is_action_pressed("crouch") else AttackDir.HORIZONTAL
		var dmg := air_down_attack_damage if dir == AttackDir.DOWN else air_attack_damage
		var kb := air_down_attack_knockback if dir == AttackDir.DOWN else air_attack_knockback
		var air_reach := 54.0 if dir == AttackDir.DOWN else _cf(light_reach_combo, 0)
		_start_attack(AttackKind.LIGHT, dir, dmg, kb, 0.0, _cf(light_active_combo, 0), _cf(light_cooldown_combo, 0), air_reach, _cf(light_hitstop_combo, 0), _cf(light_shake_combo, 0), Color(1.0, 0.9, 0.25), 0.0, 0.04, -1)
		return true
	var idx := 0
	if _combo_index >= 0 and _combo_index < 2 and _combo_window_timer > 0.0:
		idx = _combo_index + 1
	_start_attack(
		AttackKind.LIGHT, AttackDir.HORIZONTAL,
		_ci(light_damage_combo, idx), _cf(light_knockback_combo, idx),
		_cf(light_windup_combo, idx), _cf(light_active_combo, idx), _cf(light_cooldown_combo, idx),
		_cf(light_reach_combo, idx), _cf(light_hitstop_combo, idx), _cf(light_shake_combo, idx),
		Color(1.0, 0.9, 0.25), _cf(light_lunge_combo, idx), 0.0, idx
	)
	return true

func _try_start_heavy() -> bool:
	if _roll_timer > 0.0 or _dash_timer > 0.0 or _heavy_cooldown_timer > 0.0:
		return false
	if not has_heavy:
		_buffer_heavy = 0.0
		return false
	_buffer_heavy = 0.0
	_combo_index = -1
	_combo_window_timer = 0.0
	if Input.is_action_pressed("aim_up"):
		_start_attack(AttackKind.HEAVY, AttackDir.UP, heavy_damage, heavy_knockback, heavy_windup, heavy_active, heavy_cooldown, heavy_reach, heavy_hitstop, heavy_shake, Color(1.0, 0.4, 0.2), 0.0, 0.0, -1)
		return true
	_start_attack(AttackKind.HEAVY, AttackDir.HORIZONTAL, heavy_damage, heavy_knockback, heavy_windup, heavy_active, heavy_cooldown, heavy_reach, heavy_hitstop, heavy_shake, Color(1.0, 0.4, 0.2), heavy_lunge, 0.0, -1)
	return true

func _start_attack(kind: AttackKind, dir: AttackDir, dmg: int, kb: float, windup: float, active: float, cooldown: float, reach: float, hitstop: float, shake: float, swing_color: Color, lunge: float, windup_pose: float, combo_idx: int) -> void:
	_attack_kind = kind
	AudioManager.play_sfx("light_swing", 0.08, 0.0 if kind == AttackKind.LIGHT else -3.0)
	_attack_dir = dir
	_attack_damage = dmg
	_attack_knockback = kb
	_attack_active_time = active
	_attack_cooldown_time = cooldown
	_attack_hitstop = hitstop
	_attack_shake = shake
	_attack_color = swing_color
	_attack_is_heavy = kind == AttackKind.HEAVY
	_attack_reach = reach
	_attack_lunge = lunge
	_attack_facing = _facing
	_combo_index = combo_idx
	_combo_window_timer = 0.0
	_hit_bodies.clear()
	attack_pivot.scale.x = _attack_facing
	_apply_attack_geometry()
	if windup > 0.0:
		_attack_state = AttackState.WINDUP
		_attack_timer = windup
		attack_shape.set_deferred("disabled", true)
		if _attack_is_heavy:
			visual.set_pose(Vector2(0.86, 1.12), Vector2(0.0, -3.0))
		_show_swing_visual(swing_color, true)
	else:
		if windup_pose > 0.0:
			visual.set_pose(Vector2(0.92, 1.06), Vector2(0.0, 0.0))
		_enter_attack_active()

func _apply_attack_geometry() -> void:
	var rect := attack_shape.shape as RectangleShape2D
	if rect != null:
		rect.size = Vector2(72, 48) if _attack_is_heavy else Vector2(60, 42)
		if _attack_dir == AttackDir.DOWN:
			rect.size = Vector2(42, 60)
			attack_shape.position = Vector2(0.0, 52.0)
		elif _attack_dir == AttackDir.UP:
			# +20% reach up: scale hitbox (and matching UpVisual in player.tscn) about origin.
			rect.size = Vector2(50.4, 72)
			attack_shape.position = Vector2(0.0, -62.4)
		else:
			attack_shape.position = Vector2(_attack_reach, 0.0)

func _enter_attack_active() -> void:
	_attack_state = AttackState.ACTIVE
	_attack_timer = _attack_active_time
	attack_shape.set_deferred("disabled", false)
	_show_swing_visual(_attack_color, false)
	visual.set_pose()
	if _attack_lunge > 0.0 and _attack_dir == AttackDir.HORIZONTAL:
		velocity.x = _attack_facing * _attack_lunge

func _enter_attack_cooldown() -> void:
	_attack_state = AttackState.COOLDOWN
	_attack_timer = _attack_cooldown_time
	if _attack_is_heavy:
		_heavy_cooldown_timer = _attack_cooldown_time
	else:
		_light_cooldown_timer = _attack_cooldown_time
	attack_shape.set_deferred("disabled", true)
	_hide_swing_visual()
	visual.set_pose()

func _enter_attack_none() -> void:
	var prev_kind := _attack_kind
	var prev_dir := _attack_dir
	var prev_combo := _combo_index
	_attack_state = AttackState.NONE
	_attack_timer = 0.0
	_hit_bodies.clear()
	attack_shape.set_deferred("disabled", true)
	_hide_swing_visual()
	visual.set_pose()
	if prev_kind == AttackKind.LIGHT and prev_dir == AttackDir.HORIZONTAL and prev_combo >= 0 and prev_combo < 2:
		_combo_window_timer = combo_reset_window
	else:
		_combo_index = -1
		_combo_window_timer = 0.0

func _cancel_attack(reset_combo := true) -> void:
	_recoil_timer = 0.0
	if reset_combo:
		_combo_index = -1
		_combo_window_timer = 0.0
	_attack_timer = 0.0
	_hit_bodies.clear()
	attack_shape.set_deferred("disabled", true)
	_hide_swing_visual()
	if _attack_state != AttackState.NONE:
		_attack_state = AttackState.NONE
		visual.set_pose()

func _show_swing_visual(color: Color, windup: bool) -> void:
	var is_down := _attack_dir == AttackDir.DOWN
	var is_up := _attack_dir == AttackDir.UP
	attack_visual.visible = not is_down and not is_up
	down_visual.visible = is_down
	up_visual.visible = is_up
	var alpha := 0.45 if windup else 1.0
	if is_down or is_up:
		var vertical_visual := down_visual if is_down else up_visual
		vertical_visual.modulate = Color(color.r, color.g, color.b, alpha)
		vertical_visual.scale = Vector2.ONE
		vertical_visual.rotation = 0.0
		vertical_visual.reset_physics_interpolation()
	else:
		attack_visual.position = Vector2(_attack_reach, 0.0)
		attack_visual.rotation = 0.0
		attack_visual.scale = Vector2(1.2, 48.0 / 42.0) if _attack_is_heavy else Vector2.ONE
		attack_visual.modulate = Color(color.r, color.g, color.b, alpha)
		attack_visual.reset_physics_interpolation()
	attack_pivot.reset_physics_interpolation()

func _hide_swing_visual() -> void:
	attack_visual.visible = false
	attack_visual.scale = Vector2.ONE
	attack_visual.rotation = 0.0
	attack_visual.modulate = Color.WHITE
	attack_visual.reset_physics_interpolation()
	down_visual.visible = false
	down_visual.scale = Vector2.ONE
	down_visual.rotation = 0.0
	down_visual.modulate = Color.WHITE
	down_visual.reset_physics_interpolation()
	up_visual.visible = false
	up_visual.scale = Vector2.ONE
	up_visual.rotation = 0.0
	up_visual.modulate = Color.WHITE
	up_visual.reset_physics_interpolation()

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
	var result: Variant = body.call("take_damage", _attack_damage, _attack_facing * _attack_knockback, _attack_is_heavy)
	if result is bool and result:
		_on_attack_landed(body)

func _on_attack_landed(body: Node2D) -> void:
	var stop_time := _attack_hitstop
	if stop_time > 0.0:
		SceneTransition.hit_stop(stop_time, hitstop_slow)
	camera.add_trauma(_attack_shake)
	if _attack_dir == AttackDir.DOWN and _attack_kind == AttackKind.LIGHT:
		_do_pogo(body)
	elif _attack_dir == AttackDir.HORIZONTAL:
		_start_recoil()

func _start_recoil() -> void:
	var push := heavy_recoil_speed if _attack_is_heavy else light_recoil_speed
	var time := heavy_recoil_time if _attack_is_heavy else light_recoil_time
	if push <= 0.0 or time <= 0.0:
		return
	_recoil_velocity = -_attack_facing * push
	_recoil_timer = time
	velocity.x = _recoil_velocity

func _do_pogo(body: Node2D) -> void:
	if body != null and is_instance_valid(body) and body.has_method("on_pogo"):
		body.call("on_pogo")
	if pogo_bounce_enabled:
		velocity.y = pogo_bounce_velocity
		_coyote_timer = 0.0
		if pogo_resets_air_dash:
			_air_dashes_left = air_dashes_per_airtime
		camera.add_trauma(pogo_shake)

func is_attack_active() -> bool:
	return _attack_state == AttackState.ACTIVE

func get_attack_rect_global() -> Rect2:
	if _attack_state != AttackState.ACTIVE:
		return Rect2()
	var rect := attack_shape.shape as RectangleShape2D
	if rect == null:
		return Rect2()
	var center := attack_hitbox.to_global(attack_shape.position)
	return Rect2(center - rect.size * 0.5, rect.size)

func get_combo_index() -> int:
	return _combo_index

# --- Damage ------------------------------------------------------------------

func is_dodge_active() -> bool:
	# Roll i-frames only; Dash never dodges damage.
	return _roll_timer > 0.0

func take_damage(amount: int, knockback: Vector2, ignore_dodge_iframes := false) -> bool:
	if amount <= 0 or _is_dead or SceneTransition.is_busy():
		return false
	if is_invulnerable or _hurt_invuln_timer > 0.0:
		return false
	if is_dodge_active() and not ignore_dodge_iframes:
		return false
	_cancel_attack(true)
	_cancel_roll_if_active()
	_cancel_dash_if_active()
	_reset_wall_state()
	_clear_buffers()
	_set_low_hitbox(false)
	_hurt_stun_timer = hurt_stun_duration
	AudioManager.play_sfx("hurt", 0.05)
	_hurt_invuln_timer = hurt_invulnerability
	if hurt_flash_duration > 0.0:
		_hurt_flash_timer = hurt_flash_duration
		visual.set_flash(true)
	else:
		visual.set_flash(false)
	velocity = knockback
	camera.add_trauma(hurt_shake)
	VfxHelper.hit_spark(_vfx_parent(), global_position, Color(1.0, 0.42, 0.42, 1.0), false)
	_set_hp(hp - amount)
	if hp <= 0:
		_die()
	else:
		_update_visual_state()
	return true

## The Guardian's scripted surge, and nothing else: ignores roll/hurt i-frames,
## always leaves exactly 1 HP and never kills.
func apply_surge(knockback: Vector2, invuln_time := 2.0) -> bool:
	if _is_dead or SceneTransition.is_busy():
		return false
	AudioManager.play_sfx("blessing_break", 0.05)
	_cancel_attack(true)
	_cancel_roll_if_active()
	_cancel_dash_if_active()
	_reset_wall_state()
	_clear_buffers()
	_set_low_hitbox(false)
	_hurt_stun_timer = hurt_stun_duration
	_hurt_invuln_timer = maxf(hurt_invulnerability, invuln_time)
	_hurt_flash_timer = maxf(hurt_flash_duration, 0.22)
	visual.set_flash(true)
	velocity = knockback
	camera.add_trauma(0.65)
	VfxHelper.hit_spark(_vfx_parent(), global_position, Color(1.0, 0.9, 0.45, 1.0), true)
	_set_hp(1)
	_update_visual_state()
	return true

## Death-zone fall: bypasses i-frames, costs HP, then returns to the
## last stable ledge. At 0 HP it falls through to normal death and shrine respawn.
func apply_death_zone_fall() -> void:
	if _is_dead or SceneTransition.is_busy():
		return
	_cancel_attack(true)
	_cancel_roll_if_active()
	_cancel_dash_if_active()
	_reset_wall_state()
	_clear_buffers()
	_set_low_hitbox(false)
	_hurt_stun_timer = 0.0
	velocity = Vector2.ZERO
	AudioManager.play_sfx("hurt", 0.05)
	camera.add_trauma(hurt_shake)
	_set_hp(hp - death_zone_damage)
	if hp <= 0:
		_die()
		return
	_hurt_invuln_timer = 0.0
	_hurt_flash_timer = maxf(hurt_flash_duration, 0.18)
	visual.set_flash(true)
	_update_visual_state()
	if _has_safe_position:
		SceneTransition.teleport_player(self, _last_safe_position)
	else:
		_die()

## Stable ground only: moving and crumbling platforms never become the return point.
func _track_safe_ledge() -> void:
	var space := get_world_2d().direct_space_state
	if space == null:
		return
	var exclude: Array[RID] = [get_rid()]
	var from := global_position + Vector2(0.0, stand_size.y * 0.5 - 2.0)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, 16.0), 1, exclude)
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return
	var collider: Variant = hit.get("collider")
	if collider is CrumblingPlatform or collider is MovingPlatform:
		return
	# Half over a pit's edge is still grounded, but returning there would put the
	# player straight back on the spikes.
	var footprint := Rect2(global_position - stand_size * 0.5, stand_size).grow(safe_ledge_margin)
	for zone in get_tree().get_nodes_in_group("death_zones"):
		if zone.overlaps_rect(footprint):
			return
	_last_safe_position = global_position
	_has_safe_position = true

func heal(amount: int) -> void:
	if _is_dead or amount <= 0 or healing_disabled:
		return
	_set_hp(hp + amount)

func begin_transition() -> void:
	if _is_dead:
		return
	_cancel_attack(true)
	_cancel_roll_if_active()
	_cancel_dash_if_active()
	_reset_wall_state()
	_clear_buffers()
	_set_low_hitbox(false)
	_jump_buffer_timer = 0.0
	velocity.x = 0.0
	_update_visual_state()

func is_alive() -> bool:
	return not _is_dead and not SceneTransition.is_busy()

func get_facing() -> float:
	return _facing

func is_wall_sliding() -> bool:
	return _is_wall_sliding

func _die() -> void:
	if _is_dead:
		return
	_is_dead = true
	_cancel_attack(true)
	_cancel_roll_if_active()
	_cancel_dash_if_active()
	_reset_wall_state()
	_clear_buffers()
	_set_low_hitbox(false)
	_hurt_stun_timer = 0.0
	visual.set_flash(false)
	visual.set_tint(Color(1.0, 0.55, 0.55))
	VfxHelper.death_burst(_vfx_parent(), global_position, Color(0.85, 0.85, 0.92, 1.0))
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
	_dash_cooldown_timer = maxf(_dash_cooldown_timer - delta, 0.0)
	_roll_cooldown_timer = maxf(_roll_cooldown_timer - delta, 0.0)
	_light_cooldown_timer = maxf(_light_cooldown_timer - delta, 0.0)
	_heavy_cooldown_timer = maxf(_heavy_cooldown_timer - delta, 0.0)
	_wall_coyote_timer = maxf(_wall_coyote_timer - delta, 0.0)
	_wall_jump_lock_timer = maxf(_wall_jump_lock_timer - delta, 0.0)
	_jump_buffer_timer = maxf(_jump_buffer_timer - delta, 0.0)
	_buffer_light = maxf(_buffer_light - delta, 0.0)
	_buffer_heavy = maxf(_buffer_heavy - delta, 0.0)
	_buffer_dash = maxf(_buffer_dash - delta, 0.0)
	_buffer_roll = maxf(_buffer_roll - delta, 0.0)
	if _hurt_invuln_timer > 0.0:
		_hurt_invuln_timer = maxf(_hurt_invuln_timer - delta, 0.0)
	if _hurt_flash_timer > 0.0:
		_hurt_flash_timer = maxf(_hurt_flash_timer - delta, 0.0)
		if _hurt_flash_timer <= 0.0 and not _is_dead:
			visual.set_flash(false)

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
	_remember_hp()

## Carries health across rooms and into the save.
func _remember_hp() -> void:
	SceneTransition.store_player_stats(hp)
	# The Arena shortcut is a sandbox and must not change the real run's save.
	if SceneTransition.shortcut_unlock_all:
		return
	# Dying already means a full-health respawn, so a death is saved as full.
	var kept := hp if hp > 0 else -1
	if kept == GameState.current_hp:
		return
	GameState.current_hp = kept
	SaveManager.save_hp()

func _detect_wall_dir() -> float:
	if not is_on_wall_only():
		return 0.0
	var normal := get_wall_normal()
	if absf(normal.x) <= 0.7:
		return 0.0
	return -signf(normal.x)

func _reset_wall_state() -> void:
	_wall_dir = 0.0
	_wall_coyote_timer = 0.0
	_wall_jump_lock_timer = 0.0
	_is_wall_sliding = false
	_wall_dust_timer = 0.0

func _tick_wall_slide_dust(delta: float) -> void:
	_wall_dust_timer = maxf(_wall_dust_timer - delta, 0.0)
	if _wall_dust_timer <= 0.0:
		_wall_dust_timer = wall_slide_dust_interval
		VfxHelper.dust_puff(_vfx_parent(), global_position + Vector2(_wall_dir * 24.0, 8.0), -_wall_dir, 0.45)

func _clear_buffers() -> void:
	_buffer_light = 0.0
	_buffer_heavy = 0.0
	_buffer_dash = 0.0
	_buffer_roll = 0.0

func _cancel_roll_if_active() -> void:
	if _roll_timer > 0.0:
		_roll_timer = 0.0

func _cancel_dash_if_active() -> void:
	_dash_timer = 0.0

func _can_stand_up() -> bool:
	var space := get_world_2d().direct_space_state
	if space == null:
		return true
	var query := PhysicsShapeQueryParameters2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(stand_size.x - 4.0, stand_size.y - 4.0)
	query.shape = rect
	query.transform = Transform2D(0.0, global_position + Vector2(0.0, -1.0))
	query.collision_mask = crouch_ceiling_mask
	var exclude: Array[RID] = [get_rid()]
	query.exclude = exclude
	return space.intersect_shape(query, 1).is_empty()

func _set_low_hitbox(active: bool) -> void:
	if active == _is_low_hitbox:
		return
	if not active and not _can_stand_up():
		return
	_is_low_hitbox = active
	var rect := collision_shape.shape as RectangleShape2D
	if rect == null:
		return
	if _is_low_hitbox:
		rect.size = crouch_size
		collision_shape.position = Vector2(0.0, crouch_offset_y)
	else:
		rect.size = stand_size
		collision_shape.position = Vector2.ZERO
	visual.set_placeholder_crouch(_is_low_hitbox)

func is_low_hitbox() -> bool:
	return _is_low_hitbox

func _ci(arr: Array[int], idx: int) -> int:
	if arr.is_empty():
		return 1
	return arr[clampi(idx, 0, arr.size() - 1)]

func _cf(arr: Array[float], idx: int) -> float:
	if arr.is_empty():
		return 0.0
	return arr[clampi(idx, 0, arr.size() - 1)]

# --- VFX / audio hooks --------------------------------------------------------

func _vfx_parent() -> Node:
	var tree := get_tree()
	if tree != null and tree.current_scene != null:
		return tree.current_scene
	return get_parent()

func _feet_pos() -> Vector2:
	return global_position + Vector2(0.0, 42.0)

func _tick_footstep_dust(delta: float) -> void:
	if _is_dead or not is_on_floor():
		return
	_step_dust_timer = maxf(_step_dust_timer - delta * (0.6 if _is_low_hitbox else 1.0), 0.0)
	if _step_dust_timer <= 0.0 and absf(velocity.x) > speed * 0.55:
		_step_dust_timer = 0.24
		VfxHelper.dust_puff(_vfx_parent(), _feet_pos(), signf(velocity.x), 0.55)

func _on_jumped() -> void:
	VfxHelper.dust_puff(_vfx_parent(), _feet_pos(), 0.0, 0.8)
	AudioManager.play_sfx("jump", 0.05)

func _on_landed(impact_speed := 0.0) -> void:
	var strength := clampf(impact_speed / 900.0, 0.5, 1.4)
	VfxHelper.dust_puff(_vfx_parent(), _feet_pos(), 1.0, strength)
	VfxHelper.dust_puff(_vfx_parent(), _feet_pos(), -1.0, strength)

func _on_dash_started() -> void:
	VfxHelper.dust_puff(_vfx_parent(), _feet_pos(), _dash_direction, 1.15)
	AudioManager.play_sfx("dash", 0.05)

func _on_roll_started() -> void:
	VfxHelper.dust_puff(_vfx_parent(), _feet_pos(), _roll_direction, 0.8)
	AudioManager.play_sfx("roll", 0.05)
