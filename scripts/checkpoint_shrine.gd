class_name CheckpointShrine
extends Area2D

## Diegetic lantern shrine: stepping into it heals HP, saves a
## checkpoint through SaveManager and shows a non-blocking "Saved" toast.

@export var checkpoint_id := "Shrine"
@export var respawn_offset := Vector2(-90.0, -42.0)
@export var halo_color := Color(1.0, 0.78, 0.42, 0.16)
@export var lit_color := Color(1.0, 0.86, 0.55, 1.0)
@export var dim_color := Color(0.62, 0.52, 0.38, 1.0)

signal activated(id: String)

var _lit := false
var _player_inside := false
var _age := 0.0
@onready var _halo: ColorRect = $Halo
@onready var _lamp: ColorRect = $Lamp

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_lit = GameState.checkpoint_id == checkpoint_id and GameState.checkpoint_scene == _scene_path()
	_apply_visual()

func _process(delta: float) -> void:
	_age += delta
	var pulse := 0.5 + 0.5 * sin(_age * (2.6 if _lit else 1.4))
	var base_alpha := halo_color.a * (1.35 if _lit else 0.65)
	_halo.color = Color(halo_color.r, halo_color.g, halo_color.b, base_alpha * (0.7 + 0.3 * pulse))

func is_lit() -> bool:
	return _lit

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player") or _player_inside:
		return
	_player_inside = true
	_try_activate.call_deferred(body)

func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_inside = false

func _try_activate(body: Node2D) -> void:
	if not is_instance_valid(body):
		return
	if body.has_method("is_alive") and not bool(body.call("is_alive")):
		return
	if not SaveManager.can_save():
		return
	var healed := false
	if body.has_method("heal") and int(body.get("hp")) < int(body.get("max_hp")):
		body.call("heal", int(body.get("max_hp")))
		healed = true
	if body.has_method("restore_blessing"):
		var had_blessing: bool = bool(body.get("has_blessing"))
		body.call("restore_blessing")
		if not had_blessing and bool(body.get("has_blessing")):
			healed = true
	var saved: bool = SaveManager.save_checkpoint(_scene_path(), checkpoint_id, global_position + respawn_offset)
	if saved:
		SceneTransition.entry_spawn_id = checkpoint_id
	_lit = true
	_apply_visual()
	if healed:
		VfxHelper.hit_spark(_vfx_parent(), global_position + Vector2(0.0, -70.0), lit_color, false)
	if saved:
		AudioManager.play_sfx("checkpoint")
		Toast.show_toast(_vfx_parent(), "Saved")
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if bool(enemy.get("respawn_on_rest")) and enemy.has_method("respawn_for_rest"):
			enemy.call("respawn_for_rest")
	activated.emit(checkpoint_id)

func _apply_visual() -> void:
	_lamp.color = lit_color if _lit else dim_color

func _scene_path() -> String:
	var tree := get_tree()
	if tree != null and tree.current_scene != null:
		return tree.current_scene.scene_file_path
	return ""

func _vfx_parent() -> Node:
	var tree := get_tree()
	if tree != null and tree.current_scene != null:
		return tree.current_scene
	return get_parent()
