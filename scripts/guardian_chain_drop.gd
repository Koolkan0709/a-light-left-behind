class_name GuardianChainDrop
extends Area2D

## A chain the Guardian drops from the ceiling. A marked column warns first,
## then the weighted chain falls, stays planted for a moment and is hauled
## back up. Only the falling head hurts. The node's origin sits on the floor.

enum Phase { WARN, FALL, PLANTED, RETRACT }

var warn_time := 0.85
var fall_speed := 2400.0
var linger_time := 0.45
var retract_speed := 2000.0
var width := 54.0
var head_length := 200.0
var damage := 1
var knockback := 380.0
var lift := -300.0
## Height of the ceiling above the floor, in pixels.
var drop_height := 840.0
var chain_color := Color(0.5, 0.46, 0.56, 1.0)
var warn_color := Color(1.0, 0.58, 0.28, 1.0)
var play_sound := false

var _phase := Phase.WARN
var _timer := 0.0
var _t := 0.0
var _head_y := 0.0
var _hit: Array[Node2D] = []
var _shape: CollisionShape2D
var _rect: RectangleShape2D

func _ready() -> void:
	add_to_group("boss_hazards")
	collision_layer = 16
	collision_mask = 2
	monitoring = true
	monitorable = false
	z_index = 2
	_shape = CollisionShape2D.new()
	_rect = RectangleShape2D.new()
	_rect.size = Vector2(maxf(width - 14.0, 8.0), head_length)
	_shape.shape = _rect
	_shape.disabled = true
	add_child(_shape)
	_head_y = -drop_height
	_timer = warn_time

func phase() -> int:
	return _phase

func is_falling() -> bool:
	return _phase == Phase.FALL

func _physics_process(delta: float) -> void:
	_t += delta
	match _phase:
		Phase.WARN:
			_timer -= delta
			if _timer <= 0.0:
				_phase = Phase.FALL
				_hit.clear()
				_shape.disabled = false
				_place_shape()
		Phase.FALL:
			_head_y = minf(_head_y + fall_speed * delta, 0.0)
			_place_shape()
			_apply_damage()
			if _head_y >= 0.0:
				_phase = Phase.PLANTED
				_timer = linger_time
				_shape.set_deferred("disabled", true)
				if play_sound:
					AudioManager.play_sfx("boss_chain_drop", 0.08)
				VfxHelper.dust_puff(_vfx_parent(), global_position, 0.0, 1.0)
		Phase.PLANTED:
			_timer -= delta
			if _timer <= 0.0:
				_phase = Phase.RETRACT
		Phase.RETRACT:
			_head_y -= retract_speed * delta
			if _head_y <= -drop_height:
				queue_free()
	queue_redraw()

func _place_shape() -> void:
	# The damaging part is the weighted head: head_length pixels above its tip.
	var top := maxf(_head_y - head_length, -drop_height)
	var tall := maxf(_head_y - top, 8.0)
	_rect.size = Vector2(maxf(width - 14.0, 8.0), tall)
	_shape.position = Vector2(0.0, top + tall * 0.5)

func _apply_damage() -> void:
	for body in get_overlapping_bodies():
		var node := body as Node2D
		if node == null or node in _hit or not node.is_in_group("player") or not node.has_method("take_damage"):
			continue
		_hit.append(node)
		var dir := signf(node.global_position.x - global_position.x)
		if is_zero_approx(dir):
			dir = 1.0
		node.call("take_damage", damage, Vector2(dir * knockback, lift))

## World-space boxes for the darkness overlay.
func get_warning_boxes() -> Array:
	match _phase:
		Phase.WARN:
			var lane := Rect2(global_position + Vector2(-width * 0.5, -drop_height), Vector2(width, drop_height))
			var urgency := 1.0 - clampf(_timer / maxf(warn_time, 0.01), 0.0, 1.0)
			return [{"rect": lane, "color": Color(warn_color.r, warn_color.g, warn_color.b, 0.12 + 0.2 * urgency)}]
		Phase.FALL:
			var top := maxf(_head_y - head_length, -drop_height)
			var head := Rect2(global_position + Vector2(-width * 0.5, top), Vector2(width, _head_y - top))
			return [{"rect": head, "color": Color(warn_color.r, warn_color.g, warn_color.b, 0.75)}]
	return []

func _draw() -> void:
	var half := width * 0.5
	if _phase == Phase.WARN:
		var urgency := 1.0 - clampf(_timer / maxf(warn_time, 0.01), 0.0, 1.0)
		var pulse := 0.55 + 0.45 * sin(_t * (10.0 + 22.0 * urgency))
		var a := (0.10 + 0.22 * urgency) * pulse
		draw_rect(Rect2(-half, -drop_height, width, drop_height), Color(warn_color.r, warn_color.g, warn_color.b, a), true)
		# Floor bracket and a centre line so the column reads at a glance.
		var edge := Color(warn_color.r, warn_color.g, warn_color.b, 0.5 + 0.45 * urgency)
		draw_rect(Rect2(-half, -6.0, width, 6.0), edge, true)
		draw_rect(Rect2(-half, -34.0, 4.0, 34.0), edge, true)
		draw_rect(Rect2(half - 4.0, -34.0, 4.0, 34.0), edge, true)
		draw_line(Vector2(0.0, -drop_height), Vector2(0.0, -8.0), Color(edge.r, edge.g, edge.b, 0.35), 2.0)
		return
	# Chain from the ceiling down to the head.
	var link_h := 22.0
	var y := -drop_height
	var index := 0
	while y < _head_y - 30.0:
		if index % 2 == 0:
			draw_rect(Rect2(-7.0, y, 14.0, link_h), chain_color, true)
			draw_rect(Rect2(-3.0, y + 4.0, 6.0, link_h - 8.0), Color(0.04, 0.03, 0.06, 0.9), true)
		else:
			draw_rect(Rect2(-2.5, y, 5.0, link_h), chain_color.darkened(0.25), true)
		y += link_h * 0.8
		index += 1
	# Weighted head: a dark wedge.
	var head := PackedVector2Array([
		Vector2(-half * 0.75, _head_y - 46.0),
		Vector2(half * 0.75, _head_y - 46.0),
		Vector2(half * 0.5, _head_y - 14.0),
		Vector2(0.0, _head_y),
		Vector2(-half * 0.5, _head_y - 14.0),
	])
	draw_colored_polygon(head, Color(0.16, 0.14, 0.2, 1.0))
	draw_polyline(PackedVector2Array([head[0], head[1], head[2], head[3], head[4], head[0]]), chain_color.lightened(0.2), 2.0)

func _vfx_parent() -> Node:
	var tree := get_tree()
	if tree != null and tree.current_scene != null:
		return tree.current_scene
	return get_parent()
