class_name IronPenitent
extends EnemyBase

## Armored slammer. Front guard chips non-heavy hits to guard_chip_damage and
## ignores stagger; a front heavy hit breaks the guard for a long punish
## window; any hit from behind deals full damage. Never knocked back or staggered.

enum State { IDLE, ADVANCE, TELEGRAPH, SLAM, RECOVER, GUARD_BROKEN, STAGGER, DEAD }

@export_group("Penitent")
@export var move_speed := 95.0
@export var detection_range := 520.0
@export var lose_range := 680.0
@export var detection_height := 170.0
@export var attack_range := 138.0
@export var start_facing := -1.0

@export_group("Guard")
@export var guard_chip_damage := 1
@export var guard_break_duration := 2.2
@export var stagger_time := 0.3

@export_group("Slam")
@export var telegraph_time := 0.6
@export var slam_active_time := 0.18
@export var recover_time := 0.8
@export var slam_damage := 2
@export var slam_knockback := 720.0
@export var slam_lift := -340.0
@export var slam_lunge := 120.0
@export var slam_reach := 78.0
@export var slam_size := Vector2(96, 76)
const BODY_HALF_HEIGHT := 104.0
@export var telegraph_tint := Color(1.0, 0.6, 0.3)

@onready var _attack_hitbox: Area2D = $AttackHitbox
@onready var _attack_shape: CollisionShape2D = $AttackHitbox/CollisionShape2D
@onready var _attack_visual: Node2D = $AttackHitbox/Visual
@onready var _guard_plate: ColorRect = get_node_or_null("Visual/GuardPlate") as ColorRect

var _state := State.IDLE
var _state_timer := 0.0
var _facing := -1.0
var _hit_bodies: Array[Node2D] = []
var _player: Player

func _ready() -> void:
	super._ready()
	_facing = signf(start_facing) if not is_zero_approx(start_facing) else -1.0
	if _attack_shape.shape != null:
		_attack_shape.shape = _attack_shape.shape.duplicate()
	_sync_facing()
	_disable_attack()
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
		State.ADVANCE:
			_tick_advance(delta)
		State.TELEGRAPH:
			_tick_telegraph(delta)
		State.SLAM:
			_tick_slam(delta)
		State.RECOVER:
			_tick_recover(delta)
		State.GUARD_BROKEN:
			_tick_guard_broken(delta)
		State.STAGGER:
			_tick_stagger(delta)
		State.DEAD:
			pass

func _allows_knockback(_is_heavy: bool) -> bool:
	return false

func take_damage(amount: int, knockback_x: float, is_heavy := false) -> bool:
	if _dead or amount <= 0:
		return false
	if _state == State.GUARD_BROKEN:
		return super.take_damage(amount, knockback_x, is_heavy)
	var is_rear := knockback_x * _facing > 0.0
	if not is_rear:
		if is_heavy:
			var heavy_hit := super.take_damage(amount, knockback_x, true)
			if heavy_hit and not _dead:
				_enter_guard_broken()
			return heavy_hit
		return super.take_damage(mini(amount, guard_chip_damage), knockback_x, false)
	return super.take_damage(amount, knockback_x, is_heavy)

func _die() -> void:
	_state = State.DEAD
	_reset_pose()
	_disable_attack()
	super._die()

func _respawn() -> void:
	super._respawn()
	if _guard_plate != null:
		_guard_plate.visible = true
	_enter_idle()

func _enter_idle() -> void:
	_state = State.IDLE
	_state_timer = 0.0
	_disable_attack()
	_reset_pose()

func _tick_idle(delta: float) -> void:
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	if _can_see_player():
		_enter_advance()

func _enter_advance() -> void:
	_state = State.ADVANCE
	_reset_pose()

func _tick_advance(delta: float) -> void:
	if not _has_valid_player():
		_enter_idle()
		return
	var dx := _player.global_position.x - global_position.x
	var dy := _player.global_position.y - global_position.y
	var dist := absf(dx)
	if dist > lose_range or absf(dy) > detection_height * 1.5:
		_enter_idle()
		return
	if absf(dx) > 1.0:
		_facing = signf(dx)
		_sync_facing()
	if dist <= attack_range and absf(dy) <= 90.0:
		_enter_telegraph()
		return
	if not _probe_blocked(_facing):
		velocity.x = _facing * move_speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	_apply_gravity(delta)
	move_and_slide()

