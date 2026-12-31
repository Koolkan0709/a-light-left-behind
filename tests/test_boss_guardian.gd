extends Node

## Headless checks for the Guardian boss fight, run in the real arena:
##   godot --headless --fixed-fps 60 --path . res://tests/test_boss_guardian.tscn
## Prints BOSS_GUARDIAN_TESTS_PASS (exit code 0) or BOSS_GUARDIAN_TESTS_FAIL.
## --fixed-fps 60 only makes it run faster than real time; it also passes without it.

const S := BossPrototype.State
const A := BossPrototype.Attack

var _failures: PackedStringArray = []
var h: BossFightHarness
var boss: BossPrototype
var p: Player
var arena: Node

func _ready() -> void:
	_run.call_deferred()

func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)
		push_error("TEST FAIL: " + label)
		if boss != null and p != null:
			var recent: Array = h._hits.slice(maxi(h._hits.size() - 3, 0))
			print("   context: player (%.0f, %.0f) hp %d | boss (%.0f, %.0f) %s hp %d | hazards %d projectiles %d | last hits %s" % [p.global_position.x, p.global_position.y, p.hp, boss.global_position.x, boss.global_position.y, S.keys()[boss._state], boss.hp, _hazards().size(), _projectiles().size(), recent])

func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func _seconds(seconds: float) -> void:
	await _frames(maxi(int(round(seconds * 60.0)), 1))

## Waits until `cond` is true. Returns how many physics frames it took, or -1.
func _until(cond: Callable, max_frames := 600) -> int:
	for i in max_frames:
		if cond.call():
			return i
		await get_tree().physics_frame
	return -1

func _release_inputs() -> void:
	for action in ["move_left", "move_right", "crouch", "jump"]:
		Input.action_release(action)

func _hazards() -> Array:
	var out: Array = []
	for node in get_tree().get_nodes_in_group("boss_hazards"):
		if is_instance_valid(node) and not node.is_queued_for_deletion():
			out.append(node)
	return out

func _projectiles() -> Array:
	var out: Array = []
	for node in get_tree().get_nodes_in_group("enemy_projectiles"):
		if is_instance_valid(node) and not node.is_queued_for_deletion():
			out.append(node)
	return out

func _heal_player() -> void:
	p.set_physics_process(true)
	p.is_invulnerable = false
	p._hurt_invuln_timer = 0.0
	p._hurt_stun_timer = 0.0
	p._cancel_attack(true)
	p._cancel_roll_if_active()
	p._cancel_dash_if_active()
	p._roll_cooldown_timer = 0.0
	p._light_cooldown_timer = 0.0
	p._set_low_hitbox(false)
	p.has_blessing = true
	GameState.has_blessing = true
	p._set_hp(p.max_hp)
	h._last_hp = p.hp
	p.velocity = Vector2.ZERO

## Puts both fighters on the floor, the boss idle and not thinking.
func _stage(player_x: float, boss_x: float, phase := 1) -> void:
	_release_inputs()
	h.clear_field()
	if boss.is_dead() or boss._state == S.DORMANT or boss._dark_active or boss._surged:
		boss._respawn()
		boss._awaken()
		await _until(func() -> bool: return boss._state == S.IDLE, 200)
	boss.hp = boss.max_hp
	boss._phase = phase
	boss.global_position = Vector2(boss_x, -BossPrototype.BODY_HALF_HEIGHT)
	boss.velocity = Vector2.ZERO
	boss._enter_idle(false)
	boss._last_attack = A.NONE
	boss._last_was_move = false
	_heal_player()
	p.is_invulnerable = true
	p.global_position = Vector2(player_x, -42.0)
	p.reset_physics_interpolation()
	boss.reset_physics_interpolation()
	# Overlap lists still hold the old positions for a moment after a teleport.
	await _frames(4)
	_heal_player()
	h._hits.clear()
	boss._face_player()

func _wall_inner_x(wall_name: String, left: bool) -> float:
	var wall := arena.get_node(wall_name) as StaticBody2D
	var shape := wall.get_node("CollisionShape2D") as CollisionShape2D
	var half := (shape.shape as RectangleShape2D).size.x * 0.5
	return wall.global_position.x + shape.position.x + (half if left else -half)

func _run() -> void:
	await get_tree().process_frame
	GameState.reset_defaults()
	SceneTransition.restore_full_stats()
	SceneTransition.cancel_hitstop()
	h = BossFightHarness.new()
	add_child(h)
	h.setup()
	h.log_hits = true
	h.boss.ai_enabled = false
	arena = h.arena
	boss = h.boss
	p = h.player
	await _frames(3)

	await _test_contract_and_arena()
	await _test_wake_and_title()
	await _test_chain_lunge()
	await _test_leaping_slam()
	await _test_chain_sweep()
	await _test_dark_orbs()
	await _test_shadow_pillars()
	await _test_falling_chains()
	await _test_phase_two_chains()
	await _test_contact_and_roll()
	await _test_movement_fallbacks()
	await _test_surge()
	await _test_surge_safety()
	await _test_death_and_reset()
	await _test_bot_fights()

	_release_inputs()
	SceneTransition.cancel_hitstop()
	if _failures.is_empty():
		print("BOSS_GUARDIAN_TESTS_PASS")
		get_tree().quit(0)
	else:
		print("BOSS_GUARDIAN_TESTS_FAIL: " + "; ".join(_failures))
		get_tree().quit(1)

# --- Contract -----------------------------------------------------------------

