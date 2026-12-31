extends Node

## Persistent flow coordinator: fade transitions, respawning, carried player
## stats, and the single owner of hit-stop time scaling.

const FADE_OUT_SECONDS := 0.14
const FADE_IN_SECONDS := 0.18
const DEATH_FADE_SECONDS := 0.22
const TELEPORT_FADE_OUT_SECONDS := 0.32
const TELEPORT_HOLD_SECONDS := 0.10
const TELEPORT_FADE_IN_SECONDS := 0.36

var next_spawn_id := ""
var entry_spawn_id := ""
## True once gameplay was entered through travel_to/reload; direct F6 runs stay false.
var scene_entered_via_transition := false
## Set by the title screen Arena shortcut so test/boss scenes unlock all abilities.
var shortcut_unlock_all := false

var _busy := false
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _saved_hp := -1
var _hitstop_until_usec := 0
var _hitstop_prev_scale := 1.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 100
	add_child(_fade_layer)
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.visible = false
	_fade_layer.add_child(_fade_rect)
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _exit_tree() -> void:
	cancel_hitstop()

# --- Persistent player stats -------------------------------------------------

func store_player_stats(hp: int) -> void:
	_saved_hp = hp

func get_saved_hp() -> int:
	return _saved_hp

func restore_full_stats() -> void:
	_saved_hp = -1

# --- Hit-stop ----------------------------------------------------------------

func hit_stop(duration := 0.05, slow := 0.05) -> void:
	if duration <= 0.0 or not is_inside_tree():
		return
	if _hitstop_until_usec == 0:
		_hitstop_prev_scale = Engine.time_scale
	_hitstop_until_usec = maxi(_hitstop_until_usec, Time.get_ticks_usec() + ceili(duration * 1_000_000.0))
	Engine.time_scale = minf(Engine.time_scale, maxf(slow, 0.0))

func cancel_hitstop() -> void:
	_hitstop_until_usec = 0
	Engine.time_scale = 1.0

func _process(_delta: float) -> void:
	if _hitstop_until_usec > 0 and Time.get_ticks_usec() >= _hitstop_until_usec:
		Engine.time_scale = _hitstop_prev_scale
		_hitstop_until_usec = 0

# --- Transition / respawn ----------------------------------------------------

func is_busy() -> bool:
	return _busy

func travel_to(target_scene: String, spawn_id: String, player: Node) -> bool:
	if _busy:
		return false
	_busy = true
	scene_entered_via_transition = true
	cancel_hitstop()
	if is_instance_valid(player) and player.has_method("begin_transition"):
		player.call("begin_transition")
	next_spawn_id = spawn_id
	await _fade_to(1.0, FADE_OUT_SECONDS)
	var path := _resolve_scene_path(target_scene)
	var tree := get_tree()
	if path.is_empty() or tree == null:
		push_error("SceneTransition: cannot resolve scene '%s'" % target_scene)
		next_spawn_id = ""
		_finish_failed_transition()
		_busy = false
		return false
	var err := tree.change_scene_to_file(path)
	if err != OK:
		push_error("SceneTransition: change_scene_to_file('%s') failed with %d" % [path, err])
		next_spawn_id = ""
		_finish_failed_transition()
		_busy = false
		return false
	await tree.process_frame
	await tree.process_frame
	await _fade_to(0.0, FADE_IN_SECONDS)
	_busy = false
	return true

func request_respawn(respawn_delay: float) -> void:
	if _busy:
		return
	_busy = true
	cancel_hitstop()
	await _wait_real(maxf(respawn_delay, 0.0))
	await _fade_to(1.0, DEATH_FADE_SECONDS)
	restore_full_stats()
	var tree := get_tree()
	if tree == null:
		_busy = false
		return
	var retry_scene := ""
	next_spawn_id = entry_spawn_id
	var current := tree.current_scene
	if current != null and bool(current.get("retry_at_checkpoint")):
		var target_scene := str(current.get("retry_target_scene"))
		if not target_scene.is_empty() and ResourceLoader.exists(target_scene):
			retry_scene = target_scene
			next_spawn_id = str(current.get("retry_target_spawn_id"))
		else:
			var checkpoint_scene := GameState.checkpoint_scene
			if not checkpoint_scene.is_empty() and ResourceLoader.exists(checkpoint_scene):
				retry_scene = checkpoint_scene
				next_spawn_id = GameState.checkpoint_id
	var err := OK
	if retry_scene.is_empty():
		err = tree.reload_current_scene()
	else:
		err = tree.change_scene_to_file(retry_scene)
	if err != OK:
		push_error("SceneTransition: retry scene load failed with %d" % err)
		_finish_failed_transition()
		_busy = false
		return
	await tree.process_frame
	await tree.process_frame
	await _fade_to(0.0, FADE_IN_SECONDS)
	_busy = false

func teleport_player(player: Node, target: Vector2) -> void:
	if _busy or not is_instance_valid(player) or get_tree() == null:
		return
	_busy = true
	cancel_hitstop()
	if player.has_method("begin_transition"):
		player.call("begin_transition")
	await _fade_to(1.0, TELEPORT_FADE_OUT_SECONDS)
	if is_instance_valid(player):
		if player is CharacterBody2D:
			(player as CharacterBody2D).global_position = target
			(player as CharacterBody2D).velocity = Vector2.ZERO
		player.reset_physics_interpolation()
		var cam := player.get_node_or_null("Camera2D") as Camera2D
		if cam != null:
			if cam.has_method("reset_shake"):
				cam.call("reset_shake")
			cam.reset_smoothing()
			cam.reset_physics_interpolation()
	await _wait_real(TELEPORT_HOLD_SECONDS)
	await _fade_to(0.0, TELEPORT_FADE_IN_SECONDS)
	_busy = false

func _finish_failed_transition() -> void:
	_fade_to(0.0, FADE_IN_SECONDS)

func _resolve_scene_path(scene_ref: String) -> String:
	if scene_ref.begins_with("uid://"):
		return ResourceUID.ensure_path(scene_ref)
	return scene_ref

func _wait_real(seconds: float) -> void:
	var start := Time.get_ticks_usec()
	var duration_usec := maxi(ceili(seconds * 1_000_000.0), 1)
	while Time.get_ticks_usec() - start < duration_usec:
		await get_tree().process_frame

func _fade_to(target_alpha: float, duration: float) -> void:
	if _fade_rect == null:
		return
	_fade_rect.visible = true
	var start_alpha := _fade_rect.color.a
	var start := Time.get_ticks_usec()
	var duration_usec := maxi(ceili(duration * 1_000_000.0), 1)
	while true:
		var t := clampf(float(Time.get_ticks_usec() - start) / float(duration_usec), 0.0, 1.0)
		_fade_rect.color.a = lerpf(start_alpha, target_alpha, t)
		if t >= 1.0:
			break
		await get_tree().process_frame
	if is_zero_approx(target_alpha):
		_fade_rect.visible = false
