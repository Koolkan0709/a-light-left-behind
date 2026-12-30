extends Area2D

@export_file("*.tscn") var target_scene: String
@export var target_spawn_id := ""
@export var locked := false
@export var locked_visual: CanvasItem
## Optional GameState channel that unlocks this doorway when active (e.g. a boss victory flag).
@export var unlock_channel := ""

var _triggered := false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	if not unlock_channel.is_empty():
		GameState.channel_changed.connect(_on_unlock_channel_changed)
		if GameState.is_channel_active(unlock_channel):
			locked = false
	_sync_locked_visual()

func _on_unlock_channel_changed(channel_name: String, active: bool) -> void:
	if channel_name == unlock_channel and active:
		set_locked(false)

func set_locked(value: bool) -> void:
	locked = value
	_sync_locked_visual()
	if not locked and is_inside_tree():
		call_deferred("_try_overlapping_player")

func _sync_locked_visual() -> void:
	if locked_visual != null and is_instance_valid(locked_visual):
		locked_visual.visible = locked

func _try_overlapping_player() -> void:
	if locked or _triggered or not is_inside_tree():
		return
	for body in get_overlapping_bodies():
		if body is Node2D and (body as Node2D).is_in_group("player"):
			_on_body_entered(body as Node2D)
			return

func _on_body_entered(body: Node2D) -> void:
	if locked or _triggered or target_scene.is_empty() or not body.is_in_group("player"):
		return
	if SceneTransition.is_busy():
		return
	if body.has_method("is_alive") and not body.call("is_alive"):
		return
	_triggered = true
	_travel(body)

func _travel(body: Node2D) -> void:
	var ok: bool = await SceneTransition.travel_to(target_scene, target_spawn_id, body)
	if not ok and is_inside_tree():
		_triggered = false
