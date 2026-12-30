extends Node

## Atomic JSON save/load around GameState. Saves are refused while a transition
## is running or the player is dead, so checkpoints never capture half-finished
## state. Corrupt files are quarantined instead of crashing the load.

const DEFAULT_SAVE_PATH := "user://save_slot_0.json"

var save_path := DEFAULT_SAVE_PATH

func _tmp_path() -> String:
	return save_path + ".tmp"

func has_save() -> bool:
	return FileAccess.file_exists(save_path)

func can_save() -> bool:
	if SceneTransition.is_busy():
		return false
	var tree := get_tree()
	if tree != null:
		for node in tree.get_nodes_in_group("player"):
			if node.has_method("is_alive") and not bool(node.call("is_alive")):
				return false
	return true

func save_game() -> bool:
	if not can_save():
		return false
	var file := FileAccess.open(_tmp_path(), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(GameState.to_dict(), "\t"))
	file.flush()
	file.close()
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(_tmp_path()), ProjectSettings.globalize_path(save_path))
	if err != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_tmp_path()))
		return false
	return true

func load_game() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var file := FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return false
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	var parse_err := json.parse(text)
	if parse_err != OK or not (json.data is Dictionary) or not GameState.from_dict(json.data as Dictionary):
		_quarantine_corrupt()
		return false
	return true

func save_checkpoint(scene_path: String, checkpoint_id: String, position: Vector2) -> bool:
	if not can_save():
		return false
	GameState.checkpoint_scene = scene_path
	GameState.checkpoint_id = checkpoint_id
	GameState.checkpoint_position = position
	return save_game()

func delete_save() -> void:
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

func _quarantine_corrupt() -> void:
	DirAccess.rename_absolute(ProjectSettings.globalize_path(save_path), ProjectSettings.globalize_path(save_path + ".corrupt"))