func _test_contract_and_arena() -> void:
	_check(boss.max_hp == 60 and boss.phase2_hp == 30 and boss.surge_trigger_hp == 21, "boss keeps 60 HP, phase 2 at 30 and surge at 21")
	_check(boss.find_children("*", "ProgressBar", true, false).is_empty() and boss.get("hp_bar_size") == null, "boss has no floating HP bar")
	for path in ["res://scripts/boss_prototype.gd", "res://scripts/guardian_pillar.gd", "res://scripts/guardian_chain_drop.gd", "res://scripts/guardian_chain_visual.gd", "res://scripts/guardian_tell_painter.gd", "res://scripts/boss_pacing.gd", "res://scripts/enemy_projectile.gd"]:
		var code: String = (load(path) as Script).source_code
		_check(not code.contains("Engine.time_scale ="), "only SceneTransition writes Engine.time_scale (%s)" % path)
	_check(not (load("res://scripts/boss_prototype.gd") as Script).source_code.contains("func _draw"), "boss script draws no bars itself")
	_check(boss._state == S.DORMANT and boss._visual.scale.y < 0.8, "boss starts slumped and dormant")
	_check(boss._title_bar != null and not boss._title_bar.visible, "title starts hidden")
	_check(boss._chains != null and boss._chains.strand_count() >= 3 and not boss._chains.visible, "boss has chain bindings, hidden while dormant")
	var pacing := boss.get_node("Pacing") as BossPacing
	_check(pacing != null and is_equal_approx(pacing.visual_fps_step, 6.0) and is_equal_approx(pacing.attack_tempo_scale, 0.5), "boss keeps the ~6 fps stutter and half-speed clock")
	# Arena: walls flush with the camera limits, floor in view, room to leap.
	var left := float(arena.get("limit_left"))
	var right := float(arena.get("limit_right"))
	var top := float(arena.get("limit_top"))
	var bottom := float(arena.get("limit_bottom"))
	_check(is_equal_approx(_wall_inner_x("WallLeft", true), left), "left wall is flush with the camera limit (nothing hidden off-screen)")
	_check(is_equal_approx(_wall_inner_x("WallRight", false), right), "right wall is flush with the camera limit")
	_check(bottom >= 60.0 and bottom <= 160.0, "camera shows the arena floor")
	_check(right - left >= 1920.0, "arena is at least 1.5 screens wide")
	_check(-top >= boss.slam_apex + BossPrototype.BODY_HALF_HEIGHT * 2.0 + 60.0, "arena is tall enough for a full leap")
	_check(boss.global_position.x > left + 300.0 and boss.global_position.x < right - 300.0, "boss rests well inside the arena")
	var door := arena.get_node("ExitDoor")
	_check(bool(door.get("locked")), "exit is sealed during the fight")
	var contact := boss.get_node("ContactHitbox/CollisionShape2D") as CollisionShape2D
	var body := boss.get_node("CollisionShape2D") as CollisionShape2D
	var contact_w := (contact.shape as RectangleShape2D).size.x
	_check(contact_w < (body.shape as RectangleShape2D).size.x, "contact core is narrower than the body")
	_check(contact_w + 48.0 < p.roll_speed * p.roll_duration, "a roll is long enough to pass through the contact core")
	_check(is_equal_approx(Engine.time_scale, 1.0), "time scale untouched by setup")

func _test_wake_and_title() -> void:
	p.is_invulnerable = true
	p.global_position = Vector2(boss.global_position.x - boss.wake_range - 300.0, -42.0)
	await _frames(4)
	_check(boss._state == S.DORMANT, "boss stays dormant while the player is far")
	p.global_position = Vector2(boss.global_position.x - boss.wake_range + 40.0, -42.0)
	await _frames(3)
	_check(boss._state == S.AWAKENING and boss._title_bar.visible, "boss wakes on approach and shows its title")
	var took := await _until(func() -> bool: return boss._state == S.IDLE, 200)
	_check(took >= 0 and boss._phase == 1, "boss reaches phase 1 after waking")
	_check(boss._chains.visible, "bindings show once awake")
	_check(boss._is_suppressed() and is_equal_approx(boss._state_delta(1.0), 0.5), "phase 1 clock runs at half speed")
	boss._title_age = boss.title_hold_time + 5.0
	await _frames(3)
	_check(not boss._title_bar.visible, "title fades after its hold time")
	# Camera leans toward the boss during the fight, within its limit.
	var cam := p.get_node("Camera2D") as Camera2D
	await _seconds(1.0)
	_check(cam.position.x > 20.0 and cam.position.x <= boss.camera_lean_max + 0.5, "camera leans toward the boss (%.0f)" % cam.position.x)

# --- 1. Chain Lunge -----------------------------------------------------------

