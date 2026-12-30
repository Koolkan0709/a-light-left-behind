class_name CrumblingPlatform
extends AnimatableBody2D

## Shakes while stood on, drops its collision, then fades back in once the
## space is clear (so it never pops in inside the player).

enum State { INTACT, SHAKING, FALLEN, RESPAWNING }

@export var shake_time := 0.55
@export var fall_time := 0.6
@export var respawn_time := 2.0
@export var fade_in_time := 0.3
@export var shake_amplitude := 4.0
@export var shake_frequency := 42.0

var state: State = State.INTACT
var _timer := 0.0
var _elapsed := 0.0
var _visual_origin := Vector2.ZERO
@onready var _shape: CollisionShape2D = $CollisionShape2D
@onready var _visual: Node2D = $Visual
@onready var _trigger: Area2D = $Trigger

func _ready() -> void:
	_visual_origin = _visual.position
	reset()

func reset() -> void:
	state = State.INTACT
	_timer = 0.0
	_elapsed = 0.0
	collision_layer = 1
	_shape.set_deferred("disabled", false)
	_visual.visible = true
	_visual.position = _visual_origin
	_visual.modulate = Color.WHITE

func _physics_process(delta: float) -> void:
	match state:
		State.INTACT:
			if _player_overlapping():
				state = State.SHAKING
				_timer = shake_time
				_elapsed = 0.0
		State.SHAKING:
			_timer = maxf(_timer - delta, 0.0)
			_elapsed += delta
			_visual.position = _visual_origin + Vector2(sin(_elapsed * shake_frequency) * shake_amplitude, 0.0)
			if _timer <= 0.0:
				_enter_fall()
		State.FALLEN:
			_timer += delta
			_visual.position = _visual_origin
			if _visual.visible:
				var t := clampf(_timer / maxf(fall_time, 0.001), 0.0, 1.0)
				_visual.position = _visual_origin + Vector2(0.0, 520.0 * t * t)
				_visual.modulate.a = 1.0 - t
				if t >= 1.0:
					_visual.visible = false
			elif _timer >= fall_time + respawn_time and not _player_overlapping():
				_enter_respawn()
		State.RESPAWNING:
			_elapsed += delta
			_visual.modulate.a = clampf(_elapsed / maxf(fade_in_time, 0.001), 0.0, 1.0)
			if _elapsed >= fade_in_time:
				reset()

func _enter_fall() -> void:
	state = State.FALLEN
	_timer = 0.0
	_visual.position = _visual_origin
	_visual.modulate.a = 1.0
	collision_layer = 0
	_shape.set_deferred("disabled", true)
	VfxHelper.dust_puff(_vfx_parent(), global_position + Vector2(0.0, 14.0), 0.0, 1.0)

func _enter_respawn() -> void:
	state = State.RESPAWNING
	_elapsed = 0.0
	_visual.visible = true
	_visual.position = _visual_origin
	_visual.modulate.a = 0.0
	collision_layer = 1
	_shape.set_deferred("disabled", false)

func _player_overlapping() -> bool:
	if _trigger == null:
		return false
	for body in _trigger.get_overlapping_bodies():
		if body.is_in_group("player"):
			return true
	return false

func _vfx_parent() -> Node:
	var tree := get_tree()
	if tree != null and tree.current_scene != null:
		return tree.current_scene
	return get_parent()
