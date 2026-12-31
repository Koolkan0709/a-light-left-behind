extends Area2D

## Hazard trigger. Default mode damages + knocks the player away.
## DAMAGE_TELEPORT adds a brief fade and moves the player to respawn_marker
## (for void-like hazards); respawn_marker stays optional.

enum Mode { DAMAGE_KNOCKBACK, DAMAGE_TELEPORT }

@export var mode: Mode = Mode.DAMAGE_KNOCKBACK
@export var damage := 2
@export var knockback := 520.0
@export var knockback_lift := -420.0
@export var respawn_marker: Marker2D

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _physics_process(_delta: float) -> void:
	# Entering is handled by the signal; this catches a player who stays inside
	# once their hurt i-frames run out. Teleport traps move the player away themselves.
	if mode != Mode.DAMAGE_KNOCKBACK or SceneTransition.is_busy():
		return
	for body in get_overlapping_bodies():
		if body.is_in_group("player"):
			_trigger(body as Node2D)

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_trigger.call_deferred(body)

func _trigger(body: Node2D) -> void:
	if not is_instance_valid(body) or SceneTransition.is_busy():
		return
	if body.has_method("is_alive") and not body.call("is_alive"):
		return
	var dx := body.global_position.x - global_position.x
	var dir := signf(dx)
	if is_zero_approx(dir):
		var facing: float = body.call("get_facing") if body.has_method("get_facing") else 1.0
		dir = -facing if not is_zero_approx(facing) else 1.0
	body.call("take_damage", damage, Vector2(dir * knockback, knockback_lift))
	if mode == Mode.DAMAGE_TELEPORT and respawn_marker != null:
		var alive: bool = body.call("is_alive") if body.has_method("is_alive") else true
		if alive:
			SceneTransition.teleport_player(body, respawn_marker.global_position)
