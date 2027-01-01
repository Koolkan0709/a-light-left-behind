extends Node

## Flow checks that need real scene changes, deaths and reloads:
##   godot --headless --path . res://tests/test_world_flow.tscn
## Prints WORLD_FLOW_TESTS_PASS (exit code 0) or WORLD_FLOW_TESTS_FAIL.
## Covers: starting from the title, every doorway, checkpoint and hidden
## checkpoint respawns, locked fights, the boss retry, death zones, traps and
## saved settings. The test node moves itself under the root so it survives
## the scene changes it causes.

const START_ROOM := "res://scenes/world/brother_house.tscn"
const MONK := "res://scenes/world/monk_journey.tscn"
const ROAD := "res://scenes/world/road_to_castle.tscn"
const INTERIOR := "res://scenes/castle_interior_test.tscn"
const ARENA := "res://scenes/boss_arena_test.tscn"
const TITLE := "res://scenes/title_screen.tscn"
const TEST_SAVE := "user://test_world_flow_save.json"
const TEST_SETTINGS := "user://test_world_flow_settings.json"

var _failures: PackedStringArray = []
var _checks := 0
var _notes: PackedStringArray = []

func _ready() -> void:
	_boot.call_deferred()

func _boot() -> void:
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	tree.current_scene = null
	await tree.process_frame
	SaveManager.save_path = TEST_SAVE
	SaveManager.settings_path = TEST_SETTINGS
	SaveManager.delete_save()
	await _run()
	SaveManager.delete_save()
	_remove(TEST_SETTINGS)
	SaveManager.save_path = SaveManager.DEFAULT_SAVE_PATH
	SaveManager.settings_path = SaveManager.DEFAULT_SETTINGS_PATH
	_release_inputs()
	SceneTransition.cancel_hitstop()
	print("WORLD_FLOW checks=%d %s" % [_checks, " ".join(_notes)])
	if _failures.is_empty():
		print("WORLD_FLOW_TESTS_PASS")
		tree.quit(0)
	else:
		print("WORLD_FLOW_TESTS_FAIL: " + "; ".join(_failures))
		tree.quit(1)

func _check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(label)
		push_error("TEST FAIL: " + label)

func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _release_inputs() -> void:
	for action in ["move_left", "move_right", "crouch", "jump"]:
		Input.action_release(action)

func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

## Waits on the wall clock (fades and respawn delays run in real time).
func _wait_real(cond: Callable, seconds := 8.0) -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < int(seconds * 1000.0):
		if cond.call():
			return true
		await get_tree().process_frame
	return bool(cond.call())

func _pause_real(seconds: float) -> void:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < int(seconds * 1000.0):
		await get_tree().process_frame

func _scene() -> Node:
	return get_tree().current_scene

func _player() -> Player:
	var s := _scene()
	if s == null:
		return null
	return s.get_node_or_null("Player") as Player

func _settled_in(scene_path: String) -> bool:
	var s := _scene()
	return s != null and s.scene_file_path == scene_path and not SceneTransition.is_busy() and s.is_node_ready()

## Travels the way a doorway does and waits for the new room.
func _goto(scene_path: String, spawn_id := "") -> Node:
	SceneTransition.cancel_hitstop()
	SceneTransition.travel_to(scene_path, spawn_id, _player())
	var ok := await _wait_real(func() -> bool: return _settled_in(scene_path))
	_check(ok, "travel to %s (%s) finishes" % [scene_path.get_file(), spawn_id])
	await _frames(4)
	return _scene()

func _new_run() -> void:
	GameState.reset_to_new_game()
	GameState.unlock_ability("climbing_gear")
	GameState.unlock_ability("brother_weapon_1")
	SceneTransition.shortcut_unlock_all = false
	SceneTransition.restore_full_stats()

## Kills the player for real and waits for the respawn to finish.
func _die_and_wait(expected_scene: String) -> Player:
	var p := _player()
	var old_id := p.get_instance_id()
	p.is_invulnerable = false
	p._hurt_invuln_timer = 0.0
	p.take_damage(99, Vector2.ZERO)
	var ok := await _wait_real(func() -> bool:
		var np := _player()
		return _settled_in(expected_scene) and np != null and np.get_instance_id() != old_id, 10.0)
	_check(ok, "death reloads into %s" % expected_scene.get_file())
	await _frames(20)
	return _player()

