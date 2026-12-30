class_name PallidCantor
extends EnemyBase

## Mid-range zone controller: keeps its distance, telegraphs a pale-blue glow,
## then fires a slow volley of dodgeable bolts. Glass cannon; stationary while
## casting.

enum State { IDLE, REPOSITION, TELEGRAPH, CAST, RECOVER, STAGGER, DEAD }

@export_group("Cantor")
@export var move_speed := 140.0
@export var retreat_speed := 220.0
@export var preferred_range := 430.0
@export var retreat_range := 200.0
@export var attack_trigger_range := 600.0
@export var detection_range := 700.0
@export var lose_range := 860.0
@export var detection_height := 220.0
@export var start_facing := -1.0

@export_group("Volley")
@export var telegraph_time := 0.5
@export var volley_count := 2
@export var volley_interval := 0.16
@export var recover_time := 0.5
@export var stagger_time := 0.3
@export var projectile_speed := 340.0
@export var projectile_damage := 1
@export var projectile_lifetime := 3.0
@export var projectile_size := Vector2(20, 20)
@export var projectile_color := Color(0.55, 0.9, 1.0, 1.0)
@export var telegraph_tint := Color(0.55, 0.9, 1.0)

var _state := State.IDLE
var _state_timer := 0.0
var _shots_left := 0
var _shot_timer := 0.0
var _facing := -1.0
var _player: Player

func _ready() -> void:
	super._ready()
	_facing = signf(start_facing) if not is_zero_approx(start_facing) else -1.0
	_sync_facing()
	_enter_idle()

func _physics_process(delta: float) -> void:
	if _dead:
		_tick_respawn(delta)
		return
	_tick_flash(delta)
	_tick_contact_damage()
	_player = get_tree().get_first_node_in_group("player") as Player
	match _state:
		State.IDLE:
			_tick_idle(delta)
		State.REPOSITION:
			_tick_reposition(delta)
		State.TELEGRAPH:
			_tick_telegraph(delta)
		State.CAST:
			_tick_cast(delta)
		State.RECOVER:
			_tick_recover(delta)
		State.STAGGER:
			_tick_stagger(delta)
		State.DEAD:
			pass

func take_damage(amount: int, knockback_x: float, is_heavy := false) -> bool:
	var applied := super.take_damage(amount, knockback_x, is_heavy)
	if applied and not _dead and is_heavy:
		_enter_stagger(true)
	return applied

func _die() -> void:
	_state = State.DEAD
	_reset_pose()
	super._die()

func _respawn() -> void:
	super._respawn()
	_enter_idle()

func _enter_idle() -> void:
	_state = State.IDLE
	_state_timer = 0.0
	_reset_pose()

func _tick_idle(delta: float) -> void:
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	if _can_see_player():
		_enter_reposition()

func _enter_reposition() -> void:
	_state = State.REPOSITION
	_reset_pose()

func _tick_reposition(delta: float) -> void:
	if not _has_valid_player():
		_enter_idle()
		return
	var dx := _player.global_position.x - global_position.x
	var dy := _player.global_position.y - global_position.y
	var dist := absf(dx)
	if dist > lose_range or absf(dy) > detection_height * 1.5:
		_enter_idle()
		return
	if dist > 1.0:
		_facing = signf(dx)
		_sync_facing()
	var cornered := _probe_blocked(-_facing)
	if dist < retreat_range and not cornered:
		velocity.x = -_facing * retreat_speed
	elif dist > preferred_range and not _probe_blocked(_facing):
		velocity.x = _facing * move_speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	_apply_gravity(delta)
	move_and_slide()
	if absf(dy) <= detection_height * 0.75 and dist <= attack_trigger_range and (dist >= retreat_range * 0.9 or cornered):
		_enter_telegraph()

func _enter_telegraph() -> void:
	_state = State.TELEGRAPH
	_state_timer = telegraph_time
	velocity.x = 0.0
	if _visual != null:
		_visual.set_tint(telegraph_tint)
		_visual.set_pose(Vector2(0.9, 1.1), Vector2(0.0, -4.0))

func _tick_telegraph(delta: float) -> void:
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	if _has_valid_player():
		var dx := _player.global_position.x - global_position.x
		if absf(dx) > 1.0:
			_facing = signf(dx)
			_sync_facing()
	_state_timer -= delta
	if _state_timer <= 0.0:
		_enter_cast()

func _enter_cast() -> void:
	_state = State.CAST
	_shots_left = maxi(volley_count, 1)
	_shot_timer = 0.0
	if _visual != null:
		_visual.set_tint(projectile_color)
		_visual.set_pose(Vector2(1.06, 0.96), Vector2.ZERO)

func _tick_cast(delta: float) -> void:
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	_shot_timer -= delta
	if _shots_left > 0 and _shot_timer <= 0.0:
		_fire_bolt()
		_shots_left -= 1
		_shot_timer = volley_interval
		if _shots_left <= 0:
			_enter_recover()

func _fire_bolt() -> void:
	var muzzle := global_position + Vector2(_facing * 30.0, -12.0)
	var aim := Vector2(_facing, 0.0)
	if _has_valid_player():
		aim = muzzle.direction_to(_player.global_position)
		if aim.length_squared() < 0.001:
			aim = Vector2(_facing, 0.0)
	var parent := _vfx_parent()
	if parent == null:
		return
	var bolt := EnemyProjectile.new()
	bolt.speed = projectile_speed
	bolt.damage = projectile_damage
	bolt.lifetime = projectile_lifetime
	bolt.direction = aim.normalized()
	bolt.color = projectile_color
	bolt.size = projectile_size
	parent.add_child(bolt)
	bolt.global_position = muzzle
	bolt.reset_physics_interpolation()
	if _visual != null:
		_visual.set_pose(Vector2(1.12, 0.9), Vector2(-_facing * 3.0, 0.0))

func _enter_recover() -> void:
	_state = State.RECOVER
	_state_timer = recover_time
	_reset_pose()

func _tick_recover(delta: float) -> void:
	_state_timer = maxf(_state_timer - delta, 0.0)
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	if _state_timer <= 0.0:
		if _can_see_player():
			_enter_reposition()
		else:
			_enter_idle()

func _enter_stagger(is_heavy := false) -> void:
	_state = State.STAGGER
	_state_timer = stagger_time * (1.7 if is_heavy else 1.0)
	_shots_left = 0
	_reset_pose()

func _tick_stagger(delta: float) -> void:
	_state_timer = maxf(_state_timer - delta, 0.0)
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	if _state_timer <= 0.0:
		if _can_see_player():
			_enter_reposition()
		else:
			_enter_idle()

func _has_valid_player() -> bool:
	return _player != null and is_instance_valid(_player) and _player.is_alive()

func _can_see_player() -> bool:
	if not _has_valid_player():
		return false
	var dx := _player.global_position.x - global_position.x
	var dy := _player.global_position.y - global_position.y
	return absf(dx) <= detection_range and absf(dy) <= detection_height

func _sync_facing() -> void:
	if _visual != null:
		_visual.set_facing(_facing)

func _reset_pose() -> void:
	if _visual != null:
		_visual.set_tint(Color.WHITE)
		_visual.set_pose()
