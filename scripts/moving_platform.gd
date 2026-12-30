class_name MovingPlatform
extends AnimatableBody2D

## Smoothly ping-pongs between its start and start + travel_offset. Running as
## an AnimatableBody2D with sync_to_physics carries a standing player cleanly.

@export var travel_offset := Vector2(320.0, 0.0)
@export var travel_time := 3.0
@export var pause_time := 0.5
@export_range(0.0, 1.0) var start_progress := 0.0
@export var autostart := true

var _origin := Vector2.ZERO
var _time := 0.0
var _running := false

func _ready() -> void:
	_origin = position
	_running = autostart
	var cycle := maxf(travel_time * 2.0 + pause_time * 2.0, 0.001)
	_time = fposmod(start_progress, 1.0) * cycle
	position = _origin + travel_offset * _progress_at(_time)
	reset_physics_interpolation()

func _physics_process(delta: float) -> void:
	if not _running:
		return
	var cycle := maxf(travel_time * 2.0 + pause_time * 2.0, 0.001)
	_time = fposmod(_time + delta, cycle)
	position = _origin + travel_offset * _progress_at(_time)

func set_running(value: bool) -> void:
	_running = value

func reset() -> void:
	_time = 0.0
	position = _origin
	reset_physics_interpolation()

func _progress_at(t: float) -> float:
	var travel := maxf(travel_time, 0.001)
	var pause := maxf(pause_time, 0.0)
	var local := fposmod(t, travel * 2.0 + pause * 2.0)
	if local < travel:
		return smoothstep(0.0, 1.0, local / travel)
	local -= travel
	if local < pause:
		return 1.0
	local -= pause
	if local < travel:
		return 1.0 - smoothstep(0.0, 1.0, local / travel)
	return 0.0