func _test_chain_lunge() -> void:
	# Standing in the lane: the thrown chain hits.
	await _stage(1000.0, 1450.0)
	boss._start_lunge()
	_check(boss._state == S.LUNGE_TELL and boss._last_attack == A.LUNGE, "lunge starts with a tell")
	await _frames(2)
	_check(boss._own_tells.size() >= 1 and boss._tells.boxes.size() >= 1, "lunge tell marks the chain lane")
	var lane: Rect2 = boss._own_tells[0]["rect"]
	var above_floor_bottom := 0.0 - lane.end.y
	_check(above_floor_bottom > 44.0, "chain lane clears a crouching player (bottom %.0f px up)" % above_floor_bottom)
	_check(lane.position.x < p.global_position.x and lane.end.x > p.global_position.x, "lane reaches the player")
	var tell_frames := await _until(func() -> bool: return boss._state == S.LUNGE_THROW, 200)
	var expected := boss.lunge_tell_time / 0.5 * 60.0
	_check(absf(float(tell_frames + 2) - expected) <= 4.0, "phase 1 lunge tell lasts about %.2f s (got %d frames)" % [expected / 60.0, tell_frames + 2])
	await _until(func() -> bool: return boss._state == S.LUNGE_TAUT, 60)
	_check(p.hp == p.max_hp - boss.lunge_chain_damage, "thrown chain hits a standing player once (hp %d)" % p.hp)
	_check(is_equal_approx(boss._chain_len, boss.lunge_chain_reach), "chain flies its full reach in the open")
	await _frames(2)
	_check(not boss._attack_hitbox.monitoring and boss._chain_visual.has_chain(), "planted chain is harmless and stays visible")
	_check(boss._own_tells.size() >= 1, "taut chain marks the path the boss will travel")
	# Stand in the rush path: the body rush hits for more.
	_heal_player()
	p.global_position = Vector2(boss.global_position.x - 260.0, -42.0)
	var start_x := boss.global_position.x
	await _until(func() -> bool: return boss._state == S.LUNGE_PULL, 120)
	_check(boss._state == S.LUNGE_PULL, "boss drags itself along the chain")
	await _until(func() -> bool: return boss._state == S.RECOVER, 120)
	_check(p.hp == p.max_hp - boss.lunge_damage, "body rush hits a standing player for %d (hp %d)" % [boss.lunge_damage, p.hp])
	_check(absf(boss.global_position.x - boss._pull_target_x) < 40.0 and boss.global_position.x < start_x - 150.0, "boss stops short of the chain's end")
	await _frames(2)
	_check(not boss._attack_hitbox.monitoring and boss._attack_shape.disabled and not boss._chain_visual.has_chain(), "lunge leaves no hitbox or chain behind")
	p.is_invulnerable = true
	var recover_frames := await _until(func() -> bool: return boss._state == S.IDLE, 300)
	var recover_expected := boss.lunge_recover_time / 0.5 * 60.0
	_check(absf(float(recover_frames + 2) - recover_expected) <= 5.0, "lunge leaves a %.2f s punish window (got %d frames)" % [recover_expected / 60.0, recover_frames + 2])
	# Crouching ducks the thrown chain.
	await _stage(1000.0, 1450.0)
	Input.action_press("crouch")
	await _frames(4)
	_check(p.is_low_hitbox(), "player is crouched")
	boss._start_lunge()
	await _until(func() -> bool: return boss._state == S.LUNGE_TAUT, 300)
	_check(p.hp == p.max_hp, "crouching ducks under the thrown chain")
	Input.action_release("crouch")
	# Next to a wall the chain is short and the boss never leaves the arena.
	await _stage(120.0, 330.0)
	boss._start_lunge()
	p.is_invulnerable = true
	await _until(func() -> bool: return boss._state == S.RECOVER, 400)
	_check(boss._chain_max < boss.lunge_chain_reach and boss.global_position.x > 80.0, "lunge into a wall stays inside the arena (x %.0f)" % boss.global_position.x)

# --- 2. Leaping Slam ----------------------------------------------------------

func _test_leaping_slam() -> void:
	await _stage(800.0, 1500.0)
	boss._start_slam()
	_check(boss._state == S.SLAM_TELL, "slam starts with a tell")
	await _frames(2)
	_check(absf(boss._slam_target_x - p.global_position.x) < 2.0, "slam aims at the player")
	var mark: Rect2 = boss._own_tells[0]["rect"]
	_check(mark.has_point(Vector2(p.global_position.x, -10.0)) and is_equal_approx(mark.size.x, boss.slam_width), "landing zone is marked on the floor")
	await _until(func() -> bool: return boss._state == S.SLAM_LEAP, 200)
	var target := boss._slam_target_x
	var peak := 0.0
	var air_frames := 0
	while boss._state == S.SLAM_LEAP and air_frames < 240:
		peak = maxf(peak, -BossPrototype.BODY_HALF_HEIGHT - boss.global_position.y)
		if air_frames == 10:
			_check(boss._own_tells.size() >= 1, "landing zone stays marked during the leap")
		air_frames += 1
		await get_tree().physics_frame
	_check(boss._state == S.SLAM_IMPACT, "leap ends in an impact")
	_check(absf(boss.global_position.x - target) < 24.0, "boss lands on the marked spot (off by %.0f px)" % absf(boss.global_position.x - target))
	_check(peak > boss.slam_apex - 30.0 and peak < boss.slam_apex + 30.0, "leap peaks near %.0f px (got %.0f)" % [boss.slam_apex, peak])
	_check(float(air_frames) / 60.0 > 0.8, "leap gives time to leave the zone (%.2f s in the air)" % (float(air_frames) / 60.0))
	await _frames(3)
	_check(p.hp == p.max_hp - boss.slam_damage, "slam hits a player who stayed in the zone for %d (hp %d)" % [boss.slam_damage, p.hp])
	var waves := _projectiles()
	_check(waves.size() == 2, "slam sends two shockwaves (got %d)" % waves.size())
	if waves.size() == 2:
		var w0 := waves[0] as EnemyProjectile
		var w1 := waves[1] as EnemyProjectile
		_check(signf(w0.direction.x) != signf(w1.direction.x), "shockwaves run in opposite directions")
		_check(not w0.deflectable and w0.collision_layer == 16 and w0.collision_mask == 3, "shockwave is an un-deflectable enemy projectile")
		_check(w0.size.y < 177.0 * 0.5, "shockwave is low enough to jump")
		_check(is_equal_approx(w0.lifetime, boss.shockwave_range / boss.shockwave_speed), "shockwave fades after its range")
	p.is_invulnerable = true
	await _until(func() -> bool: return boss._state == S.RECOVER, 60)
	_check(boss._state == S.RECOVER, "slam recovers")
	await _frames(2)
	_check(not boss._attack_hitbox.monitoring, "slam hitbox closes")
	# Outside the zone the impact misses.
	await _stage(800.0, 1500.0)
	boss._start_slam()
	await _until(func() -> bool: return boss._state == S.SLAM_LEAP, 200)
	p.global_position.x = boss._slam_target_x - (boss.slam_width * 0.5 + 24.0 + 30.0)
	await _until(func() -> bool: return boss._state == S.SLAM_IMPACT, 240)
	await _frames(4)
	_check(p.hp == p.max_hp, "stepping out of the marked zone avoids the impact")
	p.is_invulnerable = true
	# A far target is capped and clamped inside the arena.
	await _stage(60.0, 2000.0)
	boss._start_slam()
	await _frames(2)
	_check(boss._slam_target_x >= 2000.0 - boss.slam_max_distance - 1.0, "slam distance is capped")
	await _stage(40.0, 500.0)
	boss._start_slam()
	await _frames(2)
	_check(boss._slam_target_x >= boss.arena_margin - 1.0, "slam target stays clear of the wall")
	p.is_invulnerable = true
	await _until(func() -> bool: return boss._state == S.RECOVER, 400)
	h.clear_field()

