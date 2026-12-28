extends Area2D

@export_file("*.tscn") var target_scene: String
@export var target_spawn_id := ""

var _triggered := false

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if _triggered or target_scene.is_empty() or not body.is_in_group("player"):
		return
	_triggered = true
	SceneTransition.next_spawn_id = target_spawn_id
	get_tree().change_scene_to_file.call_deferred(target_scene)
