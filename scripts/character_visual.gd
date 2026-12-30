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
@export_range(0.0, 1.0) var wear_darken := 0.55
@export var crack_color := Color(0.05, 0.05, 0.06, 0.9)

var _rect: ColorRect
var _parts: Array[ColorRect] = []
var _part_bases: Array[Color] = []
var _cracks: Array[ColorRect] = []
var _flash := false
var _tint := Color.WHITE
var _alpha := 1.0
var _wear := 0.0
var _pose_scale := Vector2.ONE
var _pose_offset := Vector2.ZERO
var _crouching := false
var _facing := 1.0
var _base_scale := Vector2.ONE
var _base_position := Vector2.ZERO

func _ready() -> void:
	_base_scale = scale
	_base_position = position
	_collect_parts()
	_ensure_cracks()
	_apply()

func _collect_parts() -> void:
	_parts.clear()
	_part_bases.clear()
	for child in get_children():
		if child is ColorRect:
			var cr := child as ColorRect
			_parts.append(cr)
			_part_bases.append(cr.color)
	_rect = get_node_or_null("ColorRect") as ColorRect
	if _rect == null and not _parts.is_empty():
		_rect = _parts[0]

func _ensure_cracks() -> void:
	if not _cracks.is_empty():
		return
	for i in 3:
		var crack := ColorRect.new()
		crack.name = "WearCrack%d" % i
		crack.color = crack_color
		crack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crack.visible = false
		add_child(crack)
		_cracks.append(crack)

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

## hp_ratio 0..1: below 0.5 darkens the body and reveals cracks.
func set_damage_wear(hp_ratio: float) -> void:
	_wear = clampf((0.5 - hp_ratio) / 0.5, 0.0, 1.0)
	_apply_color()
	_update_cracks()

func get_damage_wear() -> float:
	return _wear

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
	_update_cracks()

func reset_visual() -> void:
	_flash = false
	_tint = Color.WHITE
	_alpha = 1.0
	_wear = 0.0
	_pose_scale = Vector2.ONE
	_pose_offset = Vector2.ZERO
	_facing = 1.0
	_crouching = false
	if _rect != null:
		_rect.size = stand_rect_size
		_rect.position = stand_rect_pos
	_apply_transform()
	_apply_color()
	_update_cracks()

func _apply() -> void:
	set_placeholder_crouch(_crouching)
	_apply_transform()
	_apply_color()
	_update_cracks()

func _apply_color() -> void:
	for i in _parts.size():
		var part := _parts[i]
		if not is_instance_valid(part):
			continue
		if _flash:
			part.color = flash_color
		else:
			part.color = _part_bases[i].darkened(wear_darken * _wear)
	modulate = Color(_tint.r, _tint.g, _tint.b, _alpha)

func _update_cracks() -> void:
	if _rect == null or _cracks.is_empty():
		return
	var show := _wear > 0.05
	var origin := _rect.position
	var s := _rect.size
	var offsets := [
		Vector2(0.28, 0.18), Vector2(0.58, 0.34), Vector2(0.42, 0.62),
	]
	var lengths := [0.30, 0.42, 0.26]
	for i in _cracks.size():
		var crack := _cracks[i]
		crack.visible = show
		if not show:
			continue
		var rel: Vector2 = offsets[i]
		crack.position = origin + Vector2(s.x * rel.x, s.y * rel.y)
		crack.size = Vector2(3.0 + 2.0 * _wear, s.y * float(lengths[i]))
		crack.rotation = 0.24 * (1.0 if i % 2 == 0 else -1.0)
		crack.color = Color(crack_color.r, crack_color.g, crack_color.b, clampf(crack_color.a * (0.45 + 0.55 * _wear), 0.0, 1.0))

func _apply_transform() -> void:
	scale = Vector2(_base_scale.x * _pose_scale.x * _facing, _base_scale.y * _pose_scale.y)
	position = _base_position + _pose_offset
