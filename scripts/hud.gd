extends CanvasLayer

@export var low_hp_threshold := 0.3
@export var hp_bar_width := 360.0
@export var stamina_bar_width := 300.0

@onready var _hp_fill: ColorRect = $Root/TopLeft/HpBar/Fill
@onready var _hp_label: Label = $Root/TopLeft/HpBar/HpLabel
@onready var _stamina_bar: Control = $Root/TopLeft/StaminaBar
@onready var _stamina_fill: ColorRect = $Root/TopLeft/StaminaBar/Fill
@onready var _low_overlay: ColorRect = $Root/LowHpOverlay

var _player: Player
var _low_hp := false
var _pulse_t := 0.0

func _ready() -> void:
	_player = get_parent() as Player
	if _player == null:
		return
	_player.hp_changed.connect(_on_hp_changed)
	_player.stamina_changed.connect(_on_stamina_changed)
	GameState.settings_changed.connect(_apply_settings)
	set_process(false)
	_on_hp_changed(_player.hp, _player.max_hp)
	_on_stamina_changed(_player.stamina, _player.max_stamina)
	_apply_settings()

func _apply_settings() -> void:
	if _stamina_bar != null:
		_stamina_bar.visible = GameState.show_stamina

func _on_hp_changed(current: int, maximum: int) -> void:
	var ratio := clampf(float(current) / float(maximum), 0.0, 1.0) if maximum > 0 else 0.0
	_hp_fill.size = Vector2(hp_bar_width * ratio, _hp_fill.size.y)
	_hp_label.text = "HP %d / %d" % [current, maximum]
	_low_hp = maximum > 0 and current > 0 and ratio <= low_hp_threshold
	set_process(_low_hp)
	if not _low_hp:
		_low_overlay.color.a = 0.0
		_pulse_t = 0.0

func _on_stamina_changed(current: float, maximum: float) -> void:
	var ratio := clampf(current / maxf(maximum, 0.001), 0.0, 1.0)
	_stamina_fill.size = Vector2(stamina_bar_width * ratio, _stamina_fill.size.y)

func _process(delta: float) -> void:
	if not _low_hp:
		return
	_pulse_t += delta
	_low_overlay.color.a = 0.11 + 0.05 * (0.5 + 0.5 * sin(_pulse_t * 4.2))

func _exit_tree() -> void:
	if GameState.settings_changed.is_connected(_apply_settings):
		GameState.settings_changed.disconnect(_apply_settings)
