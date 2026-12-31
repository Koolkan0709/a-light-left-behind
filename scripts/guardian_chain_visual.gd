class_name GuardianChainVisual
extends Node2D

## Draws chains as rows of alternating links. Used for the bindings wrapped
## around the Guardian and for the chain it throws. Visual only: no collision.

@export var link_length := 20.0
@export var link_width := 11.0
@export var color := Color(0.25, 0.08, 0.32, 0.55)
@export var hole_color := Color(0.04, 0.03, 0.06, 0.85)

var _strands: Array[PackedVector2Array] = []

## Replaces every strand. Each strand is a polyline in this node's local space.
func set_strands(strands: Array[PackedVector2Array]) -> void:
	_strands = strands
	queue_redraw()

## One strand from a to b. sag > 0 lets the middle hang down by that many pixels.
func set_line(a: Vector2, b: Vector2, sag := 0.0) -> void:
	var pts := PackedVector2Array()
	var steps := 8 if sag > 0.5 else 1
	for i in steps + 1:
		var t := float(i) / float(steps)
		var p := a.lerp(b, t)
		if sag > 0.5:
			p.y += sag * 4.0 * t * (1.0 - t)
		pts.append(p)
	_strands = [pts]
	queue_redraw()

func clear() -> void:
	if _strands.is_empty():
		return
	_strands = []
	queue_redraw()

func has_chain() -> bool:
	return not _strands.is_empty()

func strand_count() -> int:
	return _strands.size()

func set_color(value: Color) -> void:
	if value == color:
		return
	color = value
	queue_redraw()

func _draw() -> void:
	for strand in _strands:
		_draw_strand(strand)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_strand(points: PackedVector2Array) -> void:
	if points.size() < 2:
		return
	var step := maxf(link_length * 0.78, 4.0)
	var index := 0
	var carried := 0.0
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var seg := b - a
		var seg_len := seg.length()
		if seg_len < 0.01:
			continue
		var dir := seg / seg_len
		var angle := dir.angle()
		var d := carried
		while d <= seg_len:
			_draw_link(a + dir * d, angle, index)
			index += 1
			d += step
		carried = d - seg_len

func _draw_link(at: Vector2, angle: float, index: int) -> void:
	draw_set_transform(at, angle, Vector2.ONE)
	var half_l := link_length * 0.5
	var half_w := link_width * 0.5
	if index % 2 == 0:
		# Link seen face-on: a ring.
		draw_rect(Rect2(-half_l, -half_w, link_length, link_width), color, true)
		draw_rect(Rect2(-half_l + 4.0, -half_w + 3.0, link_length - 8.0, link_width - 6.0), hole_color, true)
	else:
		# Link seen edge-on: a bar.
		draw_rect(Rect2(-half_l, -half_w * 0.45, link_length, link_width * 0.45), color.darkened(0.18), true)
