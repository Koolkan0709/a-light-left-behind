extends CanvasLayer

## Persistent pause overlay (autoload scene). Toggles with Esc or Start,
## pauses the scene tree, and never touches Engine.time_scale itself: hit-stop
## is cancelled through SceneTransition so it stays the single time-scale owner.

const TITLE_SCENE_PATH := "res://scenes/title_screen.tscn"

@onready var _resume_button: Button = $Root/Center/Panel/ResumeButton
@onready var _restart_button: Button = $Root/Center/Panel/RestartButton
@onready var _settings_button: Button = $Root/Center/Panel/SettingsButton
@onready var _controls_button: Button = $Root/Center/Panel/ControlsButton
@onready var _title_button: Button = $Root/Center/Panel/TitleButton
@onready var _settings_panel: SettingsPanel = $Root/Center/Panel/SettingsPanel
@onready var _controls_label: Label = $Root/Center/Panel/ControlsLabel

var _open := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_resume_button.pressed.connect(close_pause)
	_restart_button.pressed.connect(_on_restart_pressed)
	_settings_button.pressed.connect(_on_settings_pressed)
	_controls_button.pressed.connect(_on_controls_pressed)
	_title_button.pressed.connect(_on_title_pressed)
	for button in [_resume_button, _restart_button, _settings_button, _controls_button, _title_button]:
		button.pressed.connect(_play_ui_click)

func _play_ui_click() -> void:
	AudioManager.play_sfx("ui_click")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if _open:
			get_viewport().set_input_as_handled()
			close_pause()
		elif _can_pause():
			get_viewport().set_input_as_handled()
			open_pause()
	elif _open and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_pause()

func _can_pause() -> bool:
	var tree := get_tree()
	if tree == null or tree.current_scene == null:
		return false
	if tree.current_scene.scene_file_path == TITLE_SCENE_PATH:
		return false
	return tree.get_first_node_in_group("player") != null

func is_open() -> bool:
	return _open

func open_pause() -> void:
	if _open or not _can_pause():
		return
	_open = true
	SceneTransition.cancel_hitstop()
	get_tree().paused = true
	visible = true
	_settings_panel.visible = false
	_controls_label.visible = false
	_resume_button.grab_focus()

func close_pause() -> void:
	if not _open:
		return
	_open = false
	visible = false
	if get_tree() != null:
		get_tree().paused = false

func _on_restart_pressed() -> void:
	if SceneTransition.is_busy():
		return
	close_pause()
	SceneTransition.request_respawn(0.0)

func _on_settings_pressed() -> void:
	_settings_panel.visible = not _settings_panel.visible
	if _settings_panel.visible:
		_controls_label.visible = false
		_settings_panel.focus_first()

func _on_controls_pressed() -> void:
	_controls_label.visible = not _controls_label.visible
	if _controls_label.visible:
		_settings_panel.visible = false

func _on_title_pressed() -> void:
	if SceneTransition.is_busy():
		return
	close_pause()
	var player := get_tree().get_first_node_in_group("player")
	SceneTransition.travel_to(TITLE_SCENE_PATH, "", player)

func _exit_tree() -> void:
	if _open and get_tree() != null:
		get_tree().paused = false