func _run() -> void:
	await _test_title_resets_health()
	await _test_arena_shortcut_save_isolation()
	await _test_quit_keeps_health()
	await _test_every_doorway()
	await _test_checkpoint_respawns()
	await _test_locked_fights()
	await _test_boss_retry()
	await _test_death_zone()
	await _test_pit_edge()
	await _test_traps()
	await _test_attack_recoil()
	await _test_settings()
	_test_monk_boundaries()

# --- Starting from the title --------------------------------------------------

func _test_title_resets_health() -> void:
	for mode in ["new_game", "arena", "continue"]:
		GameState.reset_defaults()
		get_tree().change_scene_to_file(TITLE)
		await _wait_real(func() -> bool: return _settled_in(TITLE))
		var title := _scene()
		_check(AudioManager.current_music() == "title", "the title screen plays the title music")
		var target := START_ROOM
		if mode == "continue":
			GameState.checkpoint_scene = "res://scenes/world/monk_sanctum.tscn"
			GameState.checkpoint_id = "MonkSanctum"
			GameState.checkpoint_position = Vector2(2110.0, -42.0)
			GameState.current_hp = 3
			_check(SaveManager.save_game(), "a save can be written for the continue check")
			target = "res://scenes/world/monk_sanctum.tscn"
		elif mode == "arena":
			target = ARENA
		# Low health left over from an earlier run in the same session.
		SceneTransition.store_player_stats(2)
		match mode:
			"new_game":
				title.call("_on_new_game_pressed")
			"arena":
				title.call("_on_arena_pressed")
			"continue":
				title.call("_on_continue_pressed")
		var ok := await _wait_real(func() -> bool: return _settled_in(target))
		_check(ok, "title %s reaches %s" % [mode, target.get_file()])
		await _frames(3)
		var p := _player()
		var expected := 3 if mode == "continue" else (p.max_hp if p != null else -1)
		_check(p != null and p.hp == expected, "title %s starts at hp %d (hp %d)" % [mode, expected, p.hp if p != null else -1])
		if mode == "continue" and p != null:
			_check(p.global_position.distance_to(Vector2(2110.0, -42.0)) < 6.0, "continue places the player at the saved checkpoint")
		if p != null:
			p.is_invulnerable = true
	SaveManager.delete_save()
	SceneTransition.shortcut_unlock_all = false

## Arena Shortcut is a sandbox: its shrines must not overwrite or create the real save.
func _test_arena_shortcut_save_isolation() -> void:
	_new_run()
	await _goto(MONK, "FromRoad")
	GameState.checkpoint_scene = MONK
	GameState.checkpoint_id = "MonkMid"
	GameState.checkpoint_position = Vector2(1810.0, -3802.0)
	GameState.current_hp = 4
	GameState.mark_fight_cleared("sandbox::real_fight")
	_check(SaveManager.save_game(), "a real save exists before the Arena shortcut")
	var before := FileAccess.get_file_as_string(TEST_SAVE)
	await _goto(TITLE)
	_scene().call("_on_arena_pressed")
	_check(await _wait_real(func() -> bool: return _settled_in(ARENA)), "Arena shortcut reaches the arena")
	_check(SceneTransition.shortcut_unlock_all, "Arena shortcut marks the run as a sandbox")
	await _frames(3)
	var np := await _die_and_wait(INTERIOR)
	if np == null:
		return
	var shrine := _scene().get_node("CastleShrine") as CheckpointShrine
	np.is_invulnerable = true
	np.global_position = shrine.global_position + Vector2(0.0, -42.0)
	np.velocity = Vector2.ZERO
	await _frames(12)
	_check(FileAccess.get_file_as_string(TEST_SAVE) == before, "the Arena shortcut does not overwrite the real save at a shrine")
	_check(GameState.checkpoint_id == "MonkMid", "the Arena shortcut does not replace the real checkpoint")
	SaveManager.delete_save()
	GameState.checkpoint_id = ""
	_check(not SaveManager.save_checkpoint(INTERIOR, "CastleInterior", Vector2.ZERO), "the Arena shortcut refuses checkpoint saves")
	_check(not FileAccess.file_exists(TEST_SAVE), "the Arena shortcut never creates a save file")

