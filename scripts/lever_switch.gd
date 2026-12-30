class_name LeverSwitch
extends Area2D

## Walk-through lever that drives a GameState channel. One-shot levers flip ON
## once (persisting into solved_gates when persistent); otherwise each touch
## toggles the channel.

@export var channel := "gate_1"
@export var persistent := true
@export var one_shot := true
@export var base_color := Color(0.3, 0.28, 0.32, 1.0)
@export var active_color := Color(0.86, 0.66, 0.36, 1.0)
@export var handle_travel := Vector2(0.0, 26.0)
@export var retrigger_delay := 0.35

var _on := false
var _used := false
var _retrigger_timer := 0.0
@onready var _handle: ColorRect = $Handle

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	body_entered.connect(_on_body_entered)
	if GameState.is_channel_active(channel):
		_on = true
		_used = one_shot
	_sync_visual()

func _physics_process(delta: float) -> void:
	if _retrigger_timer > 0.0:
		_retrigger_timer = maxf(_retrigger_timer - delta, 0.0)

func is_on() -> bool:
	return _on

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player") or _retrigger_timer > 0.0:
		return
	if one_shot and _used:
		return
	_used = true
	_retrigger_timer = retrigger_delay
	if one_shot:
		_on = true
	else:
		_on = not _on
	GameState.set_channel(channel, _on, persistent)
	_sync_visual()

func _sync_visual() -> void:
	if _handle == null:
		return
	_handle.position = handle_travel if _on else Vector2.ZERO
	_handle.color = active_color if _on else base_color
