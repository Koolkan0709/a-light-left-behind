class_name PickupOrb
extends Area2D

## Small consumable orb (heal shard or stamina refill). Only consumed when the
## player can actually benefit, so full HP/stamina never wastes it.

@export var pickup_type := "heal"  # "heal" or "stamina"
@export var amount := 1
@export var color := Color(0.45, 0.95, 0.55, 1.0)
@export var lifetime := 0.0  # 0 = stays until collected or room unload

var _age := 0.0
var _collected := false
var _visual: ColorRect

func _ready() -> void:
	add_to_group("pickup_orbs")
	collision_layer = 0
	collision_mask = 2
	set_deferred("monitoring", true)
	set_deferred("monitorable", false)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(30, 30)
	shape.shape = rect
	add_child(shape)
	_visual = ColorRect.new()
	_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visual.position = Vector2(-9, -9)
	_visual.size = Vector2(18, 18)
	_visual.color = color
	add_child(_visual)
	body_entered.connect(_try_collect)

func _physics_process(delta: float) -> void:
	_age += delta
	if lifetime > 0.0 and _age >= lifetime:
		queue_free()
		return
	if _visual != null:
		_visual.position.y = -9.0 + sin(_age * 3.2) * 4.0
	for body in get_overlapping_bodies():
		_try_collect(body)

func _try_collect(body: Node2D) -> void:
	if _collected or body == null or not is_instance_valid(body) or not body.is_in_group("player"):
		return
	if body.has_method("is_alive") and not body.call("is_alive"):
		return
	match pickup_type:
		"heal":
			var hp_value: Variant = body.get("hp")
			var max_hp_value: Variant = body.get("max_hp")
			if hp_value == null or max_hp_value == null or int(hp_value) >= int(max_hp_value):
				return
			if body.has_method("heal"):
				body.call("heal", amount)
		"stamina":
			var st_value: Variant = body.get("stamina")
			var max_st_value: Variant = body.get("max_stamina")
			if st_value == null or max_st_value == null or float(st_value) >= float(max_st_value) - 0.5:
				return
			if body.has_method("restore_stamina"):
				body.call("restore_stamina", float(amount))
		_:
			return
	_collected = true
	VfxHelper.hit_spark(_vfx_parent(), global_position, color, false)
	queue_free()

func _vfx_parent() -> Node:
	var tree := get_tree()
	if tree != null and tree.current_scene != null:
		return tree.current_scene
	return get_parent()
