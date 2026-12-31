class_name RhythmSpike
extends Area2D

## Floor spike strip on a fixed rhythm. Glows orange while retracted as a
## warning, then extends and hurts for a short window. Origin is the floor top.

enum State { DORMANT, WARNING, ACTIVE }

@export_group("Rhythm")
@export var spike_size := Vector2(64, 46)
@export var cycle_time := 2.0
@export var active_time := 0.55
@export var telegraph_time := 0.45
@export var phase_offset := 0.0

@export_group("Hurt")
@export var damage := 1
@export var knockback := 420.0
@export var knockback_lift := -420.0

@export_group("Colors")
@export var idle_color := Color(0.36, 0.2, 0.24, 1.0)
@export var warn_color := Color(1.0, 0.62, 0.28, 1.0)
@export var active_color := Color(0.92, 0.3, 0.3, 1.0)

var _clock := 0.0
var _state := State.DORMANT
var _spikes: Array[ColorRect] = []
var _shape: CollisionShape2D
var _hit_bodies: Array[Node2D] = []

func _ready() -> void:
	add_to_group("rhythm_spikes")
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	# Start dormant so the first extension is always preceded by a warning.
	_clock = maxf(phase_offset, active_time + 0.01)
	_build_visuals()
	_apply_state()

func get_state() -> State:
	return _state

func is_dangerous() -> bool:
	return _state == State.ACTIVE

func _build_visuals() -> void:
	var base := ColorRect.new()
	base.size = Vector2(spike_size.x, 8.0)
	base.position = Vector2(-spike_size.x * 0.5, -8.0)
	base.color = Color(0.2, 0.16, 0.18, 1.0)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base)
	var count := 4
	var spike_w := spike_size.x / float(count) - 4.0
	for i in count:
		var s := ColorRect.new()
		s.size = Vector2(spike_w, 8.0)
		s.position = Vector2(-spike_size.x * 0.5 + 2.0 + float(i) * (spike_w + 4.0), -8.0)
		s.color = idle_color
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(s)
		_spikes.append(s)
	_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = spike_size
	_shape.shape = rect
	_shape.position = Vector2(0.0, -spike_size.y * 0.5)
	_shape.disabled = true
	add_child(_shape)

func _physics_process(delta: float) -> void:
	_clock += delta
	var cycle := maxf(cycle_time, 0.01)
	var t := fposmod(_clock, cycle)
	var next_state: State
	if t < active_time:
		next_state = State.ACTIVE
	elif t >= cycle - telegraph_time:
		next_state = State.WARNING
	else:
		next_state = State.DORMANT
	if next_state != _state:
		_state = next_state
		if _state == State.ACTIVE:
			_hit_bodies.clear()
		_apply_state()
	if _state == State.ACTIVE:
		_tick_damage()

func _apply_state() -> void:
	_shape.set_deferred("disabled", _state != State.ACTIVE)
	for s in _spikes:
		match _state:
			State.ACTIVE:
				s.size.y = spike_size.y
				s.position.y = -spike_size.y
				s.color = active_color
			State.WARNING:
				s.size.y = 14.0
				s.position.y = -14.0
				s.color = warn_color
			State.DORMANT:
				s.size.y = 8.0
				s.position.y = -8.0
				s.color = idle_color

func _tick_damage() -> void:
	for body in get_overlapping_bodies():
		if not body.is_in_group("player") or _hit_bodies.has(body):
			continue
		if body.has_method("is_alive") and not bool(body.call("is_alive")):
			continue
		var dir := signf(body.global_position.x - global_position.x)
		if is_zero_approx(dir):
			dir = 1.0
		if body.call("take_damage", damage, Vector2(dir * knockback, knockback_lift)):
			_hit_bodies.append(body)