# --- 3. Chain Sweep -----------------------------------------------------------

func _test_chain_sweep() -> void:
	await _stage(1260.0, 1500.0)
	boss._start_sweep()
	_check(boss._state == S.SWEEP_TELL, "sweep starts with a tell")
	await _frames(2)
	var lane: Rect2 = boss._own_tells[0]["rect"]
	_check(is_equal_approx(lane.end.y, 0.0) and lane.size.y <= 70.0 and lane.size.y < 177.0 - 40.0, "low sweep lane hugs the floor and can be jumped (%.0f px tall)" % lane.size.y)
	await _until(func() -> bool: return boss._state == S.SWEEP, 200)
	await _until(func() -> bool: return boss._state != S.SWEEP, 60)
	_check(p.hp == p.max_hp - boss.sweep_damage, "low sweep hits a grounded player")
	_check(boss._state == S.RECOVER, "phase 1 sweep is a single sweep")
	# In the air above the lane the low sweep misses.
	await _stage(1260.0, 1500.0)
	p.set_physics_process(false)
	p.global_position = Vector2(1260.0, -42.0 - (boss.sweep_low_height + 14.0))
	boss._start_sweep()
	await _until(func() -> bool: return boss._state == S.RECOVER, 300)
	_check(p.hp == p.max_hp, "jumping clears the low sweep")
	# Phase 2: a high return sweep follows; standing is safe, jumping is not.
	await _stage(1260.0, 1500.0, 2)
	p.set_physics_process(false)
	p.global_position = Vector2(1260.0, -42.0 - (boss.sweep_low_height + 14.0))
	boss._start_sweep()
	await _until(func() -> bool: return boss._state == S.SWEEP_HIGH_TELL, 300)
	_check(boss._state == S.SWEEP_HIGH_TELL and p.hp == p.max_hp, "phase 2 adds a high return sweep")
	await _frames(2)
	var high: Rect2 = boss._own_tells[0]["rect"]
	_check(-high.end.y >= 84.0 + 8.0, "high sweep passes over a standing player (bottom %.0f px up)" % -high.end.y)
	p.set_physics_process(true)
	p.global_position = Vector2(1260.0, -42.0)
	await _until(func() -> bool: return boss._state == S.RECOVER, 300)
	_check(p.hp == p.max_hp, "staying grounded avoids the high sweep")
	await _stage(1260.0, 1500.0, 2)
	boss._start_sweep()
	p.is_invulnerable = true
	await _until(func() -> bool: return boss._state == S.SWEEP_HIGH_TELL, 300)
	_heal_player()
	p.set_physics_process(false)
	p.global_position = Vector2(1260.0, -42.0 - 90.0)
	await _until(func() -> bool: return boss._state == S.RECOVER, 300)
	_check(p.hp == p.max_hp - boss.sweep_damage, "jumping into the high sweep gets hit")
	p.set_physics_process(true)

# --- 4. Dark Orbs -------------------------------------------------------------

func _test_dark_orbs() -> void:
	await _stage(900.0, 1500.0)
	boss._start_orbs()
	_check(boss._state == S.ORB_TELL and boss._orb_total == boss.orb_count, "phase 1 gathers %d orbs" % boss.orb_count)
	var showing := 0
	for charge in boss._orb_charges:
		if charge.visible:
			showing += 1
	_check(showing == boss.orb_count, "gathering orbs are visible during the tell")
	await _until(func() -> bool: return boss._state == S.ORB_CAST, 200)
	await _until(func() -> bool: return boss._state == S.RECOVER, 400)
	var orbs := _projectiles()
	_check(orbs.size() == boss.orb_count, "all orbs are released one by one (got %d)" % orbs.size())
	if orbs.size() >= 1:
		var orb := orbs[0] as EnemyProjectile
		_check(orb.deflectable and orb.round_visual and orb.homing_turn_rate > 0.0 and orb.deflect_target == boss, "orbs are deflectable, homing and return to the boss")
		_check(orb.speed <= 300.0, "orbs are slow (%.0f px/s)" % orb.speed)
		# Homing: after a moment the orb points at the player.
		p.is_invulnerable = true
		await _seconds(0.5)
		if is_instance_valid(orb):
			var to_player := (p.global_position - orb.global_position).normalized()
			_check(orb.direction.dot(to_player) > 0.9, "orb homes toward the player")
		# Strike it back: it flies to the boss and hurts it.
		for other in orbs:
			if other != orb and is_instance_valid(other):
				other.queue_free()
		if is_instance_valid(orb):
			_heal_player()
			p.is_invulnerable = true
			p.global_position = Vector2(900.0, -42.0)
			p._facing = 1.0
			p._sync_facing_visuals()
			orb.global_position = p.global_position + Vector2(70.0, 0.0)
			orb.direction = Vector2.LEFT
			orb.homing_time = 0.0
			var hp_before := boss.hp
			p._buffer_light = p.attack_buffer_time
			var hit_back := await _until(func() -> bool: return not is_instance_valid(orb) or orb.is_deflected(), 30)
			_check(hit_back >= 0 and is_instance_valid(orb) and orb.is_deflected(), "a timed attack deflects the orb")
			if is_instance_valid(orb):
				_check(orb.direction.x > 0.5, "deflected orb heads back at the boss")
			await _until(func() -> bool: return boss.hp < hp_before, 300)
			_check(boss.hp == hp_before - boss.orb_deflected_damage, "returned orb hurts the boss for %d" % boss.orb_deflected_damage)
	await _stage(900.0, 1500.0, 2)
	boss._start_orbs()
	_check(boss._orb_total == boss.orb_count_phase2, "phase 2 gathers %d orbs" % boss.orb_count_phase2)
	h.clear_field()

# --- 5. Shadow Pillars --------------------------------------------------------

