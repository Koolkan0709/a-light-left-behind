class_name FallingBlock
extends Area2D

## Overhead crusher block. Shakes and glows orange before dropping its column,
## hurts only while falling, rests dim at the bottom, then resets upward.

enum State { IDLE, TELEGRAPH, FALLING, REST }

@export_group("Block")
@export var block_size := Vector2(96, 72)
@export var fall_distance := 420.0
@export var telegraph_time := 0.65
@export var fall_time := 0.32
@export var rest_time := 1.1
@export var cycle_delay := 0.9
@export var phase_offset := 0.0

@export_group("Hurt")
@export var damage := 2
@export var knockback := 420.0
@export var knockback_lift := -260.0

@export_group("Colors")
@export var idle_color := Color(0.3, 0.27, 0.32, 1.0)
@export var warn_color := Color(1.0, 0.62, 0.28, 1.0)
@export var fall_color := Color(0.88, 0.34, 0.28, 1.0)

var _clock := 0.0
var _state := State.IDLE
var _timer := 0.0
var _fall_elapsed := 0.0
var _hit_bodies: Array[Node2D] = []
var _rect: ColorRect
var _shape: CollisionShape2D
var _start_pos := Vector2.ZERO

func _ready() -> void:
	add_to_group("falling_blocks")
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	_start_pos = position
	_clock = phase_offset
	_rect = ColorRect.new()
	_rect.size = block_size
	_rect.position = -block_size * 0.5
	_rect.color = idle_color
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	_shape = CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = block_size
	_shape.shape = shape
	_shape.disabled = true
	add_child(_shape)
	_enter_state(State.IDLE)
	# phase_offset delays the first drop so neighbouring blocks fall out of step.
	_timer += maxf(phase_offset, 0.0)

func get_state() -> State:
	return _state

func is_dangerous() -> bool:
	return _state == State.FALLING

func _physics_process(delta: float) -> void:
	_clock += delta
	_timer -= delta
	match _state:
		State.IDLE:
			if _timer <= 0.0:
				_enter_state(State.TELEGRAPH)
		State.TELEGRAPH:
			_rect.position = -block_size * 0.5 + Vector2(sin(_clock * 46.0) * 4.0, 0.0)
			if _timer <= 0.0:
				_enter_state(State.FALLING)
		State.FALLING:
			_fall_elapsed += delta
			var k := clampf(_fall_elapsed / maxf(fall_time, 0.001), 0.0, 1.0)
			position = _start_pos + Vector2(0.0, fall_distance * k)
			_tick_damage()
			if k >= 1.0:
				_enter_state(State.REST)
		State.REST:
			if _timer <= 0.0:
				_enter_state(State.IDLE)

func _enter_state(next: State) -> void:
	_state = next
	match _state:
		State.IDLE:
			_timer = cycle_delay
			position = _start_pos
			_rect.color = idle_color
			_rect.position = -block_size * 0.5
			_shape.set_deferred("disabled", true)
		State.TELEGRAPH:
			_timer = telegraph_time
			_rect.color = warn_color
			_shape.set_deferred("disabled", true)
		State.FALLING:
			_fall_elapsed = 0.0
			_hit_bodies.clear()
			_rect.color = fall_color
			_rect.position = -block_size * 0.5
			_shape.set_deferred("disabled", false)
		State.REST:
			_timer = rest_time
			_rect.color = idle_color.darkened(0.25)
			_rect.position = -block_size * 0.5
			_shape.set_deferred("disabled", true)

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