func _enter_telegraph() -> void:
	_state = State.TELEGRAPH
	_state_timer = telegraph_time
	velocity.x = 0.0
	_disable_attack()
	if _visual != null:
		_visual.set_tint(telegraph_tint)
		_visual.set_pose(Vector2(0.9, 1.12), Vector2(0.0, -6.0))

func _tick_telegraph(delta: float) -> void:
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	_state_timer -= delta
	if _state_timer <= 0.0:
		_enter_slam()

func _enter_slam() -> void:
	_state = State.SLAM
	_state_timer = slam_active_time
	_hit_bodies.clear()
	velocity.x = _facing * slam_lunge
	if _visual != null:
		_visual.set_tint(Color.WHITE)
		_visual.set_pose(Vector2(1.12, 0.9), Vector2(0.0, 4.0))
	_apply_slam_geometry()
	_attack_visual.visible = true
	_attack_shape.set_deferred("disabled", false)
	_attack_hitbox.set_deferred("monitoring", true)

func _apply_slam_geometry() -> void:
	var rect := _attack_shape.shape as RectangleShape2D
	if rect != null:
		rect.size = slam_size
	var slam_offset := Vector2(_facing * slam_reach, BODY_HALF_HEIGHT - slam_size.y * 0.5)
	_attack_shape.position = slam_offset
	_attack_visual.position = slam_offset

func _tick_slam(delta: float) -> void:
	_state_timer = maxf(_state_timer - delta, 0.0)
	_apply_gravity(delta)
	velocity.x = _facing * slam_lunge
	move_and_slide()
	if _attack_hitbox.monitoring:
		for body in _attack_hitbox.get_overlapping_bodies():
			if body == null or not is_instance_valid(body) or body in _hit_bodies:
				continue
			if not body.has_method("take_damage"):
				continue
			_hit_bodies.append(body as Node2D)
			body.call("take_damage", slam_damage, Vector2(_facing * slam_knockback, slam_lift))
			VfxHelper.dust_puff(_vfx_parent(), global_position + Vector2(_facing * slam_reach, 40.0), 0.0, 1.2)
	if _state_timer <= 0.0:
		_enter_recover()

func _enter_recover() -> void:
	_state = State.RECOVER
	_state_timer = recover_time
	_disable_attack()
	if _visual != null:
		_visual.set_tint(Color(0.82, 0.84, 0.9))
		_visual.set_pose(Vector2(1.06, 0.9), Vector2(0.0, 6.0))

func _tick_recover(delta: float) -> void:
	_state_timer = maxf(_state_timer - delta, 0.0)
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	if _state_timer <= 0.0:
		if _can_see_player():
			_enter_advance()
		else:
			_enter_idle()

func _enter_guard_broken() -> void:
	_state = State.GUARD_BROKEN
	_state_timer = guard_break_duration
	AudioManager.play_sfx("guard_break")
	_disable_attack()
	if _guard_plate != null:
		_guard_plate.visible = false
	if _visual != null:
		_visual.set_tint(Color(0.72, 0.78, 0.9))
		_visual.set_pose(Vector2(1.05, 0.88), Vector2(0.0, 8.0))

func _tick_guard_broken(delta: float) -> void:
	_state_timer = maxf(_state_timer - delta, 0.0)
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	if _state_timer <= 0.0:
		if _guard_plate != null:
			_guard_plate.visible = true
		if _can_see_player():
			_enter_advance()
		else:
			_enter_idle()

func _enter_stagger(is_heavy := false) -> void:
	_state = State.STAGGER
	_state_timer = stagger_time * (1.7 if is_heavy else 1.0)
	_disable_attack()
	_reset_pose()

func _tick_stagger(delta: float) -> void:
	_state_timer = maxf(_state_timer - delta, 0.0)
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	if _state_timer <= 0.0:
		if _can_see_player():
			_enter_advance()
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

func _disable_attack() -> void:
	_hit_bodies.clear()
	if _attack_shape != null:
		_attack_shape.set_deferred("disabled", true)
	if _attack_hitbox != null:
		_attack_hitbox.set_deferred("monitoring", false)
	if _attack_visual != null:
		_attack_visual.visible = false
