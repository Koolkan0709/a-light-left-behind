class_name BreakableProp
extends StaticBody2D

## Targetable crate on collision layer 1 + 3 (solid world + player_attack
## target). Breaks in a few hits, bursts diegetically and drops an optional
## heal or stamina orb.

@export var max_hp := 2
@export var pickup_type := "none"  # "none" | "heal" | "stamina"
@export var pickup_amount := 1
@export var pickup_color := Color(0.45, 0.95, 0.55, 1.0)
@export var flash_duration := 0.06
@export var break_shake := 0.22
@export var break_hitstop := 0.045
@export var debris_color := Color(0.62, 0.46, 0.28, 1.0)

signal broken

var hp := 0
var _broken := false
var _flash_timer := 0.0
var _visual: CharacterVisual

func _ready() -> void:
	hp = max_hp
	_visual = get_node_or_null("Visual") as CharacterVisual
	set_physics_process(false)
	_update_wear()

func take_damage(amount: int, _knockback_x := 0.0, is_heavy := false) -> bool:
	if _broken or amount <= 0:
		return false
	hp = maxi(hp - amount, 0)
	_flash_timer = flash_duration
	set_physics_process(true)
	if _visual != null:
		_visual.set_flash(true)
		_visual.set_damage_wear(float(hp) / float(maxi(max_hp, 1)))
	VfxHelper.hit_spark(_vfx_parent(), global_position, debris_color.lightened(0.3), is_heavy)
	if hp <= 0:
		_break()
	return true

func _physics_process(delta: float) -> void:
	_flash_timer = maxf(_flash_timer - delta, 0.0)
	if _flash_timer <= 0.0:
		if not _broken and _visual != null:
			_visual.set_flash(false)
		set_physics_process(false)

func _break() -> void:
	if _broken:
		return
	_broken = true
	VfxHelper.death_burst(_vfx_parent(), global_position, debris_color)
	SceneTransition.hit_stop(break_hitstop, 0.05)
	var player := get_tree().get_first_node_in_group("player")
	if player != null and is_instance_valid(player):
		var cam := player.get_node_or_null("Camera2D") as CameraFeedback
		if cam != null:
			cam.add_trauma(break_shake)
	call_deferred("_spawn_pickup")
	broken.emit()
	if _visual != null:
		_visual.visible = false
	set_deferred("collision_layer", 0)
	var shape := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape != null:
		shape.set_deferred("disabled", true)
	call_deferred("queue_free")

func _spawn_pickup() -> void:
	if pickup_type == "none" or pickup_type.is_empty():
		return
	var parent := _vfx_parent()
	if parent == null:
		return
	var orb := PickupOrb.new()
	orb.pickup_type = pickup_type
	orb.amount = pickup_amount
	orb.color = pickup_color
	parent.add_child(orb)
	orb.global_position = global_position + Vector2(0.0, -6.0)
	orb.reset_physics_interpolation()

func _update_wear() -> void:
	if _visual != null:
		_visual.set_damage_wear(float(hp) / float(maxi(max_hp, 1)))

func _vfx_parent() -> Node:
	var tree := get_tree()
	if tree != null and tree.current_scene != null:
		return tree.current_scene
	return get_parent()
