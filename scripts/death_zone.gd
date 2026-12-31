extends Area2D

## Visible pit hazard: costs the player 1 HP and returns them to their last
## stable ledge (Player.apply_death_zone_fall); at 0 HP it is a normal death.

func _physics_process(_delta: float) -> void:
	if SceneTransition.is_busy():
		return
	for body in get_overlapping_bodies():
		if not body.is_in_group("player"):
			continue
		if body.has_method("is_alive") and not bool(body.call("is_alive")):
			continue
		if body.has_method("apply_death_zone_fall"):
			body.call("apply_death_zone_fall")
		return
