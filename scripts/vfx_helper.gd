class_name VfxHelper
extends RefCounted

## Compatibility-safe one-shot CPUParticles2D bursts. Every burst is parented
## to the active scene and frees itself when its particle cycle finishes.

static func hit_spark(parent: Node, pos: Vector2, color := Color(1.0, 0.86, 0.55, 1.0), heavy := false) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var p := _make(parent, pos, 16 if heavy else 7, 0.38 if heavy else 0.26)
	p.explosiveness = 0.95
	p.randomness = 0.5
	p.direction = Vector2.UP
	p.spread = 180.0
	p.gravity = Vector2(0.0, 520.0)
	p.initial_velocity_min = 220.0 if heavy else 140.0
	p.initial_velocity_max = 460.0 if heavy else 280.0
	p.damping_min = 160.0
	p.damping_max = 220.0
	p.scale_amount_min = 4.0 if heavy else 2.5
	p.scale_amount_max = 7.0 if heavy else 4.5
	p.angular_velocity_min = -320.0
	p.angular_velocity_max = 320.0
	p.color = color
	p.color_ramp = _fade_ramp(Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 0.9, 0.75, 0.0))
	_start(p)

static func dust_puff(parent: Node, pos: Vector2, move_dir := 0.0, strength := 1.0, tint := Color(0.78, 0.75, 0.7, 0.75)) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var count := int(clampf(4.0 * strength + 2.0, 3.0, 12.0))
	var p := _make(parent, pos, count, 0.34)
	p.explosiveness = 0.7
	p.randomness = 0.6
	p.direction = Vector2(-signf(move_dir), -0.6).normalized() if not is_zero_approx(move_dir) else Vector2.UP
	p.spread = 55.0 if not is_zero_approx(move_dir) else 80.0
	p.gravity = Vector2(0.0, -40.0)
	p.initial_velocity_min = 30.0 * strength
	p.initial_velocity_max = 95.0 * strength
	p.damping_min = 70.0
	p.damping_max = 110.0
	p.scale_amount_min = 3.0
	p.scale_amount_max = 6.5 * minf(strength, 1.5)
	p.color = tint
	p.color_ramp = _fade_ramp(Color(1.0, 1.0, 1.0, 0.9), Color(1.0, 1.0, 1.0, 0.0))
	_start(p)

static func death_burst(parent: Node, pos: Vector2, color := Color(0.9, 0.45, 0.45, 1.0)) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var p := _make(parent, pos, 18, 0.5)
	p.explosiveness = 1.0
	p.randomness = 0.7
	p.direction = Vector2.UP
	p.spread = 180.0
	p.gravity = Vector2(0.0, 980.0)
	p.initial_velocity_min = 170.0
	p.initial_velocity_max = 470.0
	p.damping_min = 60.0
	p.damping_max = 120.0
	p.scale_amount_min = 3.0
	p.scale_amount_max = 7.0
	p.angular_velocity_min = -540.0
	p.angular_velocity_max = 540.0
	p.color = color
	p.color_ramp = _fade_ramp(Color(1.0, 1.0, 1.0, 1.0), Color(0.8, 0.8, 0.8, 0.0))
	_start(p)

static func _make(parent: Node, pos: Vector2, amount: int, lifetime: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = maxi(amount, 1)
	p.lifetime = lifetime
	p.local_coords = false
	p.z_index = 5
	parent.add_child(p)
	p.global_position = pos
	p.reset_physics_interpolation()
	return p

static func _start(p: CPUParticles2D) -> void:
	p.finished.connect(p.queue_free)
	p.emitting = true

static func _fade_ramp(start_color: Color, end_color: Color) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([start_color, end_color])
	return g
