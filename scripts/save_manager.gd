extends Node

## Atomic JSON save/load around GameState. Saves are refused while a transition
## is running, the player is dead or a sandbox shortcut is active, so
## checkpoints never capture half-finished or sandbox state. Corrupt files are
## quarantined instead of crashing the load.
##
## Settings (volumes, screen shake) live in their own small file so they are
## kept the moment they change and are in force from the title screen onward.
## The save slot still carries a copy for older saves; the settings file wins.

const DEFAULT_SAVE_PATH := "user://save_slot_0.json"
const DEFAULT_SETTINGS_PATH := "user://settings.json"
const SETTINGS_VERSION := 1

var save_path := DEFAULT_SAVE_PATH
var settings_path := DEFAULT_SETTINGS_PATH

var _settings_autosave := true
var _settings_dirty := false
var _applying_settings := false

func _ready() -> void:
	# Test runs must neither read nor overwrite the player's own settings.
	_settings_autosave = not _is_test_run()
	if _settings_autosave:
		load_settings()
	if not GameState.settings_changed.is_connected(_on_settings_changed):
		GameState.settings_changed.connect(_on_settings_changed)

func _exit_tree() -> void:
	if GameState.settings_changed.is_connected(_on_settings_changed):
		GameState.settings_changed.disconnect(_on_settings_changed)

func _is_test_run() -> bool:
	for arg in OS.get_cmdline_args():
		if arg.begins_with("res://tests/"):
			return true
	return false

func _tmp_path() -> String:
	return save_path + ".tmp"

func has_save() -> bool:
	return FileAccess.file_exists(save_path)

func can_save() -> bool:
	if SceneTransition.is_busy() or SceneTransition.shortcut_unlock_all:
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
	return _write_json(save_path, GameState.to_dict())

## Writes only the health into an existing save, as soon as it changes, so closing
## the game cannot undo damage. Checkpoint and progress stay as last saved.
func save_hp() -> bool:
	if SceneTransition.shortcut_unlock_all:
		return false
	# Test runs must never touch the player's own save slot.
	if save_path == DEFAULT_SAVE_PATH and _is_test_run():
		return false
	if not has_save():
		return false
	var data: Variant = _read_json(save_path)
	if not (data is Dictionary):
		return false
	(data as Dictionary)["hp"] = GameState.current_hp
	return _write_json(save_path, data as Dictionary)

func load_game() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var data: Variant = _read_json(save_path)
	_applying_settings = true
	var ok := data is Dictionary and GameState.from_dict(data as Dictionary)
	if ok and (_settings_autosave or settings_path != DEFAULT_SETTINGS_PATH) and FileAccess.file_exists(settings_path):
		# The settings file is newer than the copy inside the save slot.
		_apply_settings_file()
	_applying_settings = false
	if ok and _settings_autosave and not FileAccess.file_exists(settings_path):
		# A save from before settings had their own file: carry its volumes over.
		save_settings()
	if not ok:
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

# --- Settings -----------------------------------------------------------------

func save_settings() -> bool:
	return _write_json(settings_path, {
		"version": SETTINGS_VERSION,
		"audio": {
			"master": GameState.audio_master,
			"sfx": GameState.audio_sfx,
			"music": GameState.audio_music,
			"screen_shake": GameState.screen_shake,
		},
	})

## Reads the settings file into GameState. Returns false when there is none or it is unreadable.
func load_settings() -> bool:
	if not FileAccess.file_exists(settings_path):
		return false
	_applying_settings = true
	var ok := _apply_settings_file()
	_applying_settings = false
	return ok

func _apply_settings_file() -> bool:
	var data: Variant = _read_json(settings_path)
	if not (data is Dictionary) or int((data as Dictionary).get("version", -1)) != SETTINGS_VERSION:
		return false
	var audio: Variant = (data as Dictionary).get("audio", {})
	if not (audio is Dictionary):
		return false
	var a: Dictionary = audio
	GameState.set_setting("audio_master", float(a.get("master", GameState.audio_master)))
	GameState.set_setting("audio_sfx", float(a.get("sfx", GameState.audio_sfx)))
	GameState.set_setting("audio_music", float(a.get("music", GameState.audio_music)))
	GameState.set_setting("screen_shake", float(a.get("screen_shake", GameState.screen_shake)))
	return true

func _on_settings_changed() -> void:
	if not _settings_autosave or _applying_settings or _settings_dirty:
		return
	# Several sliders can move in one frame; write once.
	_settings_dirty = true
	_flush_settings.call_deferred()

func _flush_settings() -> void:
	_settings_dirty = false
	save_settings()

# --- File helpers -------------------------------------------------------------

func _write_json(path: String, data: Dictionary) -> bool:
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.flush()
	file.close()
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))
	if err != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
		return false
	return true

func _read_json(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		return null
	return json.data

func _quarantine_corrupt() -> void:
	DirAccess.rename_absolute(ProjectSettings.globalize_path(save_path), ProjectSettings.globalize_path(save_path + ".corrupt"))
