class_name PatrolEnemy
extends EnemyBase

## Patrolling melee enemy: IDLE -> PATROL -> CHASE -> TELEGRAPH -> ATTACK ->
## RECOVER, with STAGGER on hit and DEAD on lethal damage. Patrol/chase probes
## walls and ledges against world layer 1 before moving.

enum State { IDLE, PATROL, CHASE, TELEGRAPH, ATTACK, RECOVER, STAGGER, DEAD }
enum AttackType { FRONT, ANTI_JUMP }

@export_group("Patrol")
@export var patrol_speed := 110.0
@export var patrol_radius := 260.0
@export var idle_time := 0.6
@export var start_facing := 1.0

@export_group("Perception & Chase")
@export var chase_speed := 210.0
@export var detection_range := 460.0
@export var lose_range := 620.0
@export var detection_height := 210.0
@export var attack_range := 78.0
@export var attack_vertical_range := 142.5

@export_group("Attack & Stagger")
@export var telegraph_time := 0.38
@export var attack_active_time := 0.16
@export var recover_time := 0.45
@export var attack_damage := 2
@export var attack_knockback := 520.0
@export var attack_lift := -260.0
@export var lunge_speed := 160.0
@export var stagger_time := 0.22
@export var telegraph_tint := Color(1.0, 0.55, 0.3)

@export_group("Anti-Jump Arc")
@export var anti_jump_telegraph_time := 0.35
@export var anti_jump_active_time := 0.24
@export var anti_jump_range := 112.5
@export var anti_jump_max_height := 210.0
@export var anti_jump_below_tolerance := 24.0
@export var arc_radius := 66.0
@export var arc_pivot := Vector2(0.0, -13.5)
@export var arc_span_degrees := 40.0
@export var arc_thickness := 13.5
@export var arc_points := 7

@onready var _attack_hitbox: Area2D = $AttackHitbox
@onready var _attack_shape: CollisionShape2D = $AttackHitbox/CollisionShape2D
@onready var _attack_visual: Node2D = $AttackHitbox/Visual
@onready var _arc_hitbox: Area2D = $ArcHitbox
@onready var _arc_visual: Line2D = $ArcVisual

var _state := State.IDLE
var _state_timer := 0.0
var _facing := 1.0
var _patrol_dir := 1.0
var _hit_bodies: Array[Node2D] = []
var _player: Player
var _attack_type := AttackType.FRONT
var _active_duration := 0.0
var _arc_shapes: Array[CollisionShape2D] = []

func _ready() -> void:
	super._ready()
	_facing = signf(start_facing) if not is_zero_approx(start_facing) else 1.0
	_patrol_dir = _facing
	_attack_visual.visible = false
	_arc_visual.visible = false
	_arc_visual.width = arc_thickness
	for i in maxi(arc_points, 2):
		var arc_shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = arc_thickness * 0.5
		arc_shape.shape = circle
		arc_shape.disabled = true
		_arc_hitbox.add_child(arc_shape)
		_arc_shapes.append(arc_shape)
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
		State.PATROL:
			_tick_patrol(delta)
		State.CHASE:
			_tick_chase(delta)
		State.TELEGRAPH:
			_tick_telegraph(delta)
		State.ATTACK:
			_tick_attack(delta)
		State.RECOVER:
			_tick_recover(delta)
		State.STAGGER:
			_tick_stagger(delta)
		State.DEAD:
			pass

func _allows_knockback(_is_heavy: bool) -> bool:
	return true

func take_damage(amount: int, knockback_x: float, is_heavy := false) -> bool:
	var applied := super.take_damage(amount, knockback_x, is_heavy)
	if applied and not _dead:
		_enter_stagger(is_heavy)
	return applied

func _die() -> void:
	_state = State.DEAD
	_reset_pose()
	_disable_attack()
	super._die()

func _respawn() -> void:
	super._respawn()
	_enter_idle()

# --- States -------------------------------------------------------------------

func _enter_idle() -> void:
	_state = State.IDLE
	_state_timer = idle_time
	velocity.x = 0.0
	_reset_pose()
	_disable_attack()

func _tick_idle(delta: float) -> void:
	_state_timer = maxf(_state_timer - delta, 0.0)
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	if _can_see_player():
		_enter_chase()
	elif _state_timer <= 0.0:
		_enter_patrol()

