class_name CinderStalker
extends EnemyBase

## Agile skirmisher: circles at mid range, coils in a pink telegraph, then
## leaps for a contact-damage pounce and recovers briefly if it misses.

enum State { IDLE, STALK, TELEGRAPH, POUNCE, RECOVER, STAGGER, DEAD }

@export_group("Stalker")
@export var move_speed := 240.0
@export var preferred_range := 230.0
@export var attack_trigger_range := 340.0
@export var detection_range := 560.0
@export var lose_range := 780.0
@export var detection_height := 200.0
@export var start_facing := -1.0

@export_group("Pounce")
@export var telegraph_time := 0.32
@export var pounce_speed := 640.0
@export var pounce_time := 0.24
@export var pounce_lift := -230.0
@export var recover_time := 0.55
@export var stagger_time := 0.24
@export var telegraph_tint := Color(1.0, 0.45, 0.75)

var _state := State.IDLE
var _state_timer := 0.0
var _facing := -1.0
var _pounce_dir := -1.0
var _player: Player

func _ready() -> void:
	super._ready()
	_facing = signf(start_facing) if not is_zero_approx(start_facing) else -1.0
	_set_contact_active(false)
	_sync_facing()
	_enter_idle()

func _physics_process(delta: float) -> void:
	if _dead:
		_tick_respawn(delta)
		return
	_tick_flash(delta)
	_player = get_tree().get_first_node_in_group("player") as Player
	match _state:
		State.IDLE:
			_tick_idle(delta)
		State.STALK:
			_tick_stalk(delta)
		State.TELEGRAPH:
			_tick_telegraph(delta)
		State.POUNCE:
			_tick_pounce(delta)
		State.RECOVER:
			_tick_recover(delta)
		State.STAGGER:
			_tick_stagger(delta)
		State.DEAD:
			pass

func take_damage(amount: int, knockback_x: float, is_heavy := false) -> bool:
	var applied := super.take_damage(amount, knockback_x, is_heavy)
	if applied and not _dead:
		_enter_stagger(is_heavy)
	return applied

func _die() -> void:
	_state = State.DEAD
	_set_contact_active(false)
	_reset_pose()
	super._die()

func _respawn() -> void:
	super._respawn()
	_enter_idle()

func _enter_idle() -> void:
	_state = State.IDLE
	_state_timer = 0.0
	_set_contact_active(false)
	_reset_pose()

func _tick_idle(delta: float) -> void:
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	if _can_see_player():
		_enter_stalk()

func _enter_stalk() -> void:
	_state = State.STALK
	_set_contact_active(false)
	_reset_pose()

func _tick_stalk(delta: float) -> void:
	if not _has_valid_player():
		_enter_idle()
		return
	var dx := _player.global_position.x - global_position.x
	var dy := _player.global_position.y - global_position.y
	var dist := absf(dx)
	if dist > lose_range or absf(dy) > detection_height * 1.6:
		_enter_idle()
		return
	if absf(dx) > 1.0:
		_facing = signf(dx)
		_sync_facing()
	if absf(dy) <= detection_height * 0.7 and dist <= attack_trigger_range:
		_enter_telegraph()
		return
	var move_dir := 0.0
	if dist > preferred_range:
		move_dir = _facing
	elif dist < preferred_range * 0.55:
		move_dir = -_facing
	if not is_zero_approx(move_dir) and not _probe_blocked(move_dir):
		velocity.x = move_dir * move_speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	_apply_gravity(delta)
	move_and_slide()

func _enter_telegraph() -> void:
	_state = State.TELEGRAPH
	_state_timer = telegraph_time
	velocity.x = 0.0
	_set_contact_active(false)
	if _visual != null:
		_visual.set_tint(telegraph_tint)
		_visual.set_pose(Vector2(1.18, 0.78), Vector2(0.0, 8.0))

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
		_enter_pounce()

func _enter_pounce() -> void:
	_state = State.POUNCE
	_state_timer = pounce_time
	_pounce_dir = _facing
	velocity = Vector2(_pounce_dir * pounce_speed, pounce_lift)
	_set_contact_active(contact_damage > 0)
	if _visual != null:
		_visual.set_tint(Color.WHITE)
		_visual.set_pose(Vector2(1.24, 0.82), Vector2.ZERO)

func _tick_pounce(delta: float) -> void:
	_state_timer = maxf(_state_timer - delta, 0.0)
	_apply_gravity(delta)
	velocity.x = _pounce_dir * pounce_speed
	move_and_slide()
	_tick_contact_damage()
	if _state_timer <= 0.0 or is_on_wall():
		_enter_recover()

func _enter_recover() -> void:
	_state = State.RECOVER
	_state_timer = recover_time
	_set_contact_active(false)
	_reset_pose()

func _tick_recover(delta: float) -> void:
	_state_timer = maxf(_state_timer - delta, 0.0)
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	if _state_timer <= 0.0:
		if _can_see_player():
			_enter_stalk()
		else:
			_enter_idle()

func _enter_stagger(is_heavy := false) -> void:
	_state = State.STAGGER
	_state_timer = stagger_time * (1.7 if is_heavy else 1.0)
	_set_contact_active(false)
	_reset_pose()

func _tick_stagger(delta: float) -> void:
	_state_timer = maxf(_state_timer - delta, 0.0)
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	if _state_timer <= 0.0:
		if _can_see_player():
			_enter_stalk()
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
