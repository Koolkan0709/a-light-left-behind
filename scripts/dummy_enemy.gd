class_name DummyEnemy
extends EnemyBase

## Stationary training target. Inherits HP, flash, knockback multiplier,
## contact damage (per-instance @export contact_damage), HP bar and respawn.

func _physics_process(delta: float) -> void:
	if _dead:
		_tick_respawn(delta)
		return
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	_tick_flash(delta)
	_tick_contact_damage()
