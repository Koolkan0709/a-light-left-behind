class_name SwingingBlade
extends Node2D

## Ceiling-hung pendulum blade. Holds at one end while a warning arc flashes,
## then sweeps across the arc hurting anything it touches. Returns during a
## harmless pause. Origin is the ceiling anchor.

enum State { TELEGRAPH, SWING, PAUSE }

@export_group("Swing")
@export var arm_length := 220.0
@export var blade_size := Vector2(54, 54)
@export var swing_arc_deg := 70.0
@export var telegraph_time := 0.55
@export var swing_time := 0.6
@export var pause_time := 0.9
@export var phase_offset := 0.0

@export_group("Hurt")
@export var damage := 1
@export var knockback := 520.0
@export var knockback_lift := -320.0

@export_group("Colors")
@export var chain_color := Color(0.34, 0.32, 0.36, 1.0)
@export var blade_color := Color(0.74, 0.28, 0.3, 1.0)
@export var warn_color := Color(1.0, 0.62, 0.28, 0.85)

var _clock := 0.0
var _state := State.TELEGRAPH
var _hit_bodies: Array[Node2D] = []
var _chain: ColorRect
var _blade_rect: ColorRect
var _warn_arc: Polygon2D
var _blade_area: Area2D

func _ready() -> void:
	add_to_group("swinging_blades")
	# Start in telegraph so the first sweep never begins without a warning.
	_clock = minf(phase_offset, telegraph_time * 0.9)
	_build_visuals()
	_apply_state()

func get_state() -> State:
	return _state

func is_dangerous() -> bool:
	return _state == State.SWING

func _build_visuals() -> void:
	_chain = ColorRect.new()
	_chain.position = Vector2(-3.0, 0.0)
	_chain.size = Vector2(6.0, arm_length)
	_chain.color = chain_color
	_chain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chain)
	_warn_arc = Polygon2D.new()
	_warn_arc.color = Color(warn_color.r, warn_color.g, warn_color.b, 0.22)
	_warn_arc.polygon = _arc_polygon()
	_warn_arc.visible = false
	add_child(_warn_arc)
	_blade_rect = ColorRect.new()
	_blade_rect.size = blade_size
	_blade_rect.position = Vector2(-blade_size.x * 0.5, arm_length - blade_size.y * 0.5)
	_blade_rect.color = blade_color
	_blade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_blade_rect)
	_blade_area = Area2D.new()
	_blade_area.collision_layer = 0
	_blade_area.collision_mask = 2
	_blade_area.monitorable = false
	_blade_area.position = Vector2(0.0, arm_length)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = blade_size
	shape.shape = rect
	_blade_area.add_child(shape)
	add_child(_blade_area)

func _arc_polygon() -> PackedVector2Array:
	var pts := PackedVector2Array()
	var arc := deg_to_rad(swing_arc_deg)
	var steps := 12
	for i in steps + 1:
		var a := lerpf(-arc, arc, float(i) / float(steps))
		pts.append(Vector2(sin(a), cos(a)) * arm_length)
	pts.append(Vector2.ZERO)
	return pts

func _physics_process(delta: float) -> void:
	_clock += delta
	var cycle := maxf(telegraph_time + swing_time + pause_time, 0.01)
	var t := fposmod(_clock, cycle)
	var next_state: State
	if t < telegraph_time:
		next_state = State.TELEGRAPH
	elif t < telegraph_time + swing_time:
		next_state = State.SWING
	else:
		next_state = State.PAUSE
	if next_state != _state:
		_state = next_state
		if _state == State.SWING:
			_hit_bodies.clear()
		_apply_state()
	if _state == State.SWING:
		_tick_damage()
	_update_pose(t)

func _apply_state() -> void:
	_warn_arc.visible = _state == State.TELEGRAPH
	_blade_rect.color = warn_color if _state == State.TELEGRAPH else (Color(1.0, 0.45, 0.36, 1.0) if _state == State.SWING else blade_color)

func _update_pose(t: float) -> void:
	var arc := deg_to_rad(swing_arc_deg)
	var angle := -arc
	if _state == State.TELEGRAPH:
		angle = -arc
	elif _state == State.SWING:
		var k := clampf((t - telegraph_time) / maxf(swing_time, 0.001), 0.0, 1.0)
		angle = lerpf(-arc, arc, smoothstep(0.0, 1.0, k))
	else:
		angle = arc
	rotation = angle

func _tick_damage() -> void:
	for body in _blade_area.get_overlapping_bodies():
		if not body.is_in_group("player") or _hit_bodies.has(body):
			continue
		if body.has_method("is_alive") and not bool(body.call("is_alive")):
			continue
		var dir := signf(body.global_position.x - global_position.x)
		if is_zero_approx(dir):
			dir = 1.0
		if body.call("take_damage", damage, Vector2(dir * knockback, knockback_lift)):
			_hit_bodies.append(body)
