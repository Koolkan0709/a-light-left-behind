class_name PressurePlate
extends Area2D

## Floor plate that drives a GameState channel while the player stands on it.
## latch keeps it pressed for the session; persistent additionally saves it in
## GameState.solved_gates (via SaveManager checkpoints).

@export var channel := "gate_1"
@export var persistent := false
@export var latch := false
@export var base_color := Color(0.32, 0.3, 0.34, 1.0)
@export var active_color := Color(0.78, 0.62, 0.36, 1.0)
@export var press_offset := 6.0

var _active := false
var _latched := false
var _overlap_count := 0
@onready var _plate: ColorRect = $Plate

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if GameState.is_channel_active(channel):
		_latched = latch or persistent
		_set_active(true, false)
	else:
		_set_active(false, false)

func is_pressed() -> bool:
	return _active

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_overlap_count += 1
	if _active or _latched:
		return
	if latch:
		_latched = true
	_set_active(true, true)

func _on_body_exited(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_overlap_count = maxi(_overlap_count - 1, 0)
	if _overlap_count > 0 or _latched or latch or persistent:
		return
	_set_active(false, true)

func _set_active(value: bool, emit_change: bool) -> void:
	_active = value
	if emit_change:
		GameState.set_channel(channel, value, persistent)
	if _plate != null:
		_plate.position.y = press_offset if _active else 0.0
		_plate.color = active_color if _active else base_color
