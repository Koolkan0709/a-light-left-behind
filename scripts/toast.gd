class_name Toast
extends RefCounted

## Non-blocking bottom-centre message. Parented to the current scene so it dies
## with room changes and never pauses or captures input.

static func show_toast(parent: Node, text: String, duration := 1.4) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var old := parent.get_node_or_null("Toast")
	if old != null:
		parent.remove_child(old)
		old.queue_free()
	var layer := CanvasLayer.new()
	layer.layer = 40
	layer.name = "Toast"
	parent.add_child(layer)
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(0.95, 0.88, 0.72, 1.0))
	label.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.04, 0.9))
	label.add_theme_constant_override("outline_size", 5)
	layer.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	label.offset_left = -260.0
	label.offset_right = 260.0
	label.offset_top = -150.0
	label.offset_bottom = -110.0
	var tween := layer.create_tween()
	tween.set_ignore_time_scale(true)
	tween.tween_interval(duration)
	tween.tween_property(label, "modulate:a", 0.0, 0.35)
	tween.tween_callback(layer.queue_free)