## Damage taken after the last checkpoint must survive quitting to the title.
func _test_quit_keeps_health() -> void:
	_new_run()
	var room := "res://scenes/world/monk_sanctum.tscn"
	await _goto(room)
	_check(SaveManager.save_checkpoint(room, "MonkSanctum", Vector2(2110.0, -42.0)), "a checkpoint save exists")
	var p := _player()
	p._hurt_invuln_timer = 0.0
	p.take_damage(4, Vector2.ZERO)
	var left_at := p.hp
	_check(left_at == p.max_hp - 4, "the damage lands")
	# Leave without reaching another checkpoint, then forget everything in memory.
	await _goto(TITLE)
	GameState.reset_defaults()
	SceneTransition.restore_full_stats()
	_scene().call("_on_continue_pressed")
	_check(await _wait_real(func() -> bool: return _settled_in(room)), "continue returns to the checkpoint room")
	await _frames(3)
	_check(_player().hp == left_at, "continue keeps the health left with (hp %d, want %d)" % [_player().hp, left_at])
	# A death respawns at full, and quitting afterwards keeps it full.
	await _die_and_wait(room)
	await _goto(TITLE)
	GameState.reset_defaults()
	_check(SaveManager.load_game() and GameState.current_hp in [-1, 6], "a death is saved as full health")
	SaveManager.delete_save()

## Walking off a ledge into spikes must cost 1 HP once, not loop until death.
func _test_pit_edge() -> void:
	for side in [["left", Vector2(1040.0, -42.0), "move_right"], ["right", Vector2(1264.0, -42.0), "move_left"]]:
		_new_run()
		await _goto("res://scenes/world/road_to_castle.tscn")
		var gw := _scene().get_node_or_null("Gloamwing")
		if gw != null:
			gw.free()
		var p := _player()
		# Stand with part of the body hanging over the edge, then walk in.
		p.global_position = side[1]
		p.velocity = Vector2.ZERO
		await _frames(6)
		Input.action_press(side[2])
		await _frames(20)
		Input.action_release(side[2])
		await _pause_real(4.0)
		p = _player()
		_check(p.hp == p.max_hp - 1, "%s pit edge costs exactly 1 HP (hp %d)" % [side[0], p.hp])
		_check(p.is_on_floor() and (p.global_position.x < 1032.0 or p.global_position.x > 1272.0), "%s pit edge returns the player clear of the spikes (x %d)" % [side[0], int(p.global_position.x)])

## A landed sideways hit pushes the player back a little without breaking the combo.
func _test_attack_recoil() -> void:
	_new_run()
	var room := await _goto("res://scenes/world/monk_sanctum.tscn")
	var floor_body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(1600.0, 40.0)
	shape.shape = rect
	floor_body.add_child(shape)
	room.add_child(floor_body)
	floor_body.global_position = Vector2(900.0, -2980.0)
	var p := _player()
	p.is_invulnerable = true
	var start := Vector2(900.0, -3042.0)
	var damage := {}
	for distance in [70.0, 95.0, 110.0, 120.0]:
		for recoil in [0.0, 220.0]:
			var dummy := await _recoil_stage(room, p, start, distance, recoil)
			# Standing still: three swings, nothing closes the gap recoil opens.
			for i in 90:
				if p._combo_index < 2:
					p._buffer_light = p.attack_buffer_time
				await get_tree().physics_frame
				if p._combo_index == 2 and p._attack_state == Player.AttackState.NONE:
					break
			damage["%d/%d" % [int(distance), int(recoil)]] = 50 - dummy.hp
			dummy.free()
	_notes.append("recoil_combo_damage=%s" % [damage])
	_check(damage["70/220"] == 4 and damage["95/220"] == 4, "a full combo still lands at normal range (%s)" % [damage])
	# Holding toward the target, the hit holds the player back for a moment.
	var moved: Array[float] = []
	for recoil in [0.0, 220.0]:
		var dummy := await _recoil_stage(room, p, start, 90.0, recoil)
		var before := p.global_position.x
		Input.action_press("move_right")
		p._buffer_light = p.attack_buffer_time
		await _frames(12)
		Input.action_release("move_right")
		moved.append(p.global_position.x - before)
		dummy.free()
	_notes.append("recoil_x_after_hit=%s" % [moved])
	_check(moved[1] < moved[0] - 15.0, "recoil holds the player back (%s)" % [moved])
	p.light_recoil_speed = 220.0