func _test_shadow_pillars() -> void:
	await _stage(900.0, 1500.0)
	boss._start_pillars()
	_check(boss._state == S.PILLAR_TELL, "pillars start with a tell")
	await _until(func() -> bool: return _hazards().size() >= 1, 300)
	var seen: Dictionary = {}
	var first := _hazards()[0] as GuardianPillar
	seen[first.get_instance_id()] = true
	_check(first != null and first.phase() == GuardianPillar.Phase.TRACK, "first pillar mark appears and follows")
	_check(absf(first.global_position.x - p.global_position.x) < 4.0 and is_equal_approx(first.global_position.y, 0.0), "mark starts under the player, on the floor")
	p.global_position.x += 110.0
	await _frames(10)
	_check(absf(first.global_position.x - p.global_position.x) < 12.0, "mark follows the player while tracking")
	await _until(func() -> bool: return not is_instance_valid(first) or first.phase() == GuardianPillar.Phase.LOCKED, 60)
	var locked_x := first.global_position.x
	p.global_position.x += 140.0
	await _frames(6)
	_check(is_instance_valid(first) and is_equal_approx(first.global_position.x, locked_x), "locked mark stops following")
	await _until(func() -> bool: return not is_instance_valid(first) or first.is_erupting(), 60)
	_check(is_instance_valid(first) and first.is_erupting(), "pillar erupts after its fuse")
	var total_frames := 0
	while boss._state != S.RECOVER and total_frames < 600:
		for node in _hazards():
			seen[node.get_instance_id()] = true
			# Keep stepping away from every locked mark: no damage.
			var pillar := node as GuardianPillar
			if pillar != null and pillar.phase() == GuardianPillar.Phase.LOCKED and absf(pillar.global_position.x - p.global_position.x) < 110.0:
				p.global_position.x = pillar.global_position.x - 130.0
		total_frames += 1
		await get_tree().physics_frame
	_check(seen.size() == boss.pillar_count, "phase 1 casts %d pillars (saw %d)" % [boss.pillar_count, seen.size()])
	_check(p.hp == p.max_hp, "stepping off each locked mark avoids every pillar")
	await _seconds(1.6)
	_check(_hazards().is_empty(), "pillars clean themselves up")
	# Standing still on a mark gets hit.
	await _stage(900.0, 1500.0)
	var solo := boss._spawn_pillar()
	await _until(func() -> bool: return not is_instance_valid(solo) or solo.phase() == GuardianPillar.Phase.FADE, 200)
	_check(p.hp == p.max_hp - boss.pillar_damage, "standing on a mark is hit by the pillar")
	# A player hanging high on a wall is still reached.
	await _stage(40.0, 1500.0)
	p.set_physics_process(false)
	p.global_position = Vector2(30.0, -640.0)
	boss._floor_y = 0.0
	var tall := boss._spawn_pillar()
	_check(tall.height >= 640.0 + 100.0, "pillar grows to reach a player high on a wall (%.0f px)" % tall.height)
	p.set_physics_process(true)
	h.clear_field()

# --- 6. Falling Chains --------------------------------------------------------

func _test_falling_chains() -> void:
	await _stage(1000.0, 1600.0)
	var picked_rain := false
	for i in 300:
		if boss._pick_single(float(i * 7 % 1500)) == A.RAIN:
			picked_rain = true
	_check(not picked_rain, "falling chains are never used in phase 1")
	boss._enter_phase_two()
	var opener := boss._pick_chain(400.0)
	_check(opener.size() == 1 and opener[0] == A.RAIN, "phase 2 opens with falling chains")
	boss._rain_rest = 0
	boss._last_chain_first = A.NONE
	var chain_has_rain := false
	for i in 300:
		boss._last_chain_first = A.NONE
		if boss._pick_chain(float(i * 7 % 1500)).has(A.RAIN):
			chain_has_rain = true
	_check(chain_has_rain, "falling chains can be chosen in phase 2")
	boss._start_rain()
	_check(boss._state == S.RAIN_TELL and boss._arm_left.visible and boss._arm_right.visible, "falling chains start with raised arms")
	await _until(func() -> bool: return _hazards().size() >= 1, 300)
	var wave0: Array = []
	for node in _hazards():
		wave0.append((node as Node2D).global_position.x)
	wave0.sort()
	_check(wave0.size() >= 4, "first wave marks several columns (%d)" % wave0.size())
	var spaced := true
	for i in range(1, wave0.size()):
		if absf(float(wave0[i]) - float(wave0[i - 1]) - boss.rain_spacing) > 1.0:
			spaced = false
	_check(spaced, "columns are evenly spaced")
	var first_drop := _hazards()[0] as GuardianChainDrop
	_check(first_drop.phase() == GuardianChainDrop.Phase.WARN and first_drop.get_warning_boxes().size() == 1, "columns are marked before they fall")
	# Stand in the gap between a first-wave and a second-wave column: never hit.
	var nearest := float(wave0[0])
	for x in wave0:
		if absf(float(x) - 1000.0) < absf(nearest - 1000.0):
			nearest = float(x)
	p.global_position.x = nearest + boss.rain_spacing * 0.25
	await _until(func() -> bool: return _hazards().size() > wave0.size(), 300)
	var wave1: Array = []
	for node in _hazards():
		var x := (node as Node2D).global_position.x
		if not wave0.has(x):
			wave1.append(x)
	_check(wave1.size() >= 4, "second wave marks its own columns (%d)" % wave1.size())
	var interleaved := true
	for x in wave1:
		var rel := fposmod(float(x) - float(wave0[0]), boss.rain_spacing)
		if absf(rel - boss.rain_spacing * 0.5) > 1.0:
			interleaved = false
	_check(interleaved, "second wave falls in the gaps of the first")
	var gap := boss.rain_spacing * 0.5 - boss.rain_width
	_check(gap >= 48.0 + 16.0, "a player fits between two columns (%.0f px gap)" % gap)
	await _until(func() -> bool: return boss._state == S.RECOVER, 600)
	_check(not boss._arm_left.visible, "arms drop when the cast ends")
	await _seconds(2.2)
	_check(p.hp == p.max_hp, "standing in a gap avoids both waves")
	_check(_hazards().is_empty(), "chains haul themselves back up and clean up")
	# Standing in a column gets hit.
	await _stage(1000.0, 1600.0, 2)
	var drops := boss._spawn_rain_wave(0)
	_check(drops.size() >= 4, "a wave spawns its drops")
	p.global_position.x = drops[1].global_position.x
	await _until(func() -> bool: return not is_instance_valid(drops[1]) or drops[1].phase() == GuardianChainDrop.Phase.PLANTED, 200)
	_check(p.hp == p.max_hp - boss.rain_damage, "standing in a marked column is hit")
	_check(is_equal_approx(drops[1].drop_height, 840.0), "chains fall from the arena ceiling")
	h.clear_field()

