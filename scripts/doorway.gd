extends Area2D

@export_file("*.tscn") var target_scene: String
@export var target_spawn_id := ""

var _triggered := false

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if _triggered or target_scene.is_empty() or not body.is_in_group("player"):
		return
	if SceneTransition.is_busy():
		return
	if body.has_method("is_alive") and not body.call("is_alive"):
		return
	_triggered = true
	_travel(body)

func _travel(body: Node2D) -> void:
	var ok: bool = await SceneTransition.travel_to(target_scene, target_spawn_id, body)
	if not ok and is_inside_tree():
		_triggered = false
