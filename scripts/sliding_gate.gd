class_name SlidingGate
extends AnimatableBody2D

## Solid world gate that slides by open_offset when its GameState channel is
## active. Connects to pressure plates, levers or any other channel writer.

@export var channel := "gate_1"
@export var open_offset := Vector2(0.0, -190.0)
@export var open_speed := 420.0
@export var start_open := false

var _closed_pos := Vector2.ZERO
var _open := false

func _ready() -> void:
	_closed_pos = position
	_open = start_open or GameState.is_channel_active(channel)
	position = _closed_pos + (open_offset if _open else Vector2.ZERO)
	reset_physics_interpolation()
	GameState.channel_changed.connect(_on_channel_changed)

func _on_channel_changed(channel_name: String, active: bool) -> void:
	if channel_name == channel:
		if active and not _open:
			AudioManager.play_sfx("gate_open")
		_open = active

func _physics_process(delta: float) -> void:
	var target := _closed_pos + (open_offset if _open else Vector2.ZERO)
	if position != target:
		position = position.move_toward(target, open_speed * delta)

func is_open() -> bool:
	return _open