func _recoil_stage(room: Node, p: Player, start: Vector2, distance: float, recoil: float) -> EnemyBase:
	await _frames(30)
	p.light_recoil_speed = recoil
	p._cancel_attack(true)
	p._light_cooldown_timer = 0.0
	p.global_position = start
	p.velocity = Vector2.ZERO
	p._facing = 1.0
	var dummy := (load("res://scenes/dummy_enemy.tscn") as PackedScene).instantiate() as EnemyBase
	dummy.max_hp = 50
	room.add_child(dummy)
	dummy.global_position = start + Vector2(distance, 0.0)
	await _frames(10)
	return dummy

# --- Doorways -----------------------------------------------------------------

func _doorways_of(scene_path: String) -> Array:
	var out: Array = []
	var packed := load(scene_path) as PackedScene
	if packed == null:
		return out
	var inst := packed.instantiate()
	for child in inst.find_children("*", "Area2D", true, false):
		if child.get("target_scene") != null and not str(child.get("target_scene")).is_empty():
			out.append({
				"name": String(child.name),
				"target": SceneTransition._resolve_scene_path(str(child.get("target_scene"))),
				"spawn": str(child.get("target_spawn_id")),
			})
	inst.free()
	return out

func _test_every_doorway() -> void:
	_new_run()
	var seen: Dictionary = {START_ROOM: true}
	var queue: Array[String] = [START_ROOM]
	var edges: Array = []
	while not queue.is_empty():
		var scene_path: String = queue.pop_front()
		_check(ResourceLoader.exists(scene_path), "room exists: %s" % scene_path)
		for door in _doorways_of(scene_path):
			edges.append([scene_path, door])
			var target: String = door["target"]
			if not seen.has(target):
				seen[target] = true
				queue.append(target)
	_check(seen.size() >= 10, "the doorway graph reaches every room (%d rooms)" % seen.size())
	_notes.append("rooms=%d doorways=%d" % [seen.size(), edges.size()])
	_check(seen.has(ARENA) and seen.has("res://scenes/world/empty_vault_end.tscn"), "the boss arena and the vault are reachable through doorways")
	for edge in edges:
		var from_scene: String = edge[0]
		var door: Dictionary = edge[1]
		var target: String = door["target"]
		var spawn: String = door["spawn"]
		var label := "%s/%s -> %s@%s" % [from_scene.get_file().get_basename(), door["name"], target.get_file().get_basename(), spawn]
		_check(ResourceLoader.exists(target), "%s: target room exists" % label)
		_check(not spawn.is_empty(), "%s: names a spawn point" % label)
		if not ResourceLoader.exists(target):
			continue
		var room := await _goto(target, spawn)
		var p := _player()
		if room == null or p == null:
			_check(false, "%s: arrives with a player" % label)
			continue
		p.is_invulnerable = true
		var marker := room.find_child(spawn, true, false) as Marker2D
		_check(marker != null, "%s: spawn marker exists in the target room" % label)
		if marker != null:
			_check(p.global_position.distance_to(marker.global_position) < 80.0, "%s: player arrives at the marker" % label)
		var grounded := false
		for i in 50:
			await get_tree().physics_frame
			if p.is_on_floor():
				grounded = true
				break
		_check(grounded, "%s: player lands on solid ground" % label)
		for child in room.find_children("*", "Area2D", true, false):
			if child.get("target_scene") != null and (child as Area2D).overlaps_body(p):
				_check(false, "%s: arrives inside doorway %s (would bounce straight back)" % [label, child.name])
		await _pause_real(0.25)
		_check(_settled_in(target), "%s: arrival does not trigger another transition" % label)
		var cam := p.get_node("Camera2D") as Camera2D
		_check(cam.limit_bottom > int(p.global_position.y) + 42, "%s: the ground under the player is inside the camera limits" % label)

# --- Checkpoints --------------------------------------------------------------

