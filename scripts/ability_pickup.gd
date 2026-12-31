class_name AbilityPickup
extends Area2D

## Collectible ability flag. Supports dash, roll, blessing and the two brother
## weapon placeholder flags; double jump is cut and always rejected. Hides
## itself when the ability is already owned.

@export_enum("dash", "roll", "blessing", "brother_weapon_1", "brother_weapon_2", "climbing_gear") var ability: String = "dash"
@export var color := Color(0.45, 0.85, 0.95, 1.0)
@export var bob_height := 5.0
@export var bob_speed := 3.0

signal collected(ability_id: String)

var _collected := false
var _age := 0.0
@onready var _visual: Node2D = $Visual

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	add_to_group("ability_pickups")
	if ability == "double_jump" or not GameState.ABILITY_NAMES.has(ability) or GameState.has_ability(ability):
		_disable()
		return
	body_entered.connect(_try_collect)
	$Visual/ColorRect.color = color
	$Visual/Core.color = color.lightened(0.55)

func _physics_process(delta: float) -> void:
	if _collected:
		return
	_age += delta
	_visual.position.y = sin(_age * bob_speed) * bob_height
	for body in get_overlapping_bodies():
		_try_collect(body)

func _try_collect(body: Node2D) -> void:
	if _collected or body == null or not is_instance_valid(body) or not body.is_in_group("player"):
		return
	if body.has_method("is_alive") and not body.call("is_alive"):
		return
	if ability == "double_jump" or not GameState.unlock_ability(ability):
		return
	if body.has_method("refresh_unlocks"):
		body.call("refresh_unlocks")
	_collected = true
	VfxHelper.hit_spark(_vfx_parent(), global_position, color, true)
	Toast.show_toast(_vfx_parent(), _label_text())
	collected.emit(ability)
	queue_free()

func _disable() -> void:
	monitoring = false
	set_physics_process(false)
	visible = false

func _label_text() -> String:
	match ability:
		"dash":
			return "Dash unlocked"
		"roll":
			return "Roll unlocked"
		"blessing":
			return "Blessing received"
		"brother_weapon_1":
			return "Brother's Weapon I"
		"brother_weapon_2":
			return "Brother's Weapon II"
		"climbing_gear":
			return "Climbing Gear — Wall Slide & Wall Jump"
	return ""

func _vfx_parent() -> Node:
	var tree := get_tree()
	if tree != null and tree.current_scene != null:
		return tree.current_scene
	return get_parent()