# --- Phase 2 chains -----------------------------------------------------------

func _test_phase_two_chains() -> void:
	await _stage(1000.0, 1500.0, 2)
	p.is_invulnerable = true
	_check(is_equal_approx(boss._state_delta(1.0), 0.5 * boss.phase2_tempo_multiplier), "phase 2 clock runs faster")
	boss.ai_enabled = true
	boss._think_timer = 0.0
	await _until(func() -> bool: return boss._state != S.IDLE, 60)
	boss.ai_enabled = false
	_check(boss._chain_active and boss._current_attack != A.NONE, "phase 2 starts a chain of attacks")
	var queued := boss._queue.size()
	# Walk the chain by ending each attack early.
	var guard := 0
	while boss._chain_active and guard < 6:
		boss._finish_attack(boss.recover_time)
		_check(boss._state == S.RECOVER, "chained attacks are joined by a short gap")
		if boss._queue.is_empty() and not boss._chain_active:
			break
		await _until(func() -> bool: return boss._state != S.RECOVER, 120)
		guard += 1
	_check(guard == queued, "every queued attack in the chain is used (%d of %d)" % [guard, queued])
	await _until(func() -> bool: return boss._state == S.EXHAUSTED, 120)
	_check(boss._state == S.EXHAUSTED, "a finished chain leaves the boss exhausted")
	var hp_before := boss.hp
	boss.take_damage(1, 0.0, false)
	_check(boss.hp == hp_before - (1 + boss.exhausted_damage_bonus), "exhausted boss takes bonus damage")
	var exhausted_frames := await _until(func() -> bool: return boss._state != S.EXHAUSTED, 300)
	_check(absf(float(exhausted_frames) / 60.0 - boss.exhaust_time) < 0.15, "exhaustion lasts about %.1f s" % boss.exhaust_time)
	# Falter: tells run slower while the player is nearly dead.
	await _stage(1000.0, 1500.0, 2)
	boss._start_sweep()
	var normal := boss._state_delta(1.0)
	p._set_hp(1)
	h._last_hp = 1
	_check(is_equal_approx(boss._state_delta(1.0), normal * boss.falter_tell_scale), "tells slow down while the player is at 1 HP")
	boss._enter_idle(false)
	_check(is_equal_approx(boss._state_delta(1.0), normal), "only tells slow down, not the rest")
	h.clear_field()

# --- Contact ------------------------------------------------------------------

func _test_contact_and_roll() -> void:
	await _stage(1500.0 - 150.0, 1500.0)
	await _seconds(0.3)
	_check(p.hp == p.max_hp, "standing at striking distance is safe from contact")
	p.global_position.x = 1500.0 - 70.0
	await _frames(4)
	_check(p.hp == p.max_hp - boss.contact_damage, "touching the boss's core hurts")
	# Roll through from the left: no damage thanks to roll i-frames plus the grace.
	await _stage(1500.0 - 112.0, 1500.0)
	Input.action_press("move_right")
	p._buffer_roll = p.roll_buffer_time
	await _seconds(0.9)
	Input.action_release("move_right")
	_check(p.global_position.x > 1500.0 + 84.0, "roll carries the player through to the far side (x %.0f)" % p.global_position.x)
	_check(p.hp == p.max_hp, "rolling through the boss takes no contact damage")
	# The same roll without the grace clips the far edge: this is what the grace is for.
	await _stage(1500.0 - 112.0, 1500.0)
	var grace := boss.contact_roll_grace
	boss.contact_roll_grace = 0.0
	Input.action_press("move_right")
	p._buffer_roll = p.roll_buffer_time
	await _seconds(0.9)
	Input.action_release("move_right")
	boss.contact_roll_grace = grace
	_check(p.hp < p.max_hp, "without the grace the same roll would be clipped")
	# Dash never dodges: dashing into the boss hurts.
	await _stage(1500.0 - 150.0, 1500.0)
	Input.action_press("move_right")
	p._dash_cooldown_timer = 0.0
	p._buffer_dash = p.dash_buffer_time
	await _seconds(0.5)
	Input.action_release("move_right")
	_check(p.hp < p.max_hp, "dash does not dodge the boss's body")

func _test_movement_fallbacks() -> void:
	# Back to the wall, player close in front: the boss must not hop through the player.
	await _stage(360.0, 180.0)
	p.is_invulnerable = true
	boss._start_hop(-1.0)
	_check(boss._state == S.VAULT or boss._state == S.IDLE, "with its back to a wall the boss vaults instead of hopping through the player")
	if boss._state == S.VAULT:
		_check(boss._vault_target_x > p.global_position.x + 150.0, "vault lands beyond the player")
		await _frames(2)
		_check(boss._own_tells.size() >= 1, "vault marks where it will land")
		await _until(func() -> bool: return boss._state == S.IDLE, 300)
		_check(absf(boss.global_position.x - boss._vault_target_x) < 30.0, "vault lands on its mark")
	# Player cornered: vaulting behind them is impossible, so it backs away.
	await _stage(150.0, 420.0)
	p.is_invulnerable = true
	boss._start_vault()
	_check(boss._state == S.HOP or boss._state == S.IDLE, "boss cannot vault into a wall behind a cornered player")
	if boss._state == S.HOP:
		_check(boss.velocity.x > 0.0, "it hops away from the cornered player")
	await _until(func() -> bool: return boss._state == S.IDLE, 200)
	# Open floor hops.
	await _stage(900.0, 1300.0)
	p.is_invulnerable = true
	boss._start_hop(-1.0)
	_check(boss._state == S.HOP and boss.velocity.x > 0.0 and boss.velocity.y < 0.0, "hop out leaves the ground away from the player")
	await _until(func() -> bool: return boss._state == S.IDLE, 200)
	_check(boss.is_on_floor() and boss.global_position.x > 1500.0, "hop lands further away")
	# A cornered player is given room more often than not.
	await _stage(150.0, 380.0)
	p.is_invulnerable = true
	boss._rng.seed = 77
	var gave_room := 0
	for i in 200:
		boss._last_attack = A.NONE
		boss._last_was_move = false
		if boss._pick_single(230.0) == A.HOP_OUT:
			gave_room += 1
		_check(boss._pick_single(230.0) != A.VAULT, "never vaults onto a cornered player")
	_check(gave_room > 50, "boss often backs off a cornered player (%d of 200)" % gave_room)

