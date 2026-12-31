class_name EnemyProjectile
extends Area2D

## Slow, dodgeable enemy bolt. Lives on layer 5 (enemy_hitbox) with mask
## world+player. A timed player attack deflects it back as a heavy hit.
## Optional extras (all off by default): gentle homing, a round visual and a
## deflect target so a returned bolt flies back to whoever cast it.

@export var speed := 340.0
@export var damage := 1
@export var lifetime := 3.0
@export var direction := Vector2.LEFT
@export var color := Color(0.55, 0.9, 1.0, 1.0)
@export var size := Vector2(20, 20)
@export var arc_gravity := 0.0
@export var deflectable := true
@export var deflected_damage := 2
@export var deflected_speed_multiplier := 1.35
@export var knockback := 300.0
@export var knockback_lift := -160.0
## Radians per second the bolt may turn toward the player (0 = flies straight).
@export var homing_turn_rate := 0.0
## Seconds after spawn during which the bolt homes.
@export var homing_time := 0.0
## Draw a round orb with a halo instead of the square placeholder.
@export var round_visual := false

## When set, a deflected bolt flies back at this node instead of just reversing.
var deflect_target: Node2D

var _deflected := false
var _age := 0.0
var _visual: ColorRect
var _orb: Polygon2D
var _halo: Polygon2D

func _ready() -> void:
	add_to_group("enemy_projectiles")
	collision_layer = 16
	collision_mask = 3
	monitoring = true
	monitorable = true
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	add_child(shape)
	if round_visual:
		var radius := maxf(size.x, size.y) * 0.5
		_halo = Polygon2D.new()
		_halo.polygon = _circle_points(radius * 1.75, 18)
		_halo.color = Color(color.r, color.g, color.b, 0.22)
		add_child(_halo)
		_orb = Polygon2D.new()
		_orb.polygon = _circle_points(radius, 18)
		_orb.color = color
		add_child(_orb)
		var core := Polygon2D.new()
		core.polygon = _circle_points(radius * 0.45, 12)
		core.color = Color(0.06, 0.03, 0.1, 0.9)
		_orb.add_child(core)
	else:
		_visual = ColorRect.new()
		_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_visual.position = -size * 0.5
		_visual.size = size
		_visual.color = color
		add_child(_visual)
	body_entered.connect(_on_body_entered)
	if direction.length_squared() > 0.0001:
		direction = direction.normalized()

func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= lifetime:
		queue_free()
		return
	if arc_gravity != 0.0 and direction.length_squared() > 0.0001:
		direction = (direction + Vector2(0.0, arc_gravity * delta)).normalized()
	if not _deflected and homing_turn_rate > 0.0 and _age < homing_time:
		_steer_toward_player(delta)
	global_position += direction * speed * delta
	if _halo != null:
		var pulse := 1.0 + 0.12 * sin(_age * 9.0)
		_halo.scale = Vector2(pulse, pulse)
	if not _deflected and deflectable and _is_touching_attack():
		_deflect()

func is_deflected() -> bool:
	return _deflected

func _steer_toward_player(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or not is_instance_valid(player) or direction.length_squared() < 0.0001:
		return
	var to_player := player.global_position - global_position
	if to_player.length_squared() < 1.0:
		return
	var max_turn := homing_turn_rate * delta
	var turn := clampf(direction.angle_to(to_player), -max_turn, max_turn)
	direction = direction.rotated(turn).normalized()

func _is_touching_attack() -> bool:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or not is_instance_valid(player) or not player.is_attack_active():
		return false
	var attack_rect := player.get_attack_rect_global().grow(10.0)
	var my_rect := Rect2(global_position - size * 0.5, size)
	return attack_rect.intersects(my_rect)

func _deflect() -> void:
	_deflected = true
	var back := -direction.normalized() if direction.length_squared() > 0.0001 else Vector2.RIGHT
	if deflect_target != null and is_instance_valid(deflect_target):
		var to_target := deflect_target.global_position - global_position
		if to_target.length_squared() > 1.0:
			back = to_target.normalized()
	direction = back
	speed *= deflected_speed_multiplier
	collision_mask = 5  # world (bit 1) + enemy / crate (bit 3)
	collision_layer = 0
	var hot := Color(1.0, 0.86, 0.35, 1.0)
	if _visual != null:
		_visual.color = hot
	if _orb != null:
		_orb.color = hot
	if _halo != null:
		_halo.color = Color(hot.r, hot.g, hot.b, 0.28)
	AudioManager.play_sfx("deflect", 0.06)
	VfxHelper.hit_spark(_vfx_parent(), global_position, Color(1.0, 0.88, 0.4, 1.0), false)

func _on_body_entered(body: Node2D) -> void:
	if body == null or not is_instance_valid(body):
		return
	if _deflected:
		if body.has_method("take_damage"):
			body.call("take_damage", deflected_damage, signf(direction.x) * 460.0, true)
			VfxHelper.hit_spark(_vfx_parent(), global_position, Color(1.0, 0.85, 0.4, 1.0), true)
		queue_free()
		return
	if body.is_in_group("player"):
		if body.has_method("take_damage"):
			body.call("take_damage", damage, Vector2(signf(direction.x) * knockback, knockback_lift))
		VfxHelper.hit_spark(_vfx_parent(), global_position, color, false)
		queue_free()
		return
	if body is StaticBody2D or body is AnimatableBody2D or body is TileMapLayer:
		VfxHelper.dust_puff(_vfx_parent(), global_position, 0.0, 0.5, color)
		queue_free()

static func _circle_points(radius: float, segments: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in segments:
		var a := TAU * float(i) / float(segments)
		pts.append(Vector2(cos(a), sin(a)) * radius)
	return pts

func _vfx_parent() -> Node:
	var tree := get_tree()
	if tree != null and tree.current_scene != null:
		return tree.current_scene
	return get_parent()
