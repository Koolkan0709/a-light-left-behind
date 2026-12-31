class_name GuardianTellPainter
extends Node2D

## Draws the Guardian's attack tells in world space: the lane a chain will
## travel, the spot a leap will land on, and so on. Each box is a Dictionary
## {"rect": Rect2 (world pixels), "color": Color}. Visual only.

var boxes: Array = []
var _t := 0.0

func set_boxes(new_boxes: Array) -> void:
	if boxes.is_empty() and new_boxes.is_empty():
		return
	boxes = new_boxes
	queue_redraw()

func _process(delta: float) -> void:
	if boxes.is_empty():
		return
	_t += delta
	queue_redraw()

func _draw() -> void:
	var pulse := 0.72 + 0.28 * sin(_t * 13.0)
	for box in boxes:
		var rect: Rect2 = box["rect"]
		var c: Color = box["color"]
		draw_rect(rect, Color(c.r, c.g, c.b, c.a * pulse), true)
		draw_rect(rect, Color(minf(c.r + 0.2, 1.0), minf(c.g + 0.2, 1.0), minf(c.b + 0.2, 1.0), minf(c.a * 2.4, 0.95)), false, 3.0)
