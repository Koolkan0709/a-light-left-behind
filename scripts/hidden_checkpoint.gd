class_name HiddenCheckpoint
extends Area2D

## Invisible save point: touching it stores where the player returns after
## death. It shows no message, heals nothing and keeps cleared fights cleared.

@export var checkpoint_id := "Hidden"
@export var respawn_offset := Vector2(0.0, -42.0)

signal activated(id: String)

var _player_inside := false

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player") or _player_inside:
		return
	_player_inside = true
	_try_activate.call_deferred(body)

func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_inside = false

func _try_activate(body: Node2D) -> void:
	if not is_instance_valid(body):
		return
	if body.has_method("is_alive") and not bool(body.call("is_alive")):
		return
	if not SaveManager.can_save():
		return
	var scene_path := _scene_path()
	if GameState.checkpoint_id == checkpoint_id and GameState.checkpoint_scene == scene_path:
		SceneTransition.entry_spawn_id = checkpoint_id
		return
	var saved: bool = SaveManager.save_checkpoint(scene_path, checkpoint_id, global_position + respawn_offset)
	if saved:
		SceneTransition.entry_spawn_id = checkpoint_id
		activated.emit(checkpoint_id)

func _scene_path() -> String:
	var tree := get_tree()
	if tree != null and tree.current_scene != null:
		return tree.current_scene.scene_file_path
	return ""
