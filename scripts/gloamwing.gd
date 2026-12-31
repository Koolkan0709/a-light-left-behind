class_name Gloamwing
extends EnemyBase

## Flying cliff pest: hovers at its perch, telegraphs with a bright flare and
## compressed pose, then swoops at the player. Contact hurts, only heavy hits
## stagger it, and down-attack pogo bounces off it. Stays dead until a shrine
## rest brings it back at its perch.

enum State { HOVER, TELEGRAPH, SWOOP, RECOVER, STAGGER, DEAD }

@export_group("Gloamwing")
@export var hover_radius := 26.0
@export var hover_speed := 1.8
@export var hover_delay := 0.55
@export var detect_range := 560.0
@export var return_speed := 220.0

@export_group("Swoop")
@export var telegraph_time := 0.5
@export var swoop_speed := 720.0
@export var swoop_time := 0.42
@export var recover_time := 0.85
@export var stagger_time := 0.55
@export var telegraph_tint := Color(1.0, 0.72, 0.3)
@export var swoop_tint := Color(1.0, 0.45, 0.35)

var _state := State.HOVER
var _state_timer := 0.0
var _hover_clock := 0.0
var _swoop_dir := Vector2.DOWN
var _player: Player

func _ready() -> void:
	super._ready()
	_hover_clock = 0.0
	_enter_hover()

func _physics_process(delta: float) -> void:
	if _dead:
		_tick_respawn(delta)
		return
	_tick_flash(delta)
	_tick_contact_damage()
	_player = get_tree().get_first_node_in_group("player") as Player
	match _state:
		State.HOVER:
			_tick_hover(delta)
		State.TELEGRAPH:
			_tick_telegraph(delta)
		State.SWOOP:
			_tick_swoop(delta)
		State.RECOVER:
			_tick_recover(delta)
		State.STAGGER:
			_tick_stagger(delta)
		State.DEAD:
			pass

func take_damage(amount: int, knockback_x: float, is_heavy := false) -> bool:
	var applied := super.take_damage(amount, knockback_x, is_heavy)
	if applied and not _dead and is_heavy:
		_enter_stagger()
	return applied

func _die() -> void:
	_state = State.DEAD
	_reset_pose()
	super._die()

func _respawn() -> void:
	super._respawn()
	_hover_clock = 0.0
	_enter_hover()

func _enter_hover() -> void:
	_state = State.HOVER
	_state_timer = hover_delay
	_reset_pose()

func _tick_hover(delta: float) -> void:
	_hover_clock += delta
	_state_timer = maxf(_state_timer - delta, 0.0)
	var target := _spawn_position + Vector2(0.0, sin(_hover_clock * hover_speed) * hover_radius)
	var to_target := target - global_position
	velocity = velocity.move_toward(to_target.limit_length(return_speed), return_speed * 4.0 * delta)
	move_and_slide()
	if _state_timer <= 0.0 and _has_valid_player():
		if global_position.distance_to(_player.global_position) <= detect_range:
			_enter_telegraph()

func _enter_telegraph() -> void:
	_state = State.TELEGRAPH
	_state_timer = telegraph_time
	velocity = Vector2.ZERO
	if _visual != null:
		_visual.set_tint(telegraph_tint)
		_visual.set_pose(Vector2(1.16, 0.82))

func _tick_telegraph(delta: float) -> void:
	_state_timer = maxf(_state_timer - delta, 0.0)
	velocity = Vector2.ZERO
	move_and_slide()
	if _has_valid_player():
		var to_player := _player.global_position - global_position
		if to_player.length() > 1.0:
			_swoop_dir = to_player.normalized()
			_sync_facing()
	if _state_timer <= 0.0:
		_enter_swoop()

func _enter_swoop() -> void:
	_state = State.SWOOP
	_state_timer = swoop_time
	velocity = _swoop_dir * swoop_speed
	if _visual != null:
		_visual.set_tint(swoop_tint)
		_visual.set_pose(Vector2(1.25, 0.75))

func _tick_swoop(delta: float) -> void:
	_state_timer = maxf(_state_timer - delta, 0.0)
	velocity = _swoop_dir * swoop_speed
	move_and_slide()
	if _state_timer <= 0.0 or is_on_wall() or is_on_floor() or is_on_ceiling():
		_enter_recover()

func _enter_recover() -> void:
	_state = State.RECOVER
	_state_timer = recover_time
	velocity = Vector2.ZERO
	_reset_pose()

func _tick_recover(delta: float) -> void:
	_state_timer = maxf(_state_timer - delta, 0.0)
	var to_home := _spawn_position - global_position
	velocity = to_home.limit_length(return_speed)
	move_and_slide()
	if _state_timer <= 0.0:
		_enter_hover()

func _enter_stagger() -> void:
	_state = State.STAGGER
	_state_timer = stagger_time
	velocity = Vector2(velocity.x, -180.0)
	if _visual != null:
		_visual.set_tint(Color(1.0, 0.9, 0.75))
		_visual.set_pose(Vector2(1.2, 0.72), Vector2(0.0, 6.0))

func _tick_stagger(delta: float) -> void:
	_state_timer = maxf(_state_timer - delta, 0.0)
	velocity = velocity.move_toward(Vector2.ZERO, knockback_friction * delta)
	move_and_slide()
	if _state_timer <= 0.0:
		_enter_hover()

func _has_valid_player() -> bool:
	return _player != null and is_instance_valid(_player) and _player.is_alive()

func _sync_facing() -> void:
	if _visual != null and absf(_swoop_dir.x) > 0.1:
		_visual.set_facing(signf(_swoop_dir.x))

func _reset_pose() -> void:
	if _visual != null:
		_visual.set_tint(Color.WHITE)
		_visual.set_pose()
