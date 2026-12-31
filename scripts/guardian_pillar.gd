class_name GuardianPillar
extends Area2D

## Shadow pillar cast by the Guardian. A dark mark follows the player for a
## moment, locks in place, then a tall column of dark power erupts from it.
## The node's origin sits on the floor at the centre of the mark.

enum Phase { TRACK, LOCKED, ERUPT, FADE }

var track_time := 0.3
var fuse_time := 0.5
var active_time := 0.3
var fade_time := 0.22
var track_speed := 900.0
var width := 96.0
var height := 520.0
var damage := 1
var knockback := 420.0
var lift := -480.0
var min_x := -1000000.0
var max_x := 1000000.0
var mark_color := Color(0.56, 0.3, 0.95, 1.0)
var play_sound := true

var _phase := Phase.TRACK
var _timer := 0.0
var _t := 0.0
var _hit: Array[Node2D] = []

func _ready() -> void:
	add_to_group("boss_hazards")
	collision_layer = 16
	collision_mask = 2
	monitoring = true
	monitorable = false
	z_index = 2
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(maxf(width - 18.0, 8.0), height)
	shape.shape = rect
	shape.position = Vector2(0.0, -height * 0.5)
	add_child(shape)
	_timer = track_time

func phase() -> int:
	return _phase

func is_erupting() -> bool:
	return _phase == Phase.ERUPT

func _physics_process(delta: float) -> void:
	_t += delta
	_timer -= delta
	match _phase:
		Phase.TRACK:
			var player := get_tree().get_first_node_in_group("player") as Node2D
			if player != null and is_instance_valid(player):
				var want := clampf(player.global_position.x, min_x, max_x)
				global_position.x = move_toward(global_position.x, want, track_speed * delta)
			if _timer <= 0.0:
				_phase = Phase.LOCKED
				_timer = fuse_time
		Phase.LOCKED:
			if _timer <= 0.0:
				_phase = Phase.ERUPT
				_timer = active_time
				_hit.clear()
				if play_sound:
					AudioManager.play_sfx("boss_pillar", 0.08)
				VfxHelper.dust_puff(_vfx_parent(), global_position, 0.0, 1.3, Color(mark_color.r, mark_color.g, mark_color.b, 0.7))
		Phase.ERUPT:
			_apply_damage()
			if _timer <= 0.0:
				_phase = Phase.FADE
				_timer = fade_time
		Phase.FADE:
			if _timer <= 0.0:
				queue_free()
	queue_redraw()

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
	var rect := Rect2(global_position + Vector2(-width * 0.5, -height), Vector2(width, height))
	match _phase:
		Phase.TRACK:
			return [{"rect": rect, "color": Color(mark_color.r, mark_color.g, mark_color.b, 0.14)}]
		Phase.LOCKED:
			return [{"rect": rect, "color": Color(mark_color.r, mark_color.g, mark_color.b, 0.3)}]
		Phase.ERUPT:
			return [{"rect": rect, "color": Color(mark_color.r, mark_color.g, mark_color.b, 0.8)}]
	return []

func _draw() -> void:
	var half := width * 0.5
	match _phase:
		Phase.TRACK, Phase.LOCKED:
			var locked := _phase == Phase.LOCKED
			var pulse := 0.6 + 0.4 * sin(_t * (22.0 if locked else 12.0))
			var pool_alpha := (0.75 if locked else 0.45) * pulse
			draw_colored_polygon(_ellipse(Vector2(0.0, -4.0), half * 1.15, 13.0, 20), Color(0.06, 0.02, 0.12, 0.85))
			draw_colored_polygon(_ellipse(Vector2(0.0, -4.0), half * 0.9, 8.0, 20), Color(mark_color.r, mark_color.g, mark_color.b, pool_alpha))
			# Faint guide showing how tall the pillar will be.
			draw_rect(Rect2(-half, -height, width, height), Color(mark_color.r, mark_color.g, mark_color.b, 0.10 if locked else 0.05), true)
			if locked:
				# The ring closes in as the fuse burns down.
				var left := clampf(_timer / maxf(fuse_time, 0.01), 0.0, 1.0)
				draw_arc(Vector2(0.0, -4.0), half * (0.35 + 0.9 * left), 0.0, TAU, 24, Color(1.0, 0.86, 1.0, 0.85), 3.0)
				for i in 4:
					var mx := -half * 0.7 + float(i) * half * 0.47
					var rise := fmod(_t * 190.0 + float(i) * 37.0, 90.0)
					draw_rect(Rect2(mx, -14.0 - rise, 5.0, 10.0), Color(mark_color.r, mark_color.g, mark_color.b, 0.7 * (1.0 - rise / 90.0)), true)
		Phase.ERUPT, Phase.FADE:
			var a := 1.0
			var w := half
			if _phase == Phase.FADE:
				a = clampf(_timer / maxf(fade_time, 0.01), 0.0, 1.0)
				w = half * (0.35 + 0.65 * a)
			var flick := 0.86 + 0.14 * sin(_t * 46.0)
			draw_colored_polygon(_column(w * 1.12, height), Color(0.05, 0.02, 0.1, 0.9 * a))
			draw_colored_polygon(_column(w * 0.86, height * 0.97), Color(mark_color.r * 0.75, mark_color.g * 0.6, mark_color.b, 0.92 * a * flick))
			draw_colored_polygon(_column(w * 0.36, height * 0.92), Color(0.92, 0.8, 1.0, 0.75 * a * flick))
			draw_colored_polygon(_ellipse(Vector2(0.0, -4.0), w * 1.5, 15.0, 20), Color(mark_color.r, mark_color.g, mark_color.b, 0.6 * a))

func _column(half_w: float, tall: float) -> PackedVector2Array:
	# Tapered column with a jagged crown.
	return PackedVector2Array([
		Vector2(-half_w, 0.0),
		Vector2(-half_w * 0.9, -tall * 0.82),
		Vector2(-half_w * 0.55, -tall * 0.92),
		Vector2(-half_w * 0.3, -tall * 0.86),
		Vector2(0.0, -tall),
		Vector2(half_w * 0.3, -tall * 0.88),
		Vector2(half_w * 0.55, -tall * 0.94),
		Vector2(half_w * 0.9, -tall * 0.82),
		Vector2(half_w, 0.0),
	])

func _ellipse(center: Vector2, rx: float, ry: float, segments: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in segments:
		var ang := TAU * float(i) / float(segments)
		pts.append(center + Vector2(cos(ang) * rx, sin(ang) * ry))
	return pts

func _vfx_parent() -> Node:
	var tree := get_tree()
	if tree != null and tree.current_scene != null:
		return tree.current_scene
	return get_parent()
