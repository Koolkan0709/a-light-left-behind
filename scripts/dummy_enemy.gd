extends CharacterBody2D

@export var max_hp := 5
@export var gravity := 2940.0
@export var knockback_friction := 2400.0
@export var flash_duration := 0.08

@onready var visual: ColorRect = $ColorRect

var _hp := 0
var _flash_timer := 0.0
var _base_color := Color.WHITE

func _ready() -> void:
	_hp = max_hp
	_base_color = visual.color

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravity * delta
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()

	if _flash_timer > 0.0:
		_flash_timer = maxf(_flash_timer - delta, 0.0)
		visual.color = _base_color if _flash_timer == 0.0 else Color.WHITE

func take_damage(amount: int, knockback_x: float) -> void:
	_hp -= amount
	velocity.x = knockback_x
	_flash_timer = flash_duration
	visual.color = Color.WHITE
	if _hp <= 0:
		queue_free()
