class_name SettingsPanel
extends VBoxContainer

## Shared settings controls for the pause menu and title screen. Reads and
## writes GameState directly so values survive save/load.

@onready var _master: HSlider = $MasterRow/Slider
@onready var _sfx: HSlider = $SfxRow/Slider
@onready var _music: HSlider = $MusicRow/Slider
@onready var _shake: HSlider = $ShakeRow/Slider
@onready var _stamina: CheckBox = $StaminaRow/Toggle

func _ready() -> void:
	_master.value_changed.connect(func(v: float) -> void: GameState.set_setting("audio_master", v))
	_sfx.value_changed.connect(func(v: float) -> void: GameState.set_setting("audio_sfx", v))
	_music.value_changed.connect(func(v: float) -> void: GameState.set_setting("audio_music", v))
	_shake.value_changed.connect(func(v: float) -> void: GameState.set_setting("screen_shake", v))
	_stamina.toggled.connect(func(on: bool) -> void: GameState.set_setting("show_stamina", on))
	GameState.settings_changed.connect(_sync_from_state)
	_sync_from_state()

func focus_first() -> void:
	_master.grab_focus()

func _sync_from_state() -> void:
	_master.set_value_no_signal(GameState.audio_master)
	_sfx.set_value_no_signal(GameState.audio_sfx)
	_music.set_value_no_signal(GameState.audio_music)
	_shake.set_value_no_signal(GameState.screen_shake)
	_stamina.set_pressed_no_signal(GameState.show_stamina)
