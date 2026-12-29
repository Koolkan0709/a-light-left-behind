class_name EnemyProjectile
extends Area2D

## Slow, dodgeable enemy bolt. Lives on layer 5 (enemy_hitbox) with mask
## world+player. A timed player attack deflects it back as a heavy hit.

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

var _deflected := false
var _age := 0.0
var _visual: ColorRect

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
	global_position += direction * speed * delta
	if not _deflected and deflectable and _is_touching_attack():
		_deflect()

func _is_touching_attack() -> bool:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or not is_instance_valid(player) or not player.is_attack_active():
		return false
	var attack_rect := player.get_attack_rect_global().grow(10.0)
	var my_rect := Rect2(global_position - size * 0.5, size)
	return attack_rect.intersects(my_rect)

func _deflect() -> void:
	_deflected = true
	direction = -direction.normalized() if direction.length_squared() > 0.0001 else Vector2.RIGHT
	speed *= deflected_speed_multiplier
	collision_mask = 5  # world (bit 1) + enemy / crate (bit 3)
	collision_layer = 0
	if _visual != null:
		_visual.color = Color(1.0, 0.86, 0.35, 1.0)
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

func _vfx_parent() -> Node:
	var tree := get_tree()
	if tree != null and tree.current_scene != null:
		return tree.current_scene
	return get_parent()