# --- Surge --------------------------------------------------------------------

func _test_surge() -> void:
	await _stage(1000.0, 1300.0)
	p.has_blessing = true
	# Something already in flight must not survive into the surge.
	boss._spawn_pillar()
	boss._spawn_orb(boss.global_position + Vector2(0.0, -200.0))
	boss._spawn_shockwave(-1.0)
	_check(boss.take_damage(30, 0.0, false) and boss.hp == 30 and boss._phase == 2 and not boss._surged, "phase 2 starts at 30 HP")
	_check(boss.take_damage(999, 0.0, true) and boss.hp == 21 and boss._state == S.SURGE and boss._surged, "one huge hit cannot skip the surge at 21 HP")
	_check(not boss._is_suppressed() and is_equal_approx(boss._state_delta(1.0), 1.0), "surge runs smooth, not stuttered")
	_check(boss._surge_aura.visible and boss._arm_left.visible, "surge shows the dark aura and raised arms")
	_check(not boss._dark_active, "darkness waits for the wind-up")
	await _frames(2)
	_check(_hazards().is_empty() and _projectiles().is_empty(), "the surge clears everything cast before it")
	await _until(func() -> bool: return boss._dark_active, 120)
	_check(p.hp == 1 and p.is_alive(), "surge leaves the player at exactly 1 HP")
	_check(not p.has_blessing and GameState.has_blessing, "surge spends this life's Blessing only")
	_check(boss._surge_overlay.visible and boss._warnings.visible, "room goes dark with warnings drawn above it")
	_check(not p.take_damage(1, Vector2.ZERO), "surge grants immunity")
	await _frames(3)
	var mat := boss._dark_material
	var center: Vector2 = mat.get_shader_parameter("light_center")
	var expected_center: Vector2 = get_viewport().get_canvas_transform() * p.global_position
	_check(center.distance_to(expected_center) < 30.0, "circle of light is centred on the player")
	var rect_size: Vector2 = mat.get_shader_parameter("rect_size")
	_check(rect_size.is_equal_approx(boss._darkness.size) and rect_size.x > 100.0, "light is measured in canvas units (works at any window size)")
	_check(is_equal_approx(float(mat.get_shader_parameter("light_radius")), boss.surge_light_radius), "light radius follows the export")
	_check(boss._warnings.boxes.size() >= 1, "boss's visor glows above the darkness")
	var origin_x := 1300.0
	await _until(func() -> bool: return boss._state == S.RECOVER, 400)
	_check(boss._phase == 2 and boss._state == S.RECOVER, "surge ends in phase 2 recovery")
	_check(absf(boss.global_position.x - origin_x) > 300.0 and absf(boss.global_position.x - p.global_position.x) > 400.0, "boss leaps to the far side")
	_check(boss._dark_active and not boss._surge_aura.visible and not boss._arm_left.visible, "darkness stays, aura and arms drop")
	_check(is_equal_approx(Engine.time_scale, 1.0), "surge never touches Engine.time_scale")
	# Tells stay readable in the dark.
	p.is_invulnerable = true
	boss._enter_idle(false)
	boss._start_slam()
	await _frames(3)
	var has_zone := false
	for box in boss._warnings.boxes:
		var r: Rect2 = box["rect"]
		if is_equal_approx(r.size.x, boss.slam_width):
			has_zone = true
	_check(has_zone, "attack tells are drawn above the darkness")
	boss._enter_idle(false)
	boss._spawn_rain_wave(0)
	await _frames(3)
	_check(boss._warnings.boxes.size() >= 5, "marked columns are drawn above the darkness")
	h.clear_field()
	# Surge never fires twice.
	boss.take_damage(5, 0.0, false)
	_check(boss._state != S.SURGE and boss.hp == 16, "surge happens once per attempt")