func _test_checkpoint_respawns() -> void:
	_new_run()
	await _goto(ROAD, "FromTown")
	_check(AudioManager.current_music() == "exploration", "the road plays the exploration music")
	await _goto(MONK, "FromRoad")
	_check(AudioManager.current_music() == "climb", "the monk climb plays the climb music")
	var checkpoints := [
		["HiddenCheckpoints/HiddenCheckpoint1", "MonkHidden1", true, "Fights/Fight1"],
		["MidShrine", "MonkMid", false, ""],
		["HiddenCheckpoints/HiddenCheckpoint2", "MonkHidden2", true, "Fights/Fight2"],
		["HiddenCheckpoints/HiddenCheckpoint3", "MonkHidden3", true, ""],
		["TopShrine", "MonkTop", false, ""],
	]
	for entry in checkpoints:
		var node_path: String = entry[0]
		var id: String = entry[1]
		var hidden: bool = entry[2]
		var fight_path: String = entry[3]
		var room := _scene()
		var p := _player()
		var cp := room.get_node(node_path) as Area2D
		var offset: Vector2 = cp.get("respawn_offset")
		var fight_key := ""
		if not fight_path.is_empty():
			# The fight on the way to this checkpoint was won.
			var fight := room.get_node(fight_path) as LockedFight
			fight_key = fight._fight_key
			GameState.mark_fight_cleared(fight_key)
		# Arrive hurt: a hidden checkpoint must not heal, a shrine must.
		p.is_invulnerable = false
		p._hurt_invuln_timer = 0.0
		p.take_damage(2, Vector2.ZERO)
		var hurt_hp := p.hp
		p.is_invulnerable = true
		p.velocity = Vector2.ZERO
		p.global_position = cp.global_position + Vector2(0.0, -42.0)
		var saved := await _wait_real(func() -> bool: return GameState.checkpoint_id == id, 3.0)
		_check(saved, "%s saves when touched" % id)
		_check(GameState.checkpoint_scene == MONK, "%s remembers its room" % id)
		_check(GameState.checkpoint_position.distance_to(cp.global_position + offset) < 1.0, "%s stores its respawn point" % id)
		await _frames(4)
		if hidden:
			_check(p.hp == hurt_hp, "%s heals nothing (hp %d)" % [id, p.hp])
			_check(room.get_node_or_null("Toast") == null, "%s shows no message" % id)
		else:
			_check(p.hp == p.max_hp, "%s heals to full" % id)
		_check(FileAccess.file_exists(TEST_SAVE), "%s writes the save file" % id)
		var want: Vector2 = cp.global_position + offset
		# Wander off, then die. The room reloads, so nothing from it is kept.
		p.global_position += Vector2(60.0, 0.0)
		await _frames(3)
		var np := await _die_and_wait(MONK)
		if np == null:
			continue
		_check(absf(np.global_position.x - want.x) < 6.0 and absf(np.global_position.y - want.y) < 30.0, "%s: respawn puts the player at the checkpoint (at %s, wanted %s)" % [id, np.global_position.snapped(Vector2.ONE), want])
		_check(np.is_on_floor(), "%s: respawned player stands on solid ground" % id)
		_check(np.hp == np.max_hp, "%s: respawn restores full health" % id)
		_check(SceneTransition.entry_spawn_id == id, "%s: stays the respawn point after the reload" % id)
		if not fight_key.is_empty():
			var fight2 := _scene().get_node(fight_path) as LockedFight
			_check(fight2.is_cleared() and fight2.enemies_alive() == 0, "%s: the fight before it stays cleared after death" % id)
			var gate := fight2.get_node("GateLeft/CollisionShape2D") as CollisionShape2D
			_check(gate.disabled, "%s: cleared fight keeps its gates open" % id)
			for e in fight2._enemies:
				_check(e.is_dead() and not e._visual.visible and not e._contact_hitbox.monitoring, "%s: a cleared fight's enemies are gone, not just flagged" % id)
		np.is_invulnerable = true
	# A save made at a hidden checkpoint loads back to the same place.
	GameState.reset_defaults()
	_check(SaveManager.load_game(), "the save written by the checkpoints loads")
	_check(GameState.checkpoint_id == "MonkTop" and GameState.checkpoint_scene == MONK, "the last checkpoint touched is the one saved")
	_check(GameState.cleared_fights.size() >= 2, "cleared fights are saved with the checkpoint")

# --- Locked fights ------------------------------------------------------------

