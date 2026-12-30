class_name CameraFeedback
extends Camera2D

## Adds subtle trauma-based shake on top of the camera's normal follow.
## Decays in real time so hit-stop never freezes the shake off-centre.

@export var decay := 1.6
@export var max_offset := Vector2(9.0, 6.0)
@export_range(0.0, 1.0) var strength := 0.7

var trauma := 0.0
var _t := 0.0
var _last_usec := 0
var _rest_offset := Vector2.ZERO

func _ready() -> void:
	_rest_offset = offset

func add_trauma(amount: float) -> void:
	if amount <= 0.0:
		return
	if trauma <= 0.0:
		_last_usec = Time.get_ticks_usec()
	trauma = minf(trauma + amount, 1.0)

func _shake_scale() -> float:
	return clampf(GameState.screen_shake / 100.0, 0.0, 1.0)

func _process(_delta: float) -> void:
	if trauma <= 0.0:
		return
	var now := Time.get_ticks_usec()
	var real_dt := float(now - _last_usec) / 1_000_000.0
	_last_usec = now
	trauma = maxf(trauma - decay * real_dt, 0.0)
	if trauma <= 0.0:
		offset = _rest_offset
		return
	var shake := trauma * trauma * strength * _shake_scale()
	_t += real_dt * 30.0
	offset = _rest_offset + max_offset * Vector2(sin(_t * 1.7), sin(_t * 2.3)) * shake

func reset_shake() -> void:
	trauma = 0.0
	offset = _rest_offset

func _exit_tree() -> void:
	trauma = 0.0
	offset = _rest_offset