func _enter_patrol() -> void:
	_state = State.PATROL
	_reset_pose()

func _tick_patrol(delta: float) -> void:
	if _can_see_player():
		_enter_chase()
		return
	var offset_x := global_position.x - _spawn_position.x
	if (offset_x >= patrol_radius and _patrol_dir > 0.0) or (offset_x <= -patrol_radius and _patrol_dir < 0.0):
		_patrol_dir = -_patrol_dir
	if _is_path_blocked(_patrol_dir):
		_patrol_dir = -_patrol_dir
		if _is_path_blocked(_patrol_dir):
			_enter_idle()
			return
	_facing = _patrol_dir
	_sync_facing()
	_apply_gravity(delta)
	velocity.x = _patrol_dir * patrol_speed
	move_and_slide()
	if is_on_wall():
		_patrol_dir = -_patrol_dir

func _enter_chase() -> void:
	_state = State.CHASE
	_reset_pose()

func _tick_chase(delta: float) -> void:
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
	if _should_use_anti_jump():
		_enter_telegraph(AttackType.ANTI_JUMP)
		return
	if dist <= attack_range and absf(dy) <= attack_vertical_range:
		_enter_telegraph(AttackType.FRONT)
		return
	var dir := _facing
	if _is_path_blocked(dir):
		velocity.x = 0.0
		_apply_gravity(delta)
		move_and_slide()
		return
	_apply_gravity(delta)
	velocity.x = dir * chase_speed
	move_and_slide()

func _enter_telegraph(attack_type := AttackType.FRONT) -> void:
	_state = State.TELEGRAPH
	_attack_type = attack_type
	_state_timer = anti_jump_telegraph_time if attack_type == AttackType.ANTI_JUMP else telegraph_time
	velocity.x = 0.0
	_disable_attack()
	if _visual != null:
		_visual.set_tint(telegraph_tint)
		_visual.set_pose(Vector2(1.12, 0.86), Vector2(0.0, 6.0))
	if attack_type == AttackType.ANTI_JUMP:
		_update_anti_jump_arc(0.0, 0.45)

func _tick_telegraph(delta: float) -> void:
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	if not _has_valid_player():
		_enter_idle()
		return
	var dx := _player.global_position.x - global_position.x
	if absf(dx) > 1.0:
		_facing = signf(dx)
		_sync_facing()
	if _attack_type == AttackType.ANTI_JUMP:
		_update_anti_jump_arc(0.0, 0.45)
	_state_timer -= delta
	if _state_timer <= 0.0:
		_enter_attack()

func _enter_attack() -> void:
	_state = State.ATTACK
	_hit_bodies.clear()
	if _visual != null:
		_visual.set_tint(Color.WHITE)
		_visual.set_pose()
	if _attack_type == AttackType.ANTI_JUMP:
		_active_duration = anti_jump_active_time
		_state_timer = _active_duration
		_update_anti_jump_arc(0.0, 1.0)
		for arc_shape in _arc_shapes:
			arc_shape.set_deferred("disabled", false)
		_arc_hitbox.set_deferred("monitoring", true)
	else:
		_active_duration = attack_active_time
		_state_timer = _active_duration
		var reach := 30.0 * _facing
		_attack_shape.position.x = reach
		_attack_visual.position.x = reach
		_attack_visual.visible = true
		_attack_shape.set_deferred("disabled", false)
		_attack_hitbox.set_deferred("monitoring", true)

func _tick_attack(delta: float) -> void:
	_apply_gravity(delta)
	_state_timer -= delta
	if _attack_type == AttackType.ANTI_JUMP:
		velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
		var progress := clampf(1.0 - _state_timer / maxf(_active_duration, 0.001), 0.0, 1.0)
		_update_anti_jump_arc(progress, 1.0)
	else:
		velocity.x = _facing * lunge_speed
	move_and_slide()
	var active_hitbox := _arc_hitbox if _attack_type == AttackType.ANTI_JUMP else _attack_hitbox
	if active_hitbox.monitoring:
		for body in active_hitbox.get_overlapping_bodies():
			if body == null or not is_instance_valid(body) or body in _hit_bodies:
				continue
			if not body.has_method("take_damage"):
				continue
			_hit_bodies.append(body as Node2D)
			body.call("take_damage", attack_damage, Vector2(_facing * attack_knockback, attack_lift))
	if _state_timer <= 0.0:
		_enter_recover()