func _test_locked_fights() -> void:
	_new_run()
	var room := await _goto(MONK, "FromRoad")
	var p := _player()
	p.is_invulnerable = true
	for fight_name in ["Fight1", "Fight2", "Fight3"]:
		var fight := room.get_node("Fights/" + fight_name) as LockedFight
		var trig_shape := fight.get_node("Trigger/CollisionShape2D") as CollisionShape2D
		var trig_half := (trig_shape.shape as RectangleShape2D).size.x * 0.5
		var gl := fight.get_node("GateLeft") as StaticBody2D
		var gr := fight.get_node("GateRight") as StaticBody2D
		var gate_half := ((gl.get_node("CollisionShape2D") as CollisionShape2D).shape as RectangleShape2D).size.x * 0.5
		var left_room := (trig_shape.global_position.x - trig_half) - (gl.global_position.x + gate_half)
		var right_room := (gr.global_position.x - gate_half) - (trig_shape.global_position.x + trig_half)
		_check(left_room >= 48.0 and right_room >= 48.0, "%s: gates cannot close on the player (%.0f / %.0f px clear)" % [fight_name, left_room, right_room])
		var rect := fight.arena_rect()
		for e in fight._enemies:
			_check(rect.has_point(e.global_position), "%s: %s starts inside the gates" % [fight_name, e.name])
	# Fight 2: start it, shove an enemy outside, and make sure the player can still win.
	var fight2 := room.get_node("Fights/Fight2") as LockedFight
	var gate_shape := fight2.get_node("GateLeft/CollisionShape2D") as CollisionShape2D
	_check(gate_shape.disabled and not fight2.is_active(), "fight gates start open")
	var patrol := fight2.get_node("Enemies/Enemy1") as EnemyBase
	# An enemy lured out through the open gate before the fight begins.
	patrol.set_physics_process(false)
	patrol.global_position = Vector2(fight2.get_node("GateLeft").global_position.x - 160.0, patrol.global_position.y)
	p.global_position = Vector2(1500.0, -4762.0)
	await _frames(6)
	_check(fight2.is_active() and not gate_shape.disabled, "entering the trigger closes the gates")
	_check(fight2.arena_rect().has_point(patrol.global_position), "an enemy outside the gates when the fight starts is pulled back in")
	patrol.set_physics_process(true)
	# An enemy pushed out mid-fight.
	var stalker := fight2.get_node("Enemies/Enemy2") as EnemyBase
	stalker.set_physics_process(false)
	stalker.global_position = Vector2(fight2.get_node("GateRight").global_position.x + 220.0, stalker.global_position.y)
	await _frames(int(fight2.stray_grace * 60.0) + 12)
	_check(fight2.arena_rect().has_point(stalker.global_position), "an enemy pushed outside mid-fight is put back within a second")
	stalker.set_physics_process(true)
	_check(fight2.is_active() and fight2.enemies_alive() == 4, "the fight stays locked while enemies live")
	for e in fight2._enemies:
		e.take_damage(999, 0.0, true)
	await _frames(6)
	_check(fight2.is_cleared() and not fight2.is_active() and gate_shape.disabled, "killing every enemy opens the gates")
	_check(GameState.is_fight_cleared(fight2._fight_key), "a won fight is remembered")

# --- Boss retry ---------------------------------------------------------------

func _test_boss_retry() -> void:
	_new_run()
	await _goto(INTERIOR, "FromCastle")
	var room := await _goto(ARENA, "FromCastleInterior")
	var p := _player()
	_check(p != null and not p.unlock_all_for_test, "entering the arena through its doorway keeps the run's own abilities")
	_check(bool(room.get("healing_disabled")) and p.healing_disabled, "healing is off in the arena")
	var boss := room.get_node("Boss") as BossPrototype
	_check(AudioManager.current_music() == "", "the arena is silent while the Guardian sleeps")
	p.is_invulnerable = true
	p.global_position = boss.global_position + Vector2(-300.0, 87.0)
	var woke := false
	for i in 240:
		await get_tree().physics_frame
		if boss._state != BossPrototype.State.DORMANT:
			woke = true
			break
	_check(woke and AudioManager.current_music() == "boss_phase1", "waking the Guardian starts the phase 1 music (%s)" % AudioManager.current_music())
	boss.take_damage(31, 0.0, false)
	# Phase 2 begins once the Guardian has finished waking.
	for i in 360:
		await get_tree().physics_frame
		if boss._phase == 2:
			break
	_check(boss.hp == 29 and boss._phase == 2 and AudioManager.current_music() == "boss_phase2", "phase 2 switches the music (%s)" % AudioManager.current_music())
	p = _player()
	p.is_invulnerable = false
	var np := await _die_and_wait(INTERIOR)
	if np == null:
		return
	var shrine := _scene().get_node("CastleShrine") as CheckpointShrine
	var want: Vector2 = shrine.global_position + shrine.respawn_offset
	_check(np.global_position.distance_to(want) < 40.0, "dying in the arena retries from the castle shrine (at %s)" % np.global_position.snapped(Vector2.ONE))
	_check(np.hp == np.max_hp and np.is_on_floor(), "the retry starts at full health on solid ground")
	_check(AudioManager.current_music() == "exploration", "after dying to the Guardian the castle music is back")
	room = await _goto(ARENA, "FromCastleInterior")
	boss = room.get_node("Boss") as BossPrototype
	_check(boss.hp == 60 and boss._state == BossPrototype.State.DORMANT, "the boss is back to dormant at 60 HP after a retry")
	_check(AudioManager.current_music() == "", "the arena is silent again on re-entry")
	_player().is_invulnerable = true