## Jan 1 owner note: contact right after the surge must never make death unavoidable.
func _test_surge_safety() -> void:
	var layouts := [
		[300.0, 520.0], [2100.0, 1880.0], [1200.0, 1350.0], [60.0, 200.0], [1150.0, 1100.0], [2340.0, 2200.0], [1300.0, 1215.0],
	]
	for layout in layouts:
		var player_x: float = layout[0]
		var boss_x: float = layout[1]
		await _stage(player_x, boss_x, 2)
		boss.hp = boss.surge_trigger_hp + 2
		boss._surged = false
		boss._rng.seed = 5
		boss.ai_enabled = true
		boss.take_damage(6, 0.0, false)
		_check(boss._state == S.SURGE, "surge starts (%s)" % str(layout))
		await _until(func() -> bool: return p.hp == 1, 120)
		var label := "player %d / boss %d" % [int(player_x), int(boss_x)]
		# The player does nothing at all from here on.
		var t := 0.0
		var invuln_end := -1.0
		var gap_at_invuln_end := 0.0
		var first_attack := -1.0
		var hurt_at := -1.0
		var contact_while_surging := false
		while t < 7.0:
			await get_tree().physics_frame
			t += 1.0 / 60.0
			if invuln_end < 0.0 and p._hurt_invuln_timer <= 0.0:
				invuln_end = t
				gap_at_invuln_end = absf(boss.global_position.x - p.global_position.x)
			if first_attack < 0.0 and boss._current_attack != A.NONE:
				first_attack = t
			if hurt_at < 0.0 and h._lethal:
				hurt_at = t
			if boss._state == S.SURGE and boss._contact_hitbox.overlaps_body(p) and p._hurt_invuln_timer <= 0.0:
				contact_while_surging = true
			if first_attack >= 0.0:
				break
		h._lethal = false
		boss.ai_enabled = false
		_check(invuln_end >= boss.surge_invuln_time - 0.1, "%s: immunity lasts %.1f s" % [label, boss.surge_invuln_time])
		_check(gap_at_invuln_end >= 400.0, "%s: boss is %.0f px away when immunity ends" % [label, gap_at_invuln_end])
		_check(hurt_at < 0.0, "%s: a player who does nothing is not hit before the next tell" % label)
		_check(not contact_while_surging, "%s: boss body never overlaps the player while surging" % label)
		_check(first_attack < 0.0 or first_attack - invuln_end >= 1.0, "%s: next attack starts %.1f s after immunity ends" % [label, first_attack - invuln_end])
	# Even if the player walks into the boss while it is still surging, nothing happens.
	await _stage(1000.0, 1300.0, 2)
	boss.hp = boss.surge_trigger_hp + 1
	boss._surged = false
	boss.take_damage(3, 0.0, false)
	await _until(func() -> bool: return boss._surge_stage == 2, 400)
	p._hurt_invuln_timer = 0.0
	p.global_position = Vector2(boss.global_position.x, -42.0)
	await _frames(20)
	_check(boss._state == S.SURGE and p.hp == 1 and not h._lethal, "the surging boss deals no contact damage")
	h._lethal = false
	p.global_position = Vector2(boss.global_position.x - 500.0, -42.0)

# --- Victory ------------------------------------------------------------------

func _test_death_and_reset() -> void:
	await _stage(1000.0, 1500.0, 2)
	p.is_invulnerable = true
	boss._surged = true
	boss._activate_darkness()
	boss._spawn_pillar()
	boss._spawn_orb(boss.global_position + Vector2(0.0, -220.0))
	boss._start_rain()
	GameState.set_channel("boss_defeated", false, true)
	boss.take_damage(999, 0.0, true)
	_check(boss.is_dead() and boss._state == S.DEAD, "boss dies at 0 HP")
	_check(not boss._title_bar.visible and not boss._visual.visible, "death hides the boss and its title")
	_check(not boss._dark_active and not boss._surge_overlay.visible, "death lifts the darkness")
	_check(GameState.is_channel_active("boss_defeated"), "victory sets the boss_defeated channel")
	_check(bool(arena.get_node("ExitDoor").get("locked")), "exit stays sealed for a moment so the victory can land")
	await _frames(3)
	_check(_hazards().is_empty() and _projectiles().is_empty(), "death clears every hazard and projectile")
	_check(boss._attack_shape.disabled and boss._collision_shape.disabled and not boss._attack_hitbox.monitoring, "dead boss leaves no hitbox")
	_check(not boss._arm_left.visible and boss._tells.boxes.is_empty(), "death clears arms and tells")
	var cam := p.get_node("Camera2D") as Camera2D
	await _seconds(2.5)
	_check(absf(cam.position.x) < 8.0, "camera lean eases back after the fight (%.1f)" % cam.position.x)
	_check(not bool(arena.get_node("ExitDoor").get("locked")), "victory unlocks the exit after the delay")
	p.global_position = Vector2(300.0, -42.0)
	boss._respawn()
	await _frames(2)
	_check(not boss.is_dead() and boss.hp == 60 and boss._state == S.DORMANT and not boss._surged and boss._phase == 0, "retry resets the boss to dormant at 60 HP")
	_check(boss._visual.visible and not boss._collision_shape.disabled and not boss._dark_active, "retry restores the boss and the light")
	arena.get_node("ExitDoor").call("set_locked", true)
	GameState.set_channel("boss_defeated", false, true)

# --- Whole fights -------------------------------------------------------------

func _test_bot_fights() -> void:
	var used: Dictionary = {}
	var wins := 0
	var reached_surge := 0
	var attempts := 6
	for i in attempts:
		var r: Dictionary = await h.run_attempt(2000 + i * 13, 0.2, 200.0)
		for key in (r["attacks"] as Dictionary).keys():
			used[key] = int(used.get(key, 0)) + int(r["attacks"][key])
		if r["win"]:
			wins += 1
		if r["surged"]:
			reached_surge += 1
		_check(r["win"] or r["died"], "fight %d ends in a win or a death, never a stall (boss HP %d after %.0f s)" % [i, r["boss_hp"], r["time"]])
		_check(int(r["out_of_bounds"]) == 0, "fight %d: boss stays inside the arena" % i)
		_check(float(r["longest_state"]) < 6.0, "fight %d: boss never sits in one state too long (%s %.1f s)" % [i, r["longest_state_name"], r["longest_state"]])
		await _frames(3)
		_check(_hazards().is_empty() and _projectiles().is_empty(), "fight %d leaves nothing behind" % i)
	for attack_name in ["LUNGE", "SLAM", "SWEEP", "ORBS", "PILLARS", "RAIN"]:
		_check(int(used.get(attack_name, 0)) > 0, "the fights used %s" % attack_name)
	_check(int(used.get("VAULT", 0)) + int(used.get("HOP_IN", 0)) + int(used.get("HOP_OUT", 0)) > 0, "the boss repositions by leaping")
	_check(reached_surge >= attempts - 1, "a rule-following bot reaches the surge (%d of %d)" % [reached_surge, attempts])
	_check(wins >= 1, "the fight can be won by following the tells (%d of %d)" % [wins, attempts])
	print("BOT_FIGHTS wins=%d/%d surge=%d/%d used=%s" % [wins, attempts, reached_surge, attempts, used])
	_check(is_equal_approx(Engine.time_scale, 1.0), "time scale is normal after the fights")