func _enter_recover() -> void:
	_state = State.RECOVER
	_state_timer = recover_time
	_disable_attack()

func _tick_recover(delta: float) -> void:
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	_state_timer -= delta
	if _state_timer <= 0.0:
		if _can_see_player():
			_enter_chase()
		else:
			_enter_idle()

func _enter_stagger(is_heavy := false) -> void:
	_state = State.STAGGER
	_state_timer = stagger_time * (1.8 if is_heavy else 1.0)
	_reset_pose()
	_disable_attack()

func _tick_stagger(delta: float) -> void:
	_state_timer = maxf(_state_timer - delta, 0.0)
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	if _state_timer <= 0.0:
		_enter_idle()

# --- Helpers ------------------------------------------------------------------

func _has_valid_player() -> bool:
	return _player != null and is_instance_valid(_player) and _player.is_alive()

func _should_use_anti_jump() -> bool:
	if not _has_valid_player() or _player.is_on_floor():
		return false
	var dx := _player.global_position.x - global_position.x
	var dy := _player.global_position.y - global_position.y
	if absf(dx) > anti_jump_range:
		return false
	return dy <= anti_jump_below_tolerance and dy >= -anti_jump_max_height

func _update_anti_jump_arc(progress: float, alpha: float) -> void:
	var start_angle := 0.0 if _facing > 0.0 else PI
	var end_angle := -PI * 0.5 if _facing > 0.0 else PI * 1.5
	var sweep_sign := signf(end_angle - start_angle)
	var center_angle := lerpf(start_angle, end_angle, clampf(progress, 0.0, 1.0))
	var half_span := deg_to_rad(arc_span_degrees) * 0.5
	var points := PackedVector2Array()
	var count := maxi(arc_points, 2)
	for i in count:
		var t := float(i) / float(count - 1)
		var a := center_angle + lerpf(-half_span, half_span, t) * sweep_sign
		points.append(arc_pivot + Vector2(cos(a), sin(a)) * arc_radius)
	_arc_visual.points = points
	_arc_visual.modulate = Color(1.0, 1.0, 1.0, alpha)
	_arc_visual.visible = true
	for i in _arc_shapes.size():
		_arc_shapes[i].position = points[clampi(i, 0, points.size() - 1)]

func _can_see_player() -> bool:
	if not _has_valid_player():
		return false
	var dx := _player.global_position.x - global_position.x
	var dy := _player.global_position.y - global_position.y
	return absf(dx) <= detection_range and absf(dy) <= detection_height

func _is_path_blocked(dir: float) -> bool:
	if is_zero_approx(dir):
		return true
	var space := get_world_2d().direct_space_state
	var exclude: Array[RID] = [get_rid()]
	# Probe below head height so floating one-way platforms overhead are not treated as walls.
	var wall_from := global_position + Vector2(0.0, 4.0)
	var wall_to := wall_from + Vector2(dir * 38.0, 0.0)
	var wall_query := PhysicsRayQueryParameters2D.create(wall_from, wall_to, 1)
	wall_query.exclude = exclude
	if not space.intersect_ray(wall_query).is_empty():
		return true
	if not is_on_floor():
		return false
	var ledge_from := global_position + Vector2(dir * 34.0, 20.0)
	var ledge_to := ledge_from + Vector2(0.0, 52.0)
	var ledge_query := PhysicsRayQueryParameters2D.create(ledge_from, ledge_to, 1)
	ledge_query.exclude = exclude
	return space.intersect_ray(ledge_query).is_empty()

func _sync_facing() -> void:
	if _visual != null:
		_visual.set_facing(_facing)

func _reset_pose() -> void:
	if _visual != null:
		_visual.set_tint(Color.WHITE)
		_visual.set_pose()

func _disable_attack() -> void:
	_hit_bodies.clear()
	_attack_shape.set_deferred("disabled", true)
	_attack_hitbox.set_deferred("monitoring", false)
	if _attack_visual != null:
		_attack_visual.visible = false
	for arc_shape in _arc_shapes:
		arc_shape.set_deferred("disabled", true)
	if _arc_hitbox != null:
		_arc_hitbox.set_deferred("monitoring", false)
	if _arc_visual != null:
		_arc_visual.visible = false
