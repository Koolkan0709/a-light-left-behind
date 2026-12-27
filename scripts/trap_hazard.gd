extends Area2D

@export var respawn_marker: Marker2D

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player") or respawn_marker == null:
		return
	_respawn_player.call_deferred(body)

func _respawn_player(body: Node2D) -> void:
	if not is_instance_valid(body):
		return
	body.global_position = respawn_marker.global_position
	if body is CharacterBody2D:
		body.velocity = Vector2.ZERO
	var cam := body.get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.reset_smoothing()