# --- Death zones --------------------------------------------------------------

func _test_death_zone() -> void:
	_new_run()
	var room := await _goto(ROAD, "FromTown")
	var p := _player()
	var pit := room.get_node("PitDeathZone") as Area2D
	p.is_invulnerable = false
	p.global_position = Vector2(pit.global_position.x - 220.0, -42.0)
	p.velocity = Vector2.ZERO
	var grounded := false
	for i in 40:
		await get_tree().physics_frame
		if p.is_on_floor():
			grounded = true
	_check(grounded, "the player stands on the ledge beside the pit")
	var ledge := p.global_position
	var hp_before := p.hp
	p.global_position = pit.global_position + Vector2(0.0, 90.0)
	var back := await _wait_real(func() -> bool: return not SceneTransition.is_busy() and p.global_position.distance_to(ledge) < 30.0, 5.0)
	_check(back, "falling in a pit returns the player to the last safe ledge (at %s, ledge %s)" % [p.global_position.snapped(Vector2.ONE), ledge.snapped(Vector2.ONE)])
	_check(p.hp == hp_before - p.death_zone_damage, "a pit fall costs exactly %d HP" % p.death_zone_damage)
	_check(_settled_in(ROAD), "a pit fall does not reload the room")
	p.is_invulnerable = true

# --- Traps --------------------------------------------------------------------

func _test_traps() -> void:
	var room := _scene()
	var p := _player()
	# A knockback trap keeps hurting a player who stays inside it.
	var trap := (load("res://scenes/trap_hazard.tscn") as PackedScene).instantiate() as Area2D
	trap.set("damage", 1)
	room.add_child(trap)
	trap.global_position = Vector2(700.0, -1500.0)
	p.is_invulnerable = false
	p._hurt_invuln_timer = 0.0
	p._set_hp(p.max_hp)
	# Held inside the trap, as when cornered against a wall.
	var hp_after_entry := -1
	for i in int(p.hurt_invulnerability * 60.0) + 18:
		p.global_position = trap.global_position
		p.velocity = Vector2.ZERO
		await get_tree().physics_frame
		if i == 6:
			hp_after_entry = p.hp
	_check(hp_after_entry == p.max_hp - 1, "a trap hurts on entry (hp %d)" % hp_after_entry)
	_check(p.hp == p.max_hp - 2, "a trap hurts again once i-frames run out, if the player is still in it (hp %d)" % p.hp)
	trap.queue_free()
	p.is_invulnerable = true
	p.global_position = Vector2(210.0, -42.0)
	# Falling blocks with different phase offsets drop out of step.
	var first := FallingBlock.new()
	var second := FallingBlock.new()
	second.phase_offset = 0.7
	room.add_child(first)
	room.add_child(second)
	first.global_position = Vector2(400.0, -2000.0)
	second.global_position = Vector2(600.0, -2000.0)
	var t_first := -1
	var t_second := -1
	for i in 200:
		await get_tree().physics_frame
		if t_first < 0 and first.get_state() == FallingBlock.State.TELEGRAPH:
			t_first = i
		if t_second < 0 and second.get_state() == FallingBlock.State.TELEGRAPH:
			t_second = i
	_check(t_first >= 0 and t_second >= 0 and absf(float(t_second - t_first) / 60.0 - 0.7) < 0.08, "falling blocks honour phase_offset (%d vs %d frames)" % [t_first, t_second])
	first.queue_free()
	second.queue_free()

# --- Settings -----------------------------------------------------------------

