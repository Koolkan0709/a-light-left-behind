extends Control

## Draws boss attack warning boxes above the surge darkness layer.
## Boxes are stored as world-space rects and mapped through the camera transform.
## Each box is {"rect": Rect2, "color": Color} with an optional "outline": false
## for soft glows (the Guardian's visor and its gathering orbs).

var boxes: Array = []

func set_boxes(new_boxes: Array) -> void:
	boxes = new_boxes
	queue_redraw()

func _draw() -> void:
	var xform := get_viewport().get_canvas_transform()
	for box in boxes:
		var rect: Rect2 = box["rect"]
		var top_left: Vector2 = xform * rect.position
		var bottom_right: Vector2 = xform * rect.end
		var screen_rect := Rect2(top_left, bottom_right - top_left)
		draw_rect(screen_rect, box["color"], true)
		if bool(box.get("outline", true)):
			draw_rect(screen_rect, Color(1.0, 0.86, 0.7, 0.9), false, 2.0)
