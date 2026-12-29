class_name CharacterVisual
extends Node2D

## Placeholder blockout visual controller. Gameplay scripts talk only to this
## node; swapping in the bone rig later means replacing this component, not
## combat/movement scripts.

@export var base_color := Color.WHITE
@export var flash_color := Color.WHITE
@export var stand_rect_size := Vector2(48, 84)
@export var stand_rect_pos := Vector2(-24, -43)
@export var crouch_rect_size := Vector2(48, 42)
@export var crouch_rect_pos := Vector2(-24, 0)

var _rect: ColorRect
var _flash := false
var _tint := Color.WHITE
var _alpha := 1.0
var _pose_scale := Vector2.ONE
var _pose_offset := Vector2.ZERO
var _crouching := false
var _facing := 1.0
var _base_scale := Vector2.ONE
var _base_position := Vector2.ZERO

func _ready() -> void:
	_rect = get_node_or_null("ColorRect") as ColorRect
	_base_scale = scale
	_base_position = position
	_apply()

func set_facing(dir: float) -> void:
	if is_zero_approx(dir):
		return
	_facing = signf(dir)
	_apply_transform()

func set_flash(active: bool) -> void:
	_flash = active
	_apply_color()

func set_tint(color: Color) -> void:
	_tint = color
	_apply_color()

func set_alpha(value: float) -> void:
	_alpha = clampf(value, 0.0, 1.0)
	_apply_color()

func set_pose(pose_scale: Vector2 = Vector2.ONE, pose_offset: Vector2 = Vector2.ZERO) -> void:
	_pose_scale = pose_scale
	_pose_offset = pose_offset
	_apply_transform()

func set_placeholder_crouch(active: bool) -> void:
	_crouching = active
	if _rect == null:
		return
	if _crouching:
		_rect.size = crouch_rect_size
		_rect.position = crouch_rect_pos
	else:
		_rect.size = stand_rect_size
		_rect.position = stand_rect_pos

func reset_visual() -> void:
	_flash = false
	_tint = Color.WHITE
	_alpha = 1.0
	_pose_scale = Vector2.ONE
	_pose_offset = Vector2.ZERO
	_facing = 1.0
	_crouching = false
	if _rect != null:
		_rect.size = stand_rect_size
		_rect.position = stand_rect_pos
	_apply_transform()
	_apply_color()

func _apply() -> void:
	set_placeholder_crouch(_crouching)
	_apply_transform()
	_apply_color()

func _apply_color() -> void:
	if _rect == null:
		return
	_rect.color = flash_color if _flash else base_color
	modulate = Color(_tint.r, _tint.g, _tint.b, _alpha)

func _apply_transform() -> void:
	scale = Vector2(_base_scale.x * _pose_scale.x * _facing, _base_scale.y * _pose_scale.y)
	position = _base_position + _pose_offset
