class_name EnemyBase
extends CharacterBody2D

## Shared enemy foundation: HP, take_damage, per-enemy knockback scaling,
## hit flash, contact damage polling and optional respawn.
## No floating HP bars: damage reads through diegetic feedback only.
## Subclasses own movement/AI and call the tick helpers from _physics_process.

@export_group("Vitals")
@export var max_hp := 5
@export var knockback_multiplier := 1.0

@export_group("Motion")
@export var gravity := 2940.0
@export var knockback_friction := 2400.0

@export_group("Hit Feedback")
@export var flash_duration := 0.08

@export_group("Contact Damage")
@export var contact_damage := 0
@export var contact_knockback := 520.0
@export var contact_lift := -320.0

@export_group("Respawn")
## 0 = stays dead until the room reloads; >0 = respawns at spawn point after delay.
@export var respawn_delay := 0.0

signal hp_changed(current: int, maximum: int)
signal died

var hp: int = 0
var _dead := false

var _flash_timer := 0.0
var _respawn_timer := 0.0
var _spawn_position := Vector2.ZERO
var _visual: CharacterVisual
var _contact_hitbox: Area2D
var _collision_shape: CollisionShape2D

func _ready() -> void:
	add_to_group("enemies")
	hp = max_hp
	_spawn_position = global_position
	_visual = get_node_or_null("Visual") as CharacterVisual
	_contact_hitbox = get_node_or_null("ContactHitbox") as Area2D
	_collision_shape = get_node_or_null("CollisionShape2D") as CollisionShape2D
	_set_contact_active(contact_damage > 0)

func is_dead() -> bool:
	return _dead

## is_heavy marks heavy attacks so subclasses can apply a stronger stagger break.
func take_damage(amount: int, knockback_x: float, is_heavy := false) -> bool:
	if _dead or amount <= 0:
		return false
	hp = maxi(hp - amount, 0)
	velocity.x = knockback_x * knockback_multiplier * (1.25 if is_heavy else 1.0)
	if flash_duration > 0.0:
		_flash_timer = flash_duration
		if _visual != null:
			_visual.set_flash(true)
	hp_changed.emit(hp, max_hp)
	if hp <= 0:
		_die()
	return true

func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravity * delta

func _tick_flash(delta: float) -> void:
	if _flash_timer <= 0.0:
		return
	_flash_timer = maxf(_flash_timer - delta, 0.0)
	if _flash_timer <= 0.0 and _visual != null:
		_visual.set_flash(false)

func _tick_contact_damage() -> void:
	if _dead or contact_damage <= 0 or _contact_hitbox == null:
		return
	for body in _contact_hitbox.get_overlapping_bodies():
		if not body.has_method("take_damage") or not body.has_method("is_alive"):
			continue
		if not body.call("is_alive"):
			continue
		var dir := signf(body.global_position.x - global_position.x)
		if is_zero_approx(dir):
			dir = 1.0
		if body.call("take_damage", contact_damage, Vector2(dir * contact_knockback, contact_lift)):
			break

func _tick_respawn(delta: float) -> void:
	if not _dead or respawn_delay <= 0.0:
		return
	_respawn_timer -= delta
	if _respawn_timer <= 0.0:
		_respawn()

func _die() -> void:
	if _dead:
		return
	_dead = true
	velocity = Vector2.ZERO
	_flash_timer = 0.0
	if _visual != null:
		_visual.set_flash(false)
		_visual.visible = false
	_set_contact_active(false)
	if _collision_shape != null:
		_collision_shape.set_deferred("disabled", true)
	died.emit()
	if respawn_delay > 0.0:
		_respawn_timer = respawn_delay

func _respawn() -> void:
	_dead = false
	hp = max_hp
	_respawn_timer = 0.0
	global_position = _spawn_position
	velocity = Vector2.ZERO
	if _visual != null:
		_visual.reset_visual()
		_visual.visible = true
	if _collision_shape != null:
		_collision_shape.set_deferred("disabled", false)
	_set_contact_active(contact_damage > 0)
	hp_changed.emit(hp, max_hp)

func _set_contact_active(active: bool) -> void:
	if _contact_hitbox != null:
		_contact_hitbox.set_deferred("monitoring", active)
