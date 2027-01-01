extends Control

## Minimalist title flow: Continue (when a save exists), New Game, Arena
## Shortcut, Settings and Quit. Main scene; New Game starts in the brother's house.

const ARENA_SCENE := "res://scenes/boss_arena_test.tscn"
const START_SCENE := "res://scenes/world/brother_house.tscn"

@onready var _continue_button: Button = $Center/Panel/ContinueButton
@onready var _new_game_button: Button = $Center/Panel/NewGameButton
@onready var _arena_button: Button = $Center/Panel/ArenaButton
@onready var _settings_button: Button = $Center/Panel/SettingsButton
@onready var _quit_button: Button = $Center/Panel/QuitButton
@onready var _settings_panel: SettingsPanel = $Center/Panel/SettingsPanel
@onready var _status_label: Label = $Center/Panel/StatusLabel

func _ready() -> void:
	get_tree().paused = false
	SceneTransition.shortcut_unlock_all = false
	AudioManager.play_music("title")
	_continue_button.disabled = not SaveManager.has_save()
	_continue_button.pressed.connect(_on_continue_pressed)
	_new_game_button.pressed.connect(_on_new_game_pressed)
	_arena_button.pressed.connect(_on_arena_pressed)
	_settings_button.pressed.connect(_on_settings_pressed)
	_quit_button.pressed.connect(func() -> void: get_tree().quit())
	for button in [_continue_button, _new_game_button, _arena_button, _settings_button, _quit_button]:
		button.pressed.connect(_play_ui_click)
	_settings_panel.visible = false
	_status_label.text = ""
	if _continue_button.disabled:
		_new_game_button.grab_focus()
	else:
		_continue_button.grab_focus()

func _play_ui_click() -> void:
	AudioManager.play_sfx("ui_click")

func _on_continue_pressed() -> void:
	if SceneTransition.is_busy():
		return
	if not SaveManager.load_game():
		_continue_button.disabled = true
		_status_label.text = "Save file unreadable. Start a New Game."
		_new_game_button.grab_focus()
		return
	SceneTransition.shortcut_unlock_all = false
	# Resume with the health the run was left with (-1 in older saves = full).
	SceneTransition.store_player_stats(GameState.current_hp)
	var scene_path := GameState.checkpoint_scene
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		scene_path = START_SCENE
	SceneTransition.travel_to(scene_path, GameState.checkpoint_id, null)

func _on_new_game_pressed() -> void:
	if SceneTransition.is_busy():
		return
	GameState.reset_to_new_game()
	SaveManager.delete_save()
	SceneTransition.shortcut_unlock_all = false
	SceneTransition.restore_full_stats()
	SceneTransition.travel_to(START_SCENE, "", null)

func _on_arena_pressed() -> void:
	if SceneTransition.is_busy():
		return
	SceneTransition.shortcut_unlock_all = true
	SceneTransition.restore_full_stats()
	SceneTransition.travel_to(ARENA_SCENE, "", null)

func _on_settings_pressed() -> void:
	_settings_panel.visible = not _settings_panel.visible
	if _settings_panel.visible:
		_settings_panel.focus_first()