func _test_settings() -> void:
	var before := [GameState.audio_master, GameState.audio_sfx, GameState.audio_music, GameState.screen_shake]
	_remove(TEST_SETTINGS)
	_check(not SaveManager.load_settings(), "no settings file means nothing is loaded")
	GameState.set_setting("audio_master", 35.0)
	GameState.set_setting("audio_music", 20.0)
	GameState.set_setting("screen_shake", 40.0)
	_check(SaveManager.save_settings() and FileAccess.file_exists(TEST_SETTINGS), "settings are written to their own file")
	GameState.set_setting("audio_master", 80.0)
	GameState.set_setting("audio_music", 55.0)
	GameState.set_setting("screen_shake", 100.0)
	_check(SaveManager.load_settings(), "settings file loads")
	_check(is_equal_approx(GameState.audio_master, 35.0) and is_equal_approx(GameState.audio_music, 20.0) and is_equal_approx(GameState.screen_shake, 40.0), "settings come back from the file")
	_check(is_equal_approx(AudioServer.get_bus_volume_db(0), linear_to_db(0.35)), "loaded settings reach the audio buses")
	# The settings file wins over the older copy inside a save slot.
	GameState.set_setting("audio_master", 90.0)
	_check(SaveManager.save_game(), "save slot written with different settings")
	GameState.set_setting("audio_master", 10.0)
	_check(SaveManager.load_game() and is_equal_approx(GameState.audio_master, 35.0), "loading a save keeps the settings file's values")
	# Without a settings file the save slot's copy still applies (older saves).
	_remove(TEST_SETTINGS)
	GameState.set_setting("audio_master", 10.0)
	_check(SaveManager.load_game() and is_equal_approx(GameState.audio_master, 90.0), "an old save without a settings file still restores its volumes")
	# A broken settings file is ignored, not fatal.
	var f := FileAccess.open(TEST_SETTINGS, FileAccess.WRITE)
	f.store_string("{ not json")
	f.close()
	_check(not SaveManager.load_settings(), "a corrupt settings file is ignored")
	_remove(TEST_SETTINGS)
	GameState.set_setting("audio_master", float(before[0]))
	GameState.set_setting("audio_sfx", float(before[1]))
	GameState.set_setting("audio_music", float(before[2]))
	GameState.set_setting("screen_shake", float(before[3]))

# --- Monk climb boundaries ----------------------------------------------------

## The wall breaks exist to stop climbs around the route. None of them may sit
## so low over a platform that a full jump from it would hit the break.
func _test_monk_boundaries() -> void:
	var packed := load(MONK) as PackedScene
	var room := packed.instantiate()
	var jump_height := 177.0
	var player_height := 84.0
	var need := jump_height + player_height + 8.0
	var breaks: Array = []
	for child in room.get_node("Boundaries").get_children():
		if String(child.name).contains("Break"):
			breaks.append(child)
	_check(breaks.size() >= 4, "monk climb has its wall breaks (%d)" % breaks.size())
	var solids: Array = []
	for group in ["Platforms", "MovingPlatforms", "Crumbling"]:
		for child in room.get_node(group).get_children():
			solids.append(child)
	for brk in breaks:
		var b_rect := _static_rect(brk)
		for solid in solids:
			var s_rect := _static_rect(solid)
			if s_rect.size.x <= 0.0:
				continue
			var overlap_x := minf(b_rect.end.x, s_rect.end.x) - maxf(b_rect.position.x, s_rect.position.x)
			# Platforms whose top is below the break and that share floor space with it.
			if overlap_x < 24.0 or s_rect.position.y <= b_rect.end.y:
				continue
			var clearance := s_rect.position.y - b_rect.end.y
			if clearance > 700.0:
				continue
			# A wall directly under a break is not somewhere to jump from.
			if s_rect.size.y > s_rect.size.x * 2.0:
				continue
			_check(clearance >= need, "%s leaves a full jump of headroom over %s (%.0f px, need %.0f)" % [brk.name, solid.name, clearance, need])
	for wall_name in ["LeftWall", "RightWall"]:
		var w := _static_rect(room.get_node("Boundaries/" + wall_name))
		var limit_l := float(room.get("limit_left"))
		var limit_r := float(room.get("limit_right"))
		if wall_name == "LeftWall":
			_check(is_equal_approx(w.end.x, limit_l), "left boundary wall sits on the camera limit")
		else:
			_check(is_equal_approx(w.position.x, limit_r), "right boundary wall sits on the camera limit")
	room.free()

func _static_rect(node: Node) -> Rect2:
	var body := node as Node2D
	var shape_node := node.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if body == null or shape_node == null or not (shape_node.shape is RectangleShape2D):
		return Rect2()
	var size := (shape_node.shape as RectangleShape2D).size
	var center := body.position + shape_node.position
	return Rect2(center - size * 0.5, size)
