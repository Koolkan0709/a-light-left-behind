extends Node

## Headless smoke/contract check for the vertical slice:
## godot --headless --path . res://tests/test_vertical_slice.tscn

var _failures: PackedStringArray = []

func _ready() -> void:
	_run.call_deferred()

func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)
		push_error("TEST FAIL: " + label)

func _run() -> void:
	await get_tree().process_frame

	var floor_body := StaticBody2D.new()
	floor_body.collision_layer = 1
	var floor_shape := CollisionShape2D.new()
	var floor_rect := RectangleShape2D.new()
	floor_rect.size = Vector2(1200, 40)
	floor_shape.shape = floor_rect
	floor_shape.position = Vector2(0, 20)
	floor_body.add_child(floor_shape)
	add_child(floor_body)

	# --- Player contract ---
	var player: Player = load("res://scenes/player.tscn").instantiate()
	add_child(player)
	player.global_position = Vector2(0, -42)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(player.collision_layer == 2, "player on layer 2")
	_check(player.collision_mask == 1, "player mask world only")
	_check(player.hp == player.max_hp and player.hp > 0, "player starts full hp")
	_check(player.get_node_or_null("HUD") is CanvasLayer, "player has HUD CanvasLayer")
	var attack_hitbox := player.get_node("AttackPivot/Hitbox") as Area2D
	_check(attack_hitbox.collision_mask == 4, "player hitbox masks enemy layer 3")
	_check((player.get_node("AttackPivot/Hitbox/CollisionShape2D") as CollisionShape2D).disabled, "player hitbox starts disabled")

	var first_hit: bool = player.take_damage(1, Vector2.ZERO)
	var second_hit: bool = player.take_damage(1, Vector2.ZERO)
	_check(first_hit and not second_hit, "hurt applies once then i-frames block")
	_check(player.hp == player.max_hp - 1, "hp reduced by exactly 1")

	# Invulnerable roll-style hit check.
	player.is_invulnerable = true
	_check(not player.take_damage(1, Vector2.ZERO), "invulnerable player ignores damage")
	player.is_invulnerable = false

	# Hit-stop is single-owner and restores in real time.
	SceneTransition.hit_stop(0.05, 0.05)
	_check(is_equal_approx(Engine.time_scale, 0.05), "hit stop slows time")
	await get_tree().create_timer(0.2, true, false, true).timeout
	_check(is_equal_approx(Engine.time_scale, 1.0), "hit stop restores time scale")
	SceneTransition.cancel_hitstop()
	_check(is_equal_approx(Engine.time_scale, 1.0), "cancel_hitstop restores time scale")

	_check(SceneTransition._resolve_scene_path("uid://xsik3baw2tkg").ends_with("castle_gate.tscn"), "uid scene paths are resolved")

	# --- Dummy contract ---
	var dummy: EnemyBase = load("res://scenes/dummy_enemy.tscn").instantiate()
	add_child(dummy)
	dummy.global_position = Vector2(100, -42)
	await get_tree().physics_frame
	_check(dummy.collision_layer == 4 and dummy.collision_mask == 1, "dummy layers")
	_check(dummy.respawn_delay > 0.0, "dummy is durable (respawns)")
	_check(dummy.contact_damage == 0, "dummy default contact damage is safe (0)")
	var contact: Area2D = dummy.get_node("ContactHitbox")
	_check(contact.collision_layer == 16 and contact.collision_mask == 2, "dummy contact hitbox layers")
	var dummy_hit: bool = dummy.take_damage(1, 400.0)
	_check(dummy_hit and dummy.hp == dummy.max_hp - 1, "dummy takes damage")
	_check(is_zero_approx(dummy.velocity.x), "light hit never knocks back dummy")
	dummy.velocity = Vector2.ZERO
	dummy.take_damage(1, 400.0, true)
	_check(is_equal_approx(dummy.velocity.x, 400.0 * dummy.knockback_multiplier * 1.25), "dummy heavy knockback multiplier applies")
	dummy.velocity = Vector2.ZERO
	var dead_hit: bool = dummy.take_damage(99, 0.0)
	_check(dead_hit and dummy.is_dead() and not dummy._visual.visible, "dummy dies and hides")
	_check(not dummy.take_damage(1, 0.0), "dead dummy ignores damage")
	await get_tree().create_timer(1.9, true, false, true).timeout
	_check(not dummy.is_dead() and dummy.hp == dummy.max_hp and dummy._visual.visible, "dummy respawns with full hp")

	# --- PatrolEnemy contract ---
	var patrol: PatrolEnemy = load("res://scenes/patrol_enemy.tscn").instantiate()
	add_child(patrol)
	patrol.global_position = Vector2(250, -42)
	await get_tree().physics_frame
	_check(patrol.collision_layer == 4 and patrol.collision_mask == 1, "patrol layers")
	_check(patrol.knockback_multiplier < dummy.knockback_multiplier, "patrol resists knockback more than dummy")
	_check(patrol.max_hp > 0, "patrol has hp")
	_check(patrol.contact_damage > 0 and patrol.get_node_or_null("ContactHitbox") is Area2D, "patrol has passive contact hitbox and damage")
	var patrol_attack: Area2D = patrol.get_node("AttackHitbox")
	_check(patrol_attack.collision_layer == 16 and patrol_attack.collision_mask == 2, "patrol attack hitbox layers")
	var shape: CollisionShape2D = patrol.get_node("AttackHitbox/CollisionShape2D")
	_check(shape.disabled and not patrol_attack.monitoring, "patrol attack window starts off")
	var arc_hitbox: Area2D = patrol.get_node("ArcHitbox")
	var arc_visual: Line2D = patrol.get_node("ArcVisual")
	_check(arc_hitbox.collision_layer == 16 and arc_hitbox.collision_mask == 2 and not arc_hitbox.monitoring, "patrol arc hitbox layers and starts off")
	var patrol_hp := patrol.hp
	patrol._enter_telegraph()
	patrol.velocity.x = 0.0
	patrol.take_damage(1, 100.0)
	_check(patrol._state == PatrolEnemy.State.STAGGER, "light hit staggers patrol telegraph")
	_check(patrol.hp == patrol_hp - 1, "patrol takes damage")
	_check(is_equal_approx(patrol.velocity.x, 100.0 * patrol.knockback_multiplier), "light hit knocks back patrol only")
	_check(not patrol_attack.monitoring, "stagger keeps attack window off")
	var player_front := player.light_reach_combo[0] + 30.0
	var patrol_front := shape.position.x + (shape.shape as RectangleShape2D).size.x * 0.5
	_check(player_front - patrol_front >= 20.0, "player front reach beats patrol normal front reach by 20+ px (%s vs %s)" % [player_front, patrol_front])
	_check((shape.shape as RectangleShape2D).size.y <= 60.0, "patrol normal front attack is no longer a tall anti-jump box")
	var patrol_visual: Node2D = patrol.get_node("AttackHitbox/Visual")
	var patrol_visual_rect := patrol_visual.get_node("ColorRect") as ColorRect
	var shape_rect := Rect2(shape.position - (shape.shape as RectangleShape2D).size * 0.5, (shape.shape as RectangleShape2D).size)
	var visual_rect := Rect2(patrol_visual.position + patrol_visual_rect.position, patrol_visual_rect.size)
	_check(shape_rect.position.distance_to(visual_rect.position) <= 0.5 and shape_rect.size.distance_to(visual_rect.size) <= 0.5, "patrol front visible swing matches hitbox exactly")
	_check(is_equal_approx(patrol.attack_range, 78.0) and is_equal_approx(patrol.attack_vertical_range, 142.5), "patrol front attack decision range reduced ~25%")
	_check(is_equal_approx(patrol.anti_jump_range, 112.5) and is_equal_approx(patrol.anti_jump_max_height, 210.0), "patrol anti-jump decision range reduced ~25%")
	_check(is_equal_approx(patrol.arc_radius, 66.0) and is_equal_approx(patrol.arc_thickness, 13.5) and is_equal_approx(arc_visual.width, 13.5) and patrol.arc_pivot.is_equal_approx(Vector2(0.0, -13.5)), "patrol arc visible/hitbox geometry reduced ~25%")
	_check(not patrol._should_use_anti_jump(), "patrol does not use anti-jump on a grounded player")
	# Front swing still reaches a player standing next to Patrol.
	patrol.set_physics_process(false)
	patrol.global_position = Vector2(250, -42)
	patrol.velocity = Vector2.ZERO
	patrol.contact_damage = 0
	player.global_position = patrol.global_position + Vector2(48.0, 0.0)
	player.velocity = Vector2.ZERO
	player.is_invulnerable = false
	player._hurt_invuln_timer = 0.0
	player._hurt_stun_timer = 0.0
	player._set_hp(player.max_hp)
	patrol._player = player
	patrol._facing = 1.0
	patrol._sync_facing()
	patrol._attack_type = PatrolEnemy.AttackType.FRONT
	patrol._enter_attack()
	patrol.set_physics_process(true)
	var adjacent_hp := player.hp
	var adjacent_guard := 0
	while player.hp == adjacent_hp and adjacent_guard < 20:
		await get_tree().physics_frame
		adjacent_guard += 1
	_check(player.hp < adjacent_hp, "patrol front swing still hits a player standing next to it")
	SceneTransition.cancel_hitstop()
	patrol.set_physics_process(false)
	# Anti-jump arc: 0.35 s wind-up, curved sweep from front to overhead, hitbox follows visual points.
	player.is_invulnerable = false
	player._hurt_invuln_timer = 0.0
	player._hurt_stun_timer = 0.0
	player.global_position = patrol.global_position + Vector2(50.0, -110.0)
	player.velocity = Vector2.ZERO
	await get_tree().physics_frame
	player.set_physics_process(false)
	patrol._player = player
	patrol._facing = 1.0
	patrol._sync_facing()
	_check(not player.is_on_floor() and patrol._should_use_anti_jump(), "patrol anti-jump triggers only when player is airborne near/above")
	patrol._enter_telegraph(PatrolEnemy.AttackType.ANTI_JUMP)
	_check(patrol._attack_type == PatrolEnemy.AttackType.ANTI_JUMP and is_equal_approx(patrol._state_timer, 0.35), "patrol anti-jump wind-up is about 0.35 s")
	_check(arc_visual.visible and arc_visual.points.size() >= 5, "patrol anti-jump has a visible arc wind-up")
	var jump_hp := player.hp
	patrol.set_physics_process(true)
	var guard_arc := 0
	while patrol._state != PatrolEnemy.State.ATTACK and guard_arc < 45:
		await get_tree().physics_frame
		guard_arc += 1
	_check(patrol._state == PatrolEnemy.State.ATTACK, "patrol anti-jump enters active sweep after wind-up")
	_check(arc_visual.visible and not patrol._attack_visual.visible, "patrol anti-jump uses only the arc visual")
	var first_arc_y := 0.0
	var last_arc_y := 0.0
	var arc_geometry_ok := true
	var arc_hitbox_synced := true
	var sweep_frames := 0
	while patrol._state == PatrolEnemy.State.ATTACK and sweep_frames < 40:
		var pts := arc_visual.points
		var sum_y := 0.0
		for i in pts.size():
			var rel := pts[i] - patrol.arc_pivot
			if absf(rel.length() - patrol.arc_radius) > 0.5:
				arc_geometry_ok = false
			sum_y += pts[i].y
			if i < patrol._arc_shapes.size() and not patrol._arc_shapes[i].position.is_equal_approx(pts[i]):
				arc_hitbox_synced = false
		var avg_y := sum_y / float(pts.size())
		if sweep_frames == 0:
			first_arc_y = avg_y
		last_arc_y = avg_y
		await get_tree().physics_frame
		sweep_frames += 1
	_check(arc_geometry_ok, "patrol anti-jump visual points lie on the arc")
	_check(arc_hitbox_synced, "patrol anti-jump hitbox follows the visible arc points exactly")
	_check(last_arc_y < first_arc_y - 20.0, "patrol anti-jump arc sweeps upward over its head (%.1f -> %.1f)" % [first_arc_y, last_arc_y])
	_check(not arc_visual.visible, "patrol anti-jump arc hides when the sweep ends")
	_check(player.hp < jump_hp, "patrol anti-jump arc hits a player jumping near/above it")
	SceneTransition.cancel_hitstop()
	# Dashing away during the wind-up escapes the arc.
	player._hurt_invuln_timer = 0.0
	player._hurt_stun_timer = 0.0
	player._set_hp(player.max_hp)
	player.global_position = patrol.global_position + Vector2(50.0, -110.0)
	patrol._enter_telegraph(PatrolEnemy.AttackType.ANTI_JUMP)
	for i in 4:
		await get_tree().physics_frame
	player.global_position = patrol.global_position + Vector2(260.0, -110.0)
	guard_arc = 0
	while patrol._state != PatrolEnemy.State.RECOVER and patrol._state != PatrolEnemy.State.CHASE and patrol._state != PatrolEnemy.State.IDLE and guard_arc < 80:
		await get_tree().physics_frame
		guard_arc += 1
	_check(player.hp == player.max_hp, "patrol anti-jump arc can be escaped by dashing away")
	player.set_physics_process(true)
	patrol.take_damage(99, 0.0)
	await get_tree().physics_frame
	_check(patrol.is_dead() and patrol._state == PatrolEnemy.State.DEAD, "patrol dies")
	_check(not patrol._visual.visible, "dead patrol hidden")
	_check(not patrol_attack.monitoring and not arc_hitbox.monitoring, "dead patrol attack windows off")

	# --- Trap / hazard contract ---
	var trap: Area2D = load("res://scenes/trap_hazard.tscn").instantiate()
	add_child(trap)
	await get_tree().process_frame
	_check(trap.collision_mask == 2, "trap detects player layer 2")
	_check(int(trap.get("mode")) == 0, "trap defaults to damage + knockback")

	# --- Phase B: player combat / movement feel ---
	player.queue_free()
	dummy.queue_free()
	patrol.queue_free()
	trap.queue_free()
	await get_tree().process_frame
	Input.action_release("crouch")
	Input.action_release("jump")
	GameState.reset_defaults()
	SceneTransition.restore_full_stats()
	var p: Player = load("res://scenes/player.tscn").instantiate()
	add_child(p)
	p.global_position = Vector2(-300, -42)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(p.is_on_floor(), "phase B player grounded")
	_check(not p.has_double_jump and not GameState.unlock_ability("double_jump"), "double jump is cut and cannot be unlocked")
	_check(p.has_dash and p.has_roll and not p.has_blessing, "dash/roll default unlocked, blessing locked")
	_check(not p.has_weapon and not p.has_heavy, "new player starts with fists")
	p.unlock_all_for_test = true
	p.refresh_unlocks()
	_check(p.has_weapon and p.has_heavy and p.has_dash and p.has_roll and p.has_blessing and not p.has_double_jump, "test unlock override enables all abilities except double jump")
	p.unlock_all_for_test = false
	p.refresh_unlocks()
	GameState.brother_weapon_1 = true
	GameState.brother_weapon_2 = true
	p.refresh_unlocks()
	_check(p.has_weapon and p.has_heavy, "weapon pickups unlock weapon and heavy attack")
	_check(is_equal_approx(p.roll_cooldown, 0.60) and is_equal_approx(p.dash_cooldown, 0.75), "roll 0.60s and dash 0.75s cooldowns exported")
	_check(p.light_cooldown_combo == [0.25, 0.25, 0.40], "light combo cooldowns [0.25,0.25,0.40]")
	_check(p.light_lunge_combo == [0.0, 0.0, 0.0] and is_zero_approx(p.heavy_lunge), "all light and heavy attack lunges are zero")
	_check(p.light_reach_combo == [69.12, 73.44, 83.16] and is_equal_approx(p.heavy_reach, 75.6), "horizontal light/heavy reach +8% (light 69.12/73.44/83.16, heavy 75.6)")
	_check(p.visual.get_node_or_null("DashRim") == null and not p.visual.has_method("set_dash_cooldown_ratio") and not p.visual.has_method("play_dash_ready_pulse"), "dash cooldown indicator removed completely")
	_check(p.attack_pivot.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF and p.attack_hitbox.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF and p.attack_visual.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF and p.down_visual.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF, "attack visual nodes have physics interpolation off")

	# 3-hit light combo: buffered chain waits out cooldown, zero forward lunge.
	var combo_damages: Array[int] = []
	var attack_start_x := p.global_position.x
	var guard := 0
	for expected_idx in 3:
		p._buffer_light = 0.2
		guard = 0
		while p.get_combo_index() != expected_idx and guard < 60:
			await get_tree().physics_frame
			guard += 1
		combo_damages.append(p._attack_damage)
		guard = 0
		while p._attack_state != Player.AttackState.COOLDOWN and guard < 90:
			await get_tree().physics_frame
			guard += 1
		if expected_idx == 0:
			p._buffer_light = 0.12
			await get_tree().physics_frame
			_check(p._attack_state == Player.AttackState.COOLDOWN, "input buffering does not bypass light cooldown")
			p._buffer_light = 0.0
		guard = 0
		while p._attack_state != Player.AttackState.NONE and guard < 90:
			await get_tree().physics_frame
			guard += 1
	_check(combo_damages == [1, 1, 2], "light combo damage steps [1,1,2] (got %s)" % str(combo_damages))
	_check(absf(p.global_position.x - attack_start_x) < 0.5, "standing light combo does not push player forward")

	# Heavy: 0.30 s windup anticipation before the active hitbox, 0.60 s cooldown, zero lunge.
	_check(is_equal_approx(p.heavy_windup, 0.30) and is_equal_approx(p.heavy_cooldown, 0.60), "heavy attack exports 0.30s windup and 0.60s cooldown")
	_check(p.get("stamina") == null and p.get("max_stamina") == null, "stamina is removed from player")
	var heavy_start_x := p.global_position.x
	p._buffer_heavy = 0.2
	for i in 20:
		await get_tree().physics_frame
		if p._attack_state != Player.AttackState.NONE:
			break
	_check(p._attack_state == Player.AttackState.WINDUP, "heavy starts in windup")
	_check(not p.is_attack_active(), "heavy windup is not active")
	guard = 0
	while not p.is_attack_active() and guard < 60:
		await get_tree().physics_frame
		guard += 1
	_check(p.is_attack_active() and p._attack_kind == Player.AttackKind.HEAVY, "heavy becomes active after windup")
	_check(_visual_matches_hitbox(p, p.attack_visual), "heavy visible swing matches hitbox exactly")
	guard = 0
	while p._attack_state != Player.AttackState.COOLDOWN and guard < 60:
		await get_tree().physics_frame
		guard += 1
	_check(absf(p.global_position.x - heavy_start_x) < 0.5, "standing heavy attack does not push player forward")
	_check(p._heavy_cooldown_timer > 0.4, "heavy enters full cooldown timer")
	p._buffer_heavy = 0.1
	await get_tree().physics_frame
	_check(p._attack_state == Player.AttackState.COOLDOWN, "heavy cooldown cannot be canceled into another heavy")
	p._buffer_heavy = 0.0
	guard = 0
	while p._attack_state != Player.AttackState.NONE and guard < 120:
		await get_tree().physics_frame
		guard += 1

	# Down-air uses its own already-vertical visual, never rotated/tweened, even after a horizontal swing and facing left.
	await _verify_down_air_visual_frames(p, 1.0)
	await _verify_down_air_visual_frames(p, -1.0)
	p._facing = 1.0
	p._sync_facing_visuals()
	await get_tree().physics_frame

	# Dash never dodges; roll dodges ranged/weapon hits; contact hits through both.
	p._hurt_invuln_timer = 0.0
	p._hurt_stun_timer = 0.0
	p.is_invulnerable = false
	p._set_hp(p.max_hp)
	p._dash_timer = 0.18
	_check(p.take_damage(1, Vector2.ZERO, false, false) and p.hp == p.max_hp - 1, "dash does not dodge ranged or weapon attacks")
	p._dash_timer = 0.0
	p._hurt_invuln_timer = 0.0
	p._hurt_stun_timer = 0.0
	p._set_hp(p.max_hp)
	p._dash_timer = 0.18
	_check(p.take_damage(1, Vector2.ZERO, false, true) and p.hp == p.max_hp - 1, "contact damage hits through dash")
	p._dash_timer = 0.0
	p._hurt_invuln_timer = 0.0
	p._hurt_stun_timer = 0.0
	p._set_hp(p.max_hp)
	p._roll_timer = 0.26
	_check(not p.take_damage(1, Vector2.ZERO, false, false), "roll dodges ranged and weapon attacks")
	_check(p.take_damage(1, Vector2.ZERO, false, true) and p.hp == p.max_hp - 1, "contact damage hits through roll")
	p._roll_timer = 0.0
	p._hurt_invuln_timer = 0.0
	p._hurt_stun_timer = 0.0
	p._set_hp(p.max_hp)

	# Down-air requires a weapon.
	p.has_weapon = false
	p._cancel_attack(true)
	p._hurt_stun_timer = 0.0
	p._hurt_invuln_timer = 0.0
	p.global_position = Vector2(-100, -200)
	p.velocity = Vector2.ZERO
	await get_tree().physics_frame
	Input.action_press("crouch")
	p._buffer_light = 0.2
	for i in 6:
		await get_tree().physics_frame
		if p._attack_state != Player.AttackState.NONE:
			break
	Input.action_release("crouch")
	_check(p._attack_dir == Player.AttackDir.HORIZONTAL, "down air attack is disabled without a weapon")
	p._cancel_attack(true)
	p.has_weapon = true
	p._hurt_stun_timer = 0.0
	await get_tree().physics_frame

	# Attack right -> dash/roll left and mirrors; next attack uses newly held direction.
	await _check_attack_then_movement(p, 1.0, "move_left", false)
	await _check_attack_then_movement(p, 1.0, "move_left", true)
	await _check_attack_then_movement(p, -1.0, "move_right", false)
	await _check_attack_then_movement(p, -1.0, "move_right", true)
	await _check_attack_then_movement(p, 1.0, "", false)
	p._cancel_attack(true)
	p._cancel_roll_if_active()
	p._cancel_dash_if_active()
	p._dash_cooldown_timer = 0.0
	p._roll_cooldown_timer = 0.0
	p._light_cooldown_timer = 0.0
	p.global_position = Vector2(-300, -42)
	p.velocity = Vector2.ZERO
	p._facing = 1.0
	p._sync_facing_visuals()
	Input.action_release("move_left")
	Input.action_release("move_right")
	await get_tree().physics_frame
	await get_tree().physics_frame
	p._buffer_light = 0.2
	guard = 0
	while p._attack_state != Player.AttackState.COOLDOWN and guard < 120:
		await get_tree().physics_frame
		guard += 1
	Input.action_press("move_left")
	guard = 0
	while p._attack_state != Player.AttackState.NONE and guard < 120:
		await get_tree().physics_frame
		guard += 1
	_check(p._facing < 0.0, "player can turn during attack cooldown")
	p._buffer_light = 0.2
	guard = 0
	while p._attack_state == Player.AttackState.NONE and guard < 30:
		await get_tree().physics_frame
		guard += 1
	_check(p._attack_facing < 0.0, "next attack uses newly held direction")
	Input.action_release("move_left")
	p._cancel_attack(true)
	p._light_cooldown_timer = 0.0
	p._hurt_stun_timer = 0.0

	# Down-air pogo: bounce off a dummy and damage it once.
	var pogo_dummy: EnemyBase = load("res://scenes/dummy_enemy.tscn").instantiate()
	add_child(pogo_dummy)
	pogo_dummy.global_position = Vector2(-100, -42)
	await get_tree().physics_frame
	p.global_position = Vector2(-100, -105)
	p.velocity = Vector2.ZERO
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_press("crouch")
	p._buffer_light = 0.2
	var pogo_hit := false
	for i in 40:
		await get_tree().physics_frame
		if p.velocity.y <= p.pogo_bounce_velocity * 0.5:
			pogo_hit = true
			break
	Input.action_release("crouch")
	_check(pogo_hit, "down air attack pogo-bounces")
	_check(pogo_dummy.hp == pogo_dummy.max_hp - p.air_down_attack_damage, "pogo damaged dummy once")
	SceneTransition.cancel_hitstop()
	pogo_dummy.queue_free()

	# Air dash: one per airtime; blocked until landing.
	p._cancel_attack(true)
	p.global_position = Vector2(-300, -400)
	p.velocity = Vector2.ZERO
	await get_tree().physics_frame
	await get_tree().physics_frame
	p._air_dashes_left = p.air_dashes_per_airtime
	p._dash_cooldown_timer = 0.0
	p._buffer_dash = 0.3
	for i in 4:
		await get_tree().physics_frame
	_check(p._dash_timer > 0.0 and p._air_dashes_left == 0, "air dash starts and spends charge")
	p._dash_timer = 0.0
	p._dash_cooldown_timer = 0.0
	p.velocity = Vector2.ZERO
	await get_tree().physics_frame
	p._buffer_dash = 0.3
	for i in 4:
		await get_tree().physics_frame
	_check(p._dash_timer <= 0.0, "second air dash blocked until landing")

	# Crouch under a low ceiling: cannot stand until clear.
	p._buffer_dash = 0.0
	p._cancel_dash_if_active()
	p.global_position = Vector2(450, -42)
	p.velocity = Vector2.ZERO
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_press("crouch")
	for i in 5:
		await get_tree().physics_frame
	_check(p.is_low_hitbox(), "crouch lowers hitbox")
	var ceiling := StaticBody2D.new()
	ceiling.collision_layer = 1
	var cshape := CollisionShape2D.new()
	var crect := RectangleShape2D.new()
	crect.size = Vector2(120, 12)
	cshape.shape = crect
	ceiling.add_child(cshape)
	ceiling.position = Vector2(450, -56)
	add_child(ceiling)
	await get_tree().physics_frame
	Input.action_release("crouch")
	for i in 8:
		await get_tree().physics_frame
	_check(p.is_low_hitbox(), "low ceiling blocks standing up")
	ceiling.queue_free()
	for i in 8:
		await get_tree().physics_frame
	_check(not p.is_low_hitbox(), "stands up once ceiling is clear")

	# Wall slide and wall jump (gated by has_wall_jump, not clobbered by GameState refresh).
	p.has_wall_jump = true
	p.refresh_unlocks()
	_check(p.has_wall_jump, "refresh_unlocks does not clobber has_wall_jump")
	var wj_wall := StaticBody2D.new()
	wj_wall.collision_layer = 1
	var wj_shape := CollisionShape2D.new()
	var wj_rect := RectangleShape2D.new()
	wj_rect.size = Vector2(40, 400)
	wj_shape.shape = wj_rect
	wj_wall.add_child(wj_shape)
	wj_wall.position = Vector2(540, -200)
	add_child(wj_wall)
	p.global_position = Vector2(494, -220)
	p.velocity = Vector2(0.0, 400.0)
	Input.action_press("move_right")
	for i in 6:
		await get_tree().physics_frame
	_check(p.is_wall_sliding() and p.velocity.y <= p.wall_slide_max_speed + 1.0, "wall slide clamps fall speed")
	Input.action_press("jump")
	var hop_vel := Vector2.ZERO
	for i in 4:
		await get_tree().physics_frame
		if p.velocity.y < -100.0:
			hop_vel = p.velocity
			break
	_check(hop_vel.x < -200.0 and hop_vel.x > -320.0 and hop_vel.y < -900.0 and p._facing < 0.0, "toward-wall wall jump is a short hop off the wall (got %s)" % str(hop_vel))
	Input.action_release("jump")
	Input.action_release("move_right")
	await get_tree().physics_frame

	# No input (and away input) keeps the long leap.
	Input.action_release("move_left")
	p._wall_jump_lock_timer = 0.0
	p._reset_wall_state()
	p.global_position = Vector2(494, -220)
	p.velocity = Vector2(0.0, 400.0)
	Input.action_press("move_right")
	for i in 6:
		await get_tree().physics_frame
	Input.action_release("move_right")
	Input.action_press("jump")
	var leap_vel := Vector2.ZERO
	for i in 4:
		await get_tree().physics_frame
		if p.velocity.y < -100.0:
			leap_vel = p.velocity
			break
	_check(leap_vel.x < -500.0 and leap_vel.y < -800.0 and p._facing < 0.0, "no-input wall jump is the long leap (got %s)" % str(leap_vel))
	Input.action_release("jump")
	await get_tree().physics_frame

	p._wall_jump_lock_timer = 0.0
	p._reset_wall_state()
	p.global_position = Vector2(494, -220)
	p.velocity = Vector2(0.0, 400.0)
	Input.action_press("move_right")
	for i in 6:
		await get_tree().physics_frame
	Input.action_release("move_right")
	Input.action_press("move_left")
	Input.action_press("jump")
	var away_vel := Vector2.ZERO
	for i in 4:
		await get_tree().physics_frame
		if p.velocity.y < -100.0:
			away_vel = p.velocity
			break
	_check(away_vel.x < -500.0 and away_vel.y < -800.0 and p._facing < 0.0, "away-from-wall wall jump is the long leap (got %s pos=%s busy=%s floor=%s dead=%s hp=%d stun=%.2f vel=%s)" % [str(away_vel), str(p.global_position), str(SceneTransition.is_busy()), str(p.is_on_floor()), str(p._is_dead), p.hp, p._hurt_stun_timer, str(p.velocity)])
	Input.action_release("jump")
	Input.action_release("move_left")
	wj_wall.queue_free()
	await get_tree().physics_frame

	# Toward-wall short hops can climb a 180 px two-wall shaft (the monk climb shaft width).
	var shaft_left := StaticBody2D.new()
	shaft_left.collision_layer = 1
	var shaft_lshape := CollisionShape2D.new()
	var shaft_lrect := RectangleShape2D.new()
	shaft_lrect.size = Vector2(40, 900)
	shaft_lshape.shape = shaft_lrect
	shaft_left.add_child(shaft_lshape)
	shaft_left.position = Vector2(-110, -450)
	add_child(shaft_left)
	var shaft_right := StaticBody2D.new()
	shaft_right.collision_layer = 1
	var shaft_rshape := CollisionShape2D.new()
	var shaft_rrect := RectangleShape2D.new()
	shaft_rrect.size = Vector2(40, 900)
	shaft_rshape.shape = shaft_rrect
	shaft_right.add_child(shaft_rshape)
	shaft_right.position = Vector2(110, -450)
	add_child(shaft_right)
	await get_tree().physics_frame
	p.global_position = Vector2(64, -140)
	p.velocity = Vector2.ZERO
	p._reset_wall_state()
	Input.action_press("move_right")
	var climb_start_y := p.global_position.y
	var jump_down := false
	var climb_ok := false
	for i in 300:
		if not jump_down and not p.is_on_floor() and p._wall_coyote_timer > 0.0 and p.velocity.y > -120.0:
			Input.action_press("jump")
			jump_down = true
		elif jump_down and p._jump_buffer_timer <= 0.0 and p.velocity.y < -200.0:
			Input.action_release("jump")
			jump_down = false
		await get_tree().physics_frame
		if p.global_position.y <= climb_start_y - 520.0:
			climb_ok = true
			break
	Input.action_release("jump")
	Input.action_release("move_right")
	_check(climb_ok, "toward-wall short hops climb a 180 px two-wall shaft (y %.0f -> %.0f)" % [climb_start_y, p.global_position.y])
	shaft_left.queue_free()
	shaft_right.queue_free()
	p.has_wall_jump = false
	p._reset_wall_state()
	await get_tree().physics_frame

	# --- Phase C: VFX, breakable crate, 3 invented enemies ---
	p._cancel_attack(true)
	p._buffer_dash = 0.0
	p._cancel_dash_if_active()
	p.global_position = Vector2(-300, -42)
	p.velocity = Vector2.ZERO
	p._set_hp(p.max_hp - 2)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().create_timer(0.9, true, false, true).timeout
	_check(_count_particles(self) == 0, "movement vfx particles clear on their own")
	VfxHelper.hit_spark(self, Vector2(-520, -60), Color(1.0, 0.82, 0.45, 1.0), true)
	var spawned := _count_particles(self)
	_check(spawned == 1, "vfx helper spawns one-shot particles")
	await get_tree().create_timer(0.9, true, false, true).timeout
	_check(_count_particles(self) == 0, "vfx particles self-free after finishing")

	var crate: BreakableProp = load("res://scenes/breakable_crate.tscn").instantiate()
	crate.max_hp = 2
	crate.pickup_type = "heal"
	crate.pickup_amount = 2
	add_child(crate)
	crate.global_position = Vector2(-150, -24)
	await get_tree().physics_frame
	_check(crate.collision_layer == 5, "crate is solid world (1) and targetable (3)")
	_check(crate.take_damage(1, 0.0), "crate takes a hit")
	_check(crate.hp == 1 and not crate._broken and crate._visual.get_damage_wear() <= 0.5, "crate wears diegetically below half hp")
	crate.take_damage(1, 0.0, true)
	SceneTransition.cancel_hitstop()
	_check(crate._broken, "crate breaks in two hits")
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not is_instance_valid(crate), "broken crate frees itself")
	_check(get_tree().get_nodes_in_group("pickup_orbs").is_empty(), "crate never drops healing orbs")
	var hp_before := p.hp
	p.global_position = Vector2(-150, -42)
	for i in 10:
		await get_tree().physics_frame
	_check(p.hp == hp_before and p.hp < p.max_hp, "breaking a crate does not heal the player")
	var heal_orb := PickupOrb.new()
	heal_orb.pickup_type = "heal"
	heal_orb.amount = 2
	add_child(heal_orb)
	heal_orb.global_position = p.global_position
	for i in 8:
		await get_tree().physics_frame
	_check(p.hp == hp_before, "non-shrine heal orb does not heal")
	heal_orb.queue_free()
	_check(p.get_node("HUD").get_node_or_null("Root/TopLeft/StaminaBar") == null, "HUD stamina bar is removed")

	var stalker: CinderStalker = load("res://scenes/cinder_stalker.tscn").instantiate()
	add_child(stalker)
	stalker.global_position = Vector2(160, -36)
	await get_tree().physics_frame
	_check(stalker.collision_layer == 4 and stalker.collision_mask == 1, "stalker layers")
	_check(stalker.get_node_or_null("VisibleOnScreenEnabler2D") is VisibleOnScreenEnabler2D, "stalker pauses off-screen via enabler")
	_check(stalker.contact_damage > 0 and stalker.knockback_multiplier > 1.0, "stalker is a fragile high-knockback skirmisher")
	stalker._enter_telegraph()
	_check(stalker._state == CinderStalker.State.TELEGRAPH and is_zero_approx(stalker.velocity.x), "stalker telegraph roots in place")
	stalker._enter_pounce()
	_check(stalker._state == CinderStalker.State.POUNCE and stalker.velocity.y < 0.0, "stalker pounce leaps at player")
	stalker.velocity.x = 0.0
	var stalker_hp := stalker.hp
	var stalker_stagger: float = stalker.stagger_time
	stalker.take_damage(1, 200.0, false)
	_check(stalker.hp == stalker_hp - 1 and stalker._state == CinderStalker.State.STAGGER, "light hit gives stalker a short stagger")
	_check(is_equal_approx(stalker._state_timer, stalker_stagger * 0.6), "stalker light stagger is ~60%% of normal stagger time (%.3f)" % stalker._state_timer)
	_check(is_zero_approx(stalker.velocity.x), "light hit does not knock back stalker")
	stalker.take_damage(1, 200.0, true)
	_check(stalker._state == CinderStalker.State.STAGGER and stalker.hp == stalker_hp - 2, "heavy hit staggers stalker")
	_check(is_equal_approx(stalker._state_timer, stalker_stagger * 1.7), "heavy stagger time is unchanged (%.3f)" % stalker._state_timer)
	_check(is_equal_approx(stalker.velocity.x, 200.0 * stalker.knockback_multiplier * 1.25), "heavy hit knockback multiplier applies")
	stalker.take_damage(99, 0.0)
	_check(stalker.is_dead() and not stalker._visual.visible, "stalker dies and hides")
	SceneTransition.cancel_hitstop()
	stalker.queue_free()
	await get_tree().process_frame

	var cantor: PallidCantor = load("res://scenes/pallid_cantor.tscn").instantiate()
	add_child(cantor)
	cantor.global_position = Vector2(360, -45)
	await get_tree().physics_frame
	_check(cantor.collision_layer == 4 and cantor.collision_mask == 1, "cantor layers")
	_check(cantor.contact_damage > 0 and cantor.knockback_multiplier < 1.2, "cantor deals passive contact damage and is fragile")
	_check(cantor.max_hp == 8, "cantor has 8 max hp")
	cantor._state = PallidCantor.State.IDLE
	cantor._facing = 1.0
	cantor.velocity = Vector2.ZERO
	cantor._fire_bolt()
	var bolts := get_tree().get_nodes_in_group("enemy_projectiles")
	_check(bolts.size() == 1 and bolts[0] is EnemyProjectile, "cantor fires a layer-5 projectile")
	var bolt: EnemyProjectile = bolts[0]
	_check(bolt.collision_layer == 16 and bolt.collision_mask == 3, "projectile layers and world/player mask")
	_check(bolt.deflectable and not bolt._deflected, "projectile starts deflectable")
	bolt._deflect()
	_check(bolt._deflected and bolt.collision_mask == 5 and bolt.collision_layer == 0, "deflected bolt retargets world+enemies")
	cantor.velocity.x = 0.0
	cantor.take_damage(1, 200.0, false)
	_check(cantor._state != PallidCantor.State.STAGGER and is_zero_approx(cantor.velocity.x), "light hit neither staggers nor knocks back cantor")
	cantor.take_damage(1, 200.0, true)
	_check(cantor._state == PallidCantor.State.STAGGER and is_equal_approx(cantor.velocity.x, 200.0 * cantor.knockback_multiplier * 1.25), "heavy hit staggers and knocks back cantor")
	cantor.take_damage(99, 0.0, false)
	_check(cantor.is_dead() and not cantor._visual.visible, "cantor dies and hides")
	SceneTransition.cancel_hitstop()
	bolt.queue_free()
	cantor.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(get_tree().get_nodes_in_group("enemy_projectiles").is_empty(), "projectiles are freed with owner/room cleanup")

	var pen: IronPenitent = load("res://scenes/iron_penitent.tscn").instantiate()
	add_child(pen)
	pen.global_position = Vector2(500, -104)
	await get_tree().physics_frame
	_check(pen.collision_layer == 4 and pen.collision_mask == 1, "penitent layers")
	_check(pen.knockback_multiplier < 0.5 and pen.max_hp >= 8 and pen.contact_damage > 0, "penitent is a heavy armored unit with contact damage")
	_check((pen.get_node("CollisionShape2D").shape as RectangleShape2D).size.y >= 200.0, "penitent is at least 200 px tall")
	var slam_area: Area2D = pen.get_node("AttackHitbox")
	var slam_shape: CollisionShape2D = pen.get_node("AttackHitbox/CollisionShape2D")
	_check(slam_area.collision_layer == 16 and slam_area.collision_mask == 2, "penitent slam hitbox layers")
	_check(slam_shape.disabled and not slam_area.monitoring, "penitent slam window starts off")
	pen._state = IronPenitent.State.IDLE
	pen._facing = 1.0
	pen.velocity = Vector2.ZERO
	var pen_hp := pen.hp
	pen.take_damage(2, -300.0, false)
	_check(pen.hp == pen_hp - pen.guard_chip_damage and pen._state == IronPenitent.State.IDLE, "front guard chips light hits without stagger")
	_check(is_zero_approx(pen.velocity.x), "front light hit never knocks back penitent")
	pen.velocity = Vector2.ZERO
	_check(pen.take_damage(2, -300.0, true), "heavy front hit lands")
	_check(pen._state == IronPenitent.State.GUARD_BROKEN and not pen._guard_plate.visible, "heavy front hit breaks guard")
	_check(is_zero_approx(pen.velocity.x), "front heavy hit never knocks back penitent")
	var broken_hp := pen.hp
	pen.velocity = Vector2.ZERO
	pen.take_damage(2, -300.0, false)
	_check(pen.hp == broken_hp - 2 and is_zero_approx(pen.velocity.x), "guard-broken penitent takes full damage without knockback")
	pen._state = IronPenitent.State.IDLE
	pen.velocity = Vector2.ZERO
	pen._facing = 1.0
	var rear_hp := pen.hp
	pen.take_damage(2, 300.0, false)
	_check(pen.hp == rear_hp - 2 and pen._state == IronPenitent.State.IDLE and is_zero_approx(pen.velocity.x), "rear hits deal full damage without stagger or knockback")
	pen.take_damage(99, 0.0, true)
	_check(pen.is_dead() and not pen._visual.visible, "penitent dies and hides")
	SceneTransition.cancel_hitstop()
	pen.queue_free()
	await get_tree().process_frame

	# --- Phase D: The Guardian boss prototype ---
	p.queue_free()
	for stray in get_tree().get_nodes_in_group("enemy_projectiles"):
		stray.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	GameState.reset_defaults()
	SceneTransition.restore_full_stats()
	SceneTransition.cancel_hitstop()
	_check(is_equal_approx(Engine.time_scale, 1.0), "boss tests start at normal time scale")
	p = load("res://scenes/player.tscn").instantiate()
	add_child(p)
	p.global_position = Vector2(-450, -42)
	p.is_invulnerable = true
	await get_tree().physics_frame
	await get_tree().physics_frame

	var test_door: Area2D = load("res://scenes/doorway.tscn").instantiate()
	test_door.name = "ExitDoor"
	test_door.position = Vector2(-580, -70)
	test_door.set("locked", true)
	add_child(test_door)

	var boss: BossPrototype = load("res://scenes/boss_prototype.tscn").instantiate()
	add_child(boss)
	boss.global_position = Vector2(300, -129)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(boss.collision_layer == 4 and boss.collision_mask == 1, "boss layers")
	_check(boss.max_hp == 60 and boss.phase2_hp == 30 and boss.surge_trigger_hp == 21, "boss has 60 HP, phase 2 at 30 HP and surge at 21 HP")
	_check(boss.knockback_multiplier < 0.25 and boss.contact_damage > 0, "boss is durable, knockback resistant and deals contact damage")
	var boss_rect := boss.get_node("Visual/ColorRect") as ColorRect
	_check(boss_rect.size.y >= 225.0 and boss_rect.size.y <= 300.0, "boss placeholder is 225-300 px tall")
	_check(boss.get("hp_bar_size") == null and boss.find_children("*", "ProgressBar", true, false).is_empty(), "boss has zero floating hp bars")
	_check(boss._title_bar is CanvasLayer and not boss._title_bar.visible, "boss title bar starts hidden")
	_check(boss._state == BossPrototype.State.DORMANT and boss._visual.scale.y < 0.8, "boss starts slumped and dormant")
	var pacing: BossPacing = boss.get_node("Pacing") as BossPacing
	_check(is_equal_approx(pacing.visual_fps_step, 6.0) and is_equal_approx(pacing.attack_tempo_scale, 0.5) and pacing.surge_enabled, "pacing helper exposes ~6 fps stepping knobs")
	_check(pacing.tremor_amplitude >= 12.0 and boss._chains != null and boss._chain_rects.size() >= 3, "boss has strong tremor and chain visuals")
	_check(is_equal_approx(Engine.time_scale, 1.0), "boss setup never touches Engine.time_scale")
	for i in 3:
		await get_tree().physics_frame
	_check(boss._state == BossPrototype.State.DORMANT, "boss stays dormant while player is far")

	# Wake on proximity; suppressed local clock + stepped visual + tremor.
	p.global_position = Vector2(-20, -42)
	p.velocity = Vector2.ZERO
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(boss._state == BossPrototype.State.AWAKENING and boss._title_bar.visible, "boss wakes on proximity and shows title bar")
	_check(is_equal_approx(pacing.state_delta(1.0, true, false), 0.5), "suppressed state clock runs at local tempo scale")
	_check(is_equal_approx(pacing.state_delta(1.0, false, false), 1.0), "unsuppressed state clock runs at full speed")
	_check(pacing.consume_visual_tick(0.3, true, false) and not pacing.consume_visual_tick(0.01, true, false), "visual pose steps at visual_fps_step")
	_check(pacing.tremor_offset(0.05, true, false).length() > 0.0 and pacing.tremor_offset(0.05, false, true) == Vector2.ZERO, "tremor only while suppressed")
	boss._visual_frame = 0
	boss._update_chain_visual(true, false)
	var chain_on: Color = boss._chain_rects[0].color
	boss._visual_frame = 1
	boss._update_chain_visual(true, false)
	_check(boss._chains.visible and chain_on != boss._chain_rects[0].color, "boss chains flash between stepped frames")
	_check(is_equal_approx(Engine.time_scale, 1.0), "pacing leaves global time scale alone")
	await get_tree().physics_frame
	_check(boss._state == BossPrototype.State.AWAKENING or boss._state == BossPrototype.State.IDLE, "boss awakening progresses")
	var wake_guard := 0
	while boss._phase < 1 and wake_guard < 120:
		await get_tree().physics_frame
		wake_guard += 1
	_check(boss._phase == 1 and boss._state == BossPrototype.State.IDLE, "boss enters phase 1 after waking")

	# Phase 1: slowed telegraphed lunge, slam and reposition hop.
	_check(boss._is_suppressed() and is_equal_approx(boss._state_delta(1.0), 0.5), "phase 1 idle/attack clock is suppressed")
	boss._start_lunge()
	_check(boss._state == BossPrototype.State.LUNGE_TELEGRAPH and boss._last_attack == 1, "phase 1 lunge starts telegraphed")
	boss._enter_lunge_active()
	await get_tree().physics_frame
	_check(boss._state == BossPrototype.State.LUNGE and boss._attack_hitbox.monitoring and not boss._attack_shape.disabled, "lunge active window enables attack hitbox")
	boss._after_lunge()
	await get_tree().physics_frame
	_check(boss._state == BossPrototype.State.RECOVER and not boss._attack_hitbox.monitoring and boss._attack_shape.disabled, "lunge end closes attack window")
	boss._start_slam()
	_check(boss._state == BossPrototype.State.SLAM_TELEGRAPH and boss._last_attack == 2, "phase 1 slam starts telegraphed")
	boss._enter_slam_active()
	await get_tree().physics_frame
	_check(boss._state == BossPrototype.State.SLAM and boss._attack_hitbox.monitoring, "slam active window enables attack hitbox")
	boss._after_slam()
	await get_tree().physics_frame
	_check(boss._state == BossPrototype.State.RECOVER and boss._recover_next == BossPrototype.RecoverNext.IDLE, "phase 1 slam recovers to idle")
	boss._enter_idle(false)
	boss._start_hop()
	_check(boss._state == BossPrototype.State.HOP and boss.velocity.y < 0.0, "reposition hop leaves the ground")
	var hop_guard := 0
	while boss._state != BossPrototype.State.IDLE and hop_guard < 120:
		await get_tree().physics_frame
		hop_guard += 1
	_check(boss._state == BossPrototype.State.IDLE and boss.is_on_floor(), "reposition hop lands into idle")

	# Phase 2 starts at 30 HP; Surge triggers once at 21 HP even from one huge hit.
	boss._enter_idle(false)
	boss._phase = 1
	p.is_invulnerable = false
	p._hurt_invuln_timer = 0.0
	p.velocity = Vector2.ZERO
	p.has_blessing = true
	GameState.has_blessing = true
	p._set_hp(p.max_hp)
	p.global_position = Vector2(boss.global_position.x - 150.0, -42.0)
	await get_tree().physics_frame
	_check(boss.hp == 60 and boss.take_damage(30, 0.0, false), "boss takes phase-2 threshold hit")
	_check(boss.hp == 30 and boss._phase == 2 and not boss._surged and boss._state != BossPrototype.State.SURGE, "phase 2 starts at 30 HP")
	_check(boss.take_damage(999, 0.0, true), "single huge hit is clamped before surge threshold")
	_check(boss.hp == 21 and boss._state == BossPrototype.State.SURGE and boss._surged and not boss.is_dead(), "single big hit cannot skip the 21 HP Surge")
	_check(not boss._is_suppressed() and is_equal_approx(boss._state_delta(1.0), 1.0), "Surge releases local clock to smooth 60fps")
	_check(boss._surge_aura.visible and boss._chains.visible, "Surge visibly shows dark power taking control")
	_check(boss._arm_left.visible and boss._arm_right.visible, "Surge raises the boss arms")
	_check(not boss._dark_active and not boss._surge_overlay.visible, "Surge darkness waits for the arms-raise windup")
	_check(is_equal_approx(Engine.time_scale, 1.0), "Surge never alters Engine.time_scale")
	var surge_origin_x := boss.global_position.x
	var surge_guard := 0
	while p.has_blessing and surge_guard < 120:
		await get_tree().physics_frame
		surge_guard += 1
	_check(not p.has_blessing and GameState.has_blessing, "blessed surge spends current-life Blessing without losing it permanently")
	_check(p.hp == 1 and p.is_alive(), "dark-power surge leaves the player at 1 HP")
	_check(p.velocity.x < 0.0, "surge knocks the player back")
	_check(boss._dark_active and boss._surge_overlay.visible, "surge floods the room with darkness")
	_check(boss._warnings != null and boss._warnings.visible, "surge keeps a warning layer above the darkness")
	var hp_before_immune := p.hp
	_check(not p.take_damage(1, Vector2.ZERO) and p.hp == hp_before_immune, "surge grants 2 seconds of immunity")
	var fresh_player: Player = load("res://scenes/player.tscn").instantiate()
	add_child(fresh_player)
	_check(fresh_player.has_blessing, "respawned player receives Blessing back from GameState")
	fresh_player.queue_free()
	await get_tree().process_frame
	var phase2_guard := 0
	while boss._state != BossPrototype.State.RECOVER and phase2_guard < 360:
		await get_tree().physics_frame
		phase2_guard += 1
	_check(boss._phase == 2 and boss._surged and boss._state == BossPrototype.State.RECOVER, "Surge ends in phase 2 recovery")
	_check(boss.global_position.x > surge_origin_x + 300.0, "surge leap carries the boss to the far side of the arena")
	_check(absf(boss.global_position.x - p.global_position.x) > 400.0, "surge boss waits on the far side away from the player")
	_check(boss._dark_active and boss._surge_overlay.visible, "surge darkness persists after the surge ends")
	_check(not boss._arm_left.visible and not boss._arm_right.visible and not boss._surge_aura.visible, "surge arms and aura drop when the surge ends")
	_check(is_equal_approx(boss._state_delta(1.0), 0.5 * boss.phase2_tempo_multiplier), "phase 2 runs faster combo tempo")
	p.is_invulnerable = true
	boss._enter_idle(false)
	boss._start_lunge()
	await get_tree().physics_frame
	_check(boss._state == BossPrototype.State.LUNGE_TELEGRAPH and boss._warnings.boxes.size() >= 1, "boss attack warnings stay visible in surge darkness")
	boss._enter_lunge_active()
	await get_tree().physics_frame
	_check(boss._warnings.boxes.size() >= 1, "active attack box is drawn above surge darkness")
	boss._enter_idle(false)

	# Phase 2: combo debuts slam -> lunge -> shockwave, then exhaustion punish window.
	boss._enter_idle(false)
	boss._choose_attack(300.0)
	_check(boss._state == BossPrototype.State.SLAM_TELEGRAPH and boss._combo_step == 0, "phase 2 combo starts with slam")
	boss._enter_slam_active()
	boss._after_slam()
	_check(boss._state == BossPrototype.State.RECOVER and boss._combo_step == 1 and boss._recover_next == BossPrototype.RecoverNext.LUNGE_TELEGRAPH, "phase 2 combo chains slam into lunge")
	boss._start_lunge()
	boss._enter_lunge_active()
	boss._after_lunge()
	_check(boss._state == BossPrototype.State.RECOVER and boss._combo_step == 2 and boss._recover_next == BossPrototype.RecoverNext.SHOCKWAVE_TELEGRAPH, "phase 2 combo chains lunge into shockwave")
	boss._start_shockwave()
	boss._enter_shockwave_cast()
	var waves := get_tree().get_nodes_in_group("enemy_projectiles")
	_check(waves.size() == 1 and waves[0] is EnemyProjectile, "phase 2 shockwave spawns a floor projectile")
	var wave: EnemyProjectile = waves[0]
	_check(not wave.deflectable and wave.collision_layer == 16 and wave.collision_mask == 3, "shockwave is an un-deflectable layer-5 projectile")
	_check(signf(wave.direction.x) == boss._facing and wave.damage == boss.shockwave_damage, "shockwave sweeps in the boss facing direction")
	boss._state_timer = 0.0
	boss._tick_shockwave(0.016)
	_check(boss._state == BossPrototype.State.EXHAUSTED and is_equal_approx(boss._state_timer, boss.exhaust_time), "combo finisher leaves the boss exhausted")
	wave.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(get_tree().get_nodes_in_group("enemy_projectiles").is_empty(), "shockwave cleans up with room/projectile cleanup")
	var exhaust_hp := boss.hp
	boss.take_damage(1, 0.0, false)
	_check(boss.hp == exhaust_hp - (1 + boss.exhausted_damage_bonus), "exhausted boss takes bonus damage")
	_check(boss._state == BossPrototype.State.EXHAUSTED, "exhaustion persists while punished")

	# Victory: hidden title, death burst, exit unlock; respawn resets to dormant.
	boss.take_damage(999, 0.0, true)
	_check(boss.is_dead() and boss._state == BossPrototype.State.DEAD, "boss dies at 0 HP")
	_check(not boss._title_bar.visible and not boss._visual.visible, "boss death hides title bar and visual")
	_check(not boss._dark_active and not boss._surge_overlay.visible, "boss death clears surge darkness")
	_check(not test_door.get("locked"), "boss victory unlocks the exit doorway")
	_check(GameState.is_channel_active("boss_defeated"), "boss victory sets the boss_defeated channel")
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(boss._attack_shape.disabled and boss._collision_shape.disabled and not boss._attack_hitbox.monitoring, "dead boss leaves no active hitbox or collision")
	p.global_position = Vector2(-560, -42)
	p.velocity = Vector2.ZERO
	boss._respawn()
	await get_tree().physics_frame
	_check(not boss.is_dead() and boss.hp == boss.max_hp and boss.hp == 60 and boss._state == BossPrototype.State.DORMANT and not boss._surged, "boss respawn resets to 60 HP dormant and surge-ready")
	_check(not boss._title_bar.visible and boss._visual.visible and not boss._collision_shape.disabled, "boss respawn restores visual and collision")
	_check(not boss._dark_active and not boss._surge_overlay.visible and not boss._arm_left.visible, "retry restores normal light and hides surge arms")
	_check(is_equal_approx(Engine.time_scale, 1.0), "boss fight leaves Engine.time_scale at 1.0")
	boss._awaken()
	var retry_wake_guard := 0
	while boss._state != BossPrototype.State.IDLE and retry_wake_guard < 120:
		await get_tree().physics_frame
		retry_wake_guard += 1
	boss._phase = 1
	_check(boss.take_damage(999, 0.0, true) and boss._state == BossPrototype.State.SURGE and boss.hp == 21 and boss._surged, "Surge works again on retry")
	boss._respawn()
	await get_tree().physics_frame
	_check(not boss.is_dead() and boss.hp == 60 and boss._state == BossPrototype.State.DORMANT and not boss._surged, "retry reset restores boss dormant at 60 HP")
	var boss_surge_damage := boss.surge_damage
	# The dormant boss would keep attacking every later test player in this shared scene.
	boss.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame

	await _run_phase_e_checks(p)
	await _run_phase_f_checks(p)
	await _run_phase_h_checks(p)
	await _run_phase_g_checks(p)
	await _run_phase_part6_checks(p)

	# Dark-power surge never kills, even without Blessing (kept last).
	p.is_invulnerable = false
	p._hurt_invuln_timer = 0.0
	p.has_blessing = false
	GameState.has_blessing = false
	p._set_hp(p.max_hp)
	var surge_hit: bool = p.take_damage(boss_surge_damage, Vector2(-300.0, -120.0), true)
	_check(surge_hit and p.hp == 1 and p.is_alive(), "unblessed dark-power surge leaves 1 HP and never kills")
	_check(not p.has_blessing and not SceneTransition.is_busy(), "unblessed surge neither grants Blessing nor requests a respawn")

	if _failures.is_empty():
		print("VERTICAL_SLICE_TESTS_PASS")
		get_tree().quit(0)
	else:
		print("VERTICAL_SLICE_TESTS_FAIL: " + "; ".join(_failures))
		get_tree().quit(1)

func _run_phase_e_checks(p: Player) -> void:
	# --- Phase E: SaveManager, world kit, checkpoints and menus ---
	var original_save_path: String = SaveManager.save_path
	SaveManager.save_path = "user://test_vertical_slice_save.json"
	SaveManager.delete_save()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveManager.save_path + ".corrupt"))

	GameState.reset_defaults()
	GameState.has_climbing_gear = false
	GameState.has_blessing = true
	GameState.brother_weapon_1 = true
	GameState.brother_weapon_2 = true
	GameState.set_channel("gate_e", true, true)
	GameState.mark_fight_cleared("test::fight")
	GameState.max_hp = 8
	GameState.audio_master = 42.0
	GameState.screen_shake = 35.0
	_check(SaveManager.save_game(), "SaveManager writes a save file")
	_check(SaveManager.has_save(), "SaveManager reports the save file")
	GameState.reset_defaults()
	_check(not GameState.is_fight_cleared("test::fight"), "reset clears remembered locked fights")
	GameState.audio_master = 100.0
	_check(SaveManager.load_game(), "SaveManager loads a valid save")
	_check(GameState.is_fight_cleared("test::fight"), "save round-trip restores cleared fights")
	_check(GameState.has_blessing and GameState.brother_weapon_1 and GameState.brother_weapon_2, "save round-trip restores abilities")
	_check(not GameState.has_climbing_gear, "save round-trip restores climbing gear state")
	var legacy_save: Dictionary = GameState.to_dict()
	var legacy_abilities: Dictionary = legacy_save["abilities"]
	legacy_abilities.erase("climbing_gear")
	_check(GameState.from_dict(legacy_save) and GameState.has_climbing_gear, "older saves without climbing gear keep wall jump available")
	_check(GameState.is_channel_active("gate_e"), "save round-trip restores solved gates")
	_check(GameState.max_hp == 8, "save round-trip restores max HP")
	_check(is_equal_approx(GameState.audio_master, 42.0) and is_equal_approx(GameState.screen_shake, 35.0), "save round-trip restores settings")
	_check(not GameState.to_dict().get("audio", {}).has("show_stamina"), "save data no longer includes show_stamina")

	# Saves are refused while a transition is busy.
	SceneTransition._busy = true
	_check(not SaveManager.can_save() and not SaveManager.save_game(), "SaveManager refuses saves mid-transition")
	SceneTransition._busy = false

	# Corrupt JSON is quarantined and reported as a failed load.
	var corrupt_file := FileAccess.open(SaveManager.save_path, FileAccess.WRITE)
	corrupt_file.store_string("{ not valid json")
	corrupt_file.close()
	_check(not SaveManager.load_game(), "corrupt save fails to load")
	_check(FileAccess.file_exists(SaveManager.save_path + ".corrupt"), "corrupt save is quarantined")
	SaveManager.delete_save()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveManager.save_path + ".corrupt"))
	SaveManager.save_path = original_save_path
	GameState.reset_defaults()

	# Field settings reach camera shake; stamina bar stays removed.
	var hud := p.get_node_or_null("HUD")
	_check(hud != null, "player HUD exists for settings wiring")
	if hud != null:
		_check(hud.get_node_or_null("Root/TopLeft/StaminaBar") == null, "HUD has no stamina bar")
	var cam := p.get_node_or_null("Camera2D") as CameraFeedback
	_check(cam != null, "player camera feedback exists")
	if cam != null:
		GameState.set_setting("screen_shake", 0.0)
		_check(is_zero_approx(cam._shake_scale()), "screen shake setting scales camera trauma")
		GameState.set_setting("screen_shake", 100.0)
		_check(is_equal_approx(cam._shake_scale(), 1.0), "default screen shake is full strength")

	# Ability pickups: dash unlocks, double jump is rejected.
	GameState.reset_to_new_game()
	var dash_pickup: AbilityPickup = load("res://scenes/world/ability_pickup.tscn").instantiate()
	dash_pickup.ability = "dash"
	dash_pickup.global_position = p.global_position
	add_child(dash_pickup)
	for i in 6:
		await get_tree().physics_frame
	_check(GameState.has_dash and not is_instance_valid(dash_pickup), "dash pickup unlocks dash and frees itself")
	var dj_pickup: AbilityPickup = load("res://scenes/world/ability_pickup.tscn").instantiate()
	dj_pickup.ability = "double_jump"
	add_child(dj_pickup)
	await get_tree().process_frame
	_check(not dj_pickup.visible and not GameState.has_ability("double_jump"), "double jump pickup is disabled")
	dj_pickup.queue_free()
	GameState.reset_defaults()
	p.refresh_unlocks()
	_check(not p.has_double_jump, "player keeps double jump disabled")
	await get_tree().process_frame

	# Moving platform travels, carries collision, and resets.
	var mover: MovingPlatform = load("res://scenes/world/moving_platform.tscn").instantiate()
	mover.position = Vector2(900, -400)
	add_child(mover)
	var mover_origin := mover.position
	for i in 20:
		await get_tree().physics_frame
	_check(mover.position.distance_to(mover_origin) > 0.5, "moving platform travels along its offset")
	_check(mover.collision_layer == 1 and mover.sync_to_physics, "moving platform is world collision with physics sync")
	mover.reset()
	await get_tree().physics_frame
	_check(mover.position.distance_to(mover_origin) < 2.0, "moving platform resets to origin")
	mover.queue_free()
	await get_tree().process_frame

	# Crumbling platform shakes, drops collision, then resets intact.
	var crumble: CrumblingPlatform = load("res://scenes/world/crumbling_platform.tscn").instantiate()
	crumble.position = Vector2(p.global_position.x, p.global_position.y + 42.0)
	crumble.shake_time = 0.1
	add_child(crumble)
	for i in 4:
		await get_tree().physics_frame
	_check(crumble.state == CrumblingPlatform.State.SHAKING or crumble.state == CrumblingPlatform.State.FALLEN, "crumbling platform reacts to player contact")
	for i in 20:
		await get_tree().physics_frame
	_check(crumble.state == CrumblingPlatform.State.FALLEN and crumble.collision_layer == 0, "crumbling platform drops collision")
	_check((crumble.get_node("CollisionShape2D") as CollisionShape2D).disabled, "crumbling platform disables its shape")
	crumble.reset()
	_check(crumble.state == CrumblingPlatform.State.INTACT and crumble.collision_layer == 1, "crumbling platform resets intact")
	crumble.queue_free()
	await get_tree().process_frame

	# Pressure plate -> sliding gate channel; lever toggles a channel.
	GameState.set_channel("test_gate", false, false)
	var gate: SlidingGate = load("res://scenes/world/sliding_gate.tscn").instantiate()
	gate.channel = "test_gate"
	gate.position = Vector2(1200, -100)
	add_child(gate)
	var plate: PressurePlate = load("res://scenes/world/pressure_plate.tscn").instantiate()
	plate.channel = "test_gate"
	plate.latch = true
	add_child(plate)
	await get_tree().physics_frame
	_check(not gate.is_open(), "gate starts closed before its channel activates")
	var gate_start := gate.position
	plate._on_body_entered(p)
	_check(plate.is_pressed() and GameState.is_channel_active("test_gate"), "pressure plate drives its channel")
	for i in 40:
		await get_tree().physics_frame
	_check(gate.is_open() and gate.position.y < gate_start.y - 1.0, "sliding gate opens when its channel activates")
	plate._on_body_exited(p)
	_check(plate.is_pressed(), "latched pressure plate stays pressed")
	gate.queue_free()
	plate.queue_free()
	GameState.set_channel("test_gate", false, false)
	await get_tree().process_frame

	var lever: LeverSwitch = load("res://scenes/world/lever_switch.tscn").instantiate()
	lever.channel = "test_lever"
	lever.persistent = false
	lever.one_shot = false
	add_child(lever)
	GameState.set_channel("test_lever", false, false)
	await get_tree().process_frame
	lever._on_body_entered(p)
	_check(lever.is_on() and GameState.is_channel_active("test_lever"), "lever toggles its channel on")
	lever._retrigger_timer = 0.0
	lever._on_body_entered(p)
	_check(not lever.is_on() and not GameState.is_channel_active("test_lever"), "non-one-shot lever toggles back off")
	lever.queue_free()
	GameState.set_channel("test_lever", false, false)
	await get_tree().process_frame

	# Checkpoint shrine heals, lights up and saves the checkpoint.
	SaveManager.save_path = "user://test_vertical_slice_save.json"
	SaveManager.delete_save()
	GameState.reset_defaults()
	var shrine: CheckpointShrine = load("res://scenes/world/checkpoint_shrine.tscn").instantiate()
	shrine.checkpoint_id = "TestShrine"
	add_child(shrine)
	await get_tree().process_frame
	p._set_hp(2)
	GameState.has_blessing = true
	p.has_blessing = false
	shrine._try_activate(p)
	_check(p.hp == p.max_hp and p.has_blessing, "checkpoint shrine heals HP and restores Blessing")
	_check(shrine.is_lit(), "checkpoint shrine lights up after activation")
	_check(GameState.checkpoint_id == "TestShrine" and SaveManager.has_save(), "checkpoint shrine saves checkpoint")
	shrine.queue_free()
	SaveManager.delete_save()
	SaveManager.save_path = original_save_path
	await get_tree().process_frame

	# Toast is non-blocking and self-frees; title screen and pause menu load cleanly.
	Toast.show_toast(self, "Test toast")
	_check(get_node_or_null("Toast") != null, "toast layer is created on the current scene")
	var toast_node := get_node_or_null("Toast")
	if toast_node != null:
		toast_node.queue_free()
	var title_scene: PackedScene = load("res://scenes/title_screen.tscn")
	_check(title_scene != null, "title screen scene loads")
	if title_scene != null:
		var title := title_scene.instantiate()
		add_child(title)
		await get_tree().process_frame
		_check(title.get_node_or_null("Center/Panel/ContinueButton") is Button, "title screen has Continue button")
		_check(title.get_node_or_null("Center/Panel/SettingsPanel") is SettingsPanel, "title screen embeds settings panel")
		title.queue_free()
		await get_tree().process_frame
	_check(PauseMenu != null and not PauseMenu.is_open(), "pause menu autoload starts closed")
	var pause_scene: PackedScene = load("res://scenes/pause_menu.tscn")
	_check(pause_scene != null, "pause menu scene loads")
	PauseMenu.open_pause()
	_check(PauseMenu.is_open() and get_tree().paused, "pause menu pauses the tree")
	_check(is_equal_approx(Engine.time_scale, 1.0), "pause menu never touches Engine.time_scale")
	PauseMenu.close_pause()
	_check(not PauseMenu.is_open() and not get_tree().paused, "pause menu resume unpauses the tree")
	await get_tree().process_frame
	GameState.reset_defaults()

func _load_unadded(scene_path: String) -> Node:
	var packed: PackedScene = load(scene_path)
	if packed == null:
		return null
	return packed.instantiate()

func _room_doorways(scene_path: String) -> Array:
	var out: Array = []
	var root := _load_unadded(scene_path)
	if root == null:
		return out
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		var scr: Variant = node.get_script()
		if scr is Script and String((scr as Script).resource_path).ends_with("doorway.gd"):
			out.append([str(node.get("target_scene")), str(node.get("target_spawn_id")), bool(node.get("locked"))])
		for child in node.get_children():
			stack.append(child)
	root.free()
	return out

func _has_edge(scene_path: String, target_path: String, spawn_id: String) -> bool:
	for edge in _room_doorways(scene_path):
		if SceneTransition._resolve_scene_path(String(edge[0])) == target_path and String(edge[1]) == spawn_id:
			return true
	return false

func _run_phase_f_checks(p: Player) -> void:
	# --- Phase F: connected greybox world backbone ---
	GameState.reset_defaults()
	SceneTransition.restore_full_stats()
	SceneTransition.cancel_hitstop()

	var base: Node = _load_unadded("res://scenes/base_room.tscn")
	_check(base != null, "base room scene loads")
	if base != null:
		var world := base.get_node_or_null("WorldCollision") as TileMapLayer
		var bg := base.get_node_or_null("BgGreybox") as TileMapLayer
		_check(world != null and bg != null, "base room has WorldCollision and BgGreybox TileMapLayers")
		_check(world != null and world.collision_enabled, "base room world collision is enabled")
		_check(bg != null and not bg.collision_enabled, "base room background layer does not collide")
		_check(bg != null and bg.modulate.r < 1.0 and bg.z_index < world.z_index, "base room background layer is darker and behind collision")
		_check(base.get_node_or_null("Player") != null and base.get_node_or_null("SafeRespawn") is Marker2D, "base room has Player and SafeRespawn")
		var scr: Variant = base.get_script()
		_check(scr is Script and String((scr as Script).resource_path).ends_with("room_setup.gd"), "base room uses room_setup.gd")
		base.free()

	var rooms := {
		"res://scenes/world/brother_house.tscn": "BrotherHouse",
		"res://scenes/world/town_start.tscn": "TownStart",
		"res://scenes/world/road_to_castle.tscn": "RoadToCastle",
		"res://scenes/world/monk_journey.tscn": "MonkJourney",
		"res://scenes/world/monk_sanctum.tscn": "MonkSanctum",
		"res://scenes/world/empty_vault_end.tscn": "EmptyVaultEnd",
		"res://scenes/scroll_test.tscn": "ScrollTest",
		"res://scenes/castle_gate.tscn": "CastleGate",
		"res://scenes/castle_interior_test.tscn": "CastleInterior",
		"res://scenes/boss_arena_test.tscn": "BossArena",
	}
	for room_path in rooms.keys():
		var room: Node = _load_unadded(String(room_path))
		_check(room != null, "room loads: %s" % room_path)
		if room == null:
			continue
		_check(room.get_node_or_null("Player") != null, "room has Player: %s" % room_path)
		_check(room.get_node_or_null("SafeRespawn") is Marker2D, "room has SafeRespawn: %s" % room_path)
		var scr: Variant = room.get_script()
		_check(scr is Script and String((scr as Script).resource_path).ends_with("room_setup.gd"), "room uses room_setup.gd: %s" % room_path)
		room.free()

	# Bidirectional doorway graph: every doorway target resolves to a real scene + spawn marker.
	var edges := [
		["res://scenes/world/brother_house.tscn", "res://scenes/world/town_start.tscn", "FromHouse"],
		["res://scenes/world/town_start.tscn", "res://scenes/world/road_to_castle.tscn", "FromTown"],
		["res://scenes/world/road_to_castle.tscn", "res://scenes/world/town_start.tscn", "FromRoad"],
		["res://scenes/world/road_to_castle.tscn", "res://scenes/world/monk_journey.tscn", "FromRoad"],
		["res://scenes/world/monk_journey.tscn", "res://scenes/world/road_to_castle.tscn", "FromJourney"],
		["res://scenes/world/monk_journey.tscn", "res://scenes/world/monk_sanctum.tscn", "FromJourney"],
		["res://scenes/world/monk_sanctum.tscn", "res://scenes/world/monk_journey.tscn", "FromSanctum"],
		["res://scenes/world/monk_sanctum.tscn", "res://scenes/scroll_test.tscn", "FromMonk"],
		["res://scenes/scroll_test.tscn", "res://scenes/world/monk_sanctum.tscn", "FromScrollTest"],
		["res://scenes/scroll_test.tscn", "res://scenes/castle_gate.tscn", "FromApproach"],
		["res://scenes/castle_gate.tscn", "res://scenes/scroll_test.tscn", "FromCastle"],
		["res://scenes/castle_gate.tscn", "res://scenes/castle_interior_test.tscn", "FromCastle"],
		["res://scenes/castle_interior_test.tscn", "res://scenes/castle_gate.tscn", "FromCastleInterior"],
		["res://scenes/castle_interior_test.tscn", "res://scenes/boss_arena_test.tscn", "FromCastleInterior"],
		["res://scenes/boss_arena_test.tscn", "res://scenes/castle_interior_test.tscn", "FromBossArena"],
		["res://scenes/castle_interior_test.tscn", "res://scenes/world/empty_vault_end.tscn", "FromInterior"],
		["res://scenes/world/empty_vault_end.tscn", "res://scenes/castle_interior_test.tscn", "FromVault"],
	]
	for edge in edges:
		var from_path: String = edge[0]
		var to_path: String = edge[1]
		var spawn_id: String = edge[2]
		_check(_has_edge(from_path, to_path, spawn_id), "doorway edge %s -> %s (%s)" % [from_path, to_path, spawn_id])
		var target: Node = _load_unadded(to_path)
		_check(target != null, "doorway target loads: %s" % to_path)
		if target != null:
			_check(target.find_child(spawn_id, true, false) is Marker2D, "spawn marker %s exists in %s" % [spawn_id, to_path])
			target.free()

	# Every doorway in the world resolves its target scene and spawn marker.
	for room_path in rooms.keys():
		for edge in _room_doorways(String(room_path)):
			var target_ref: String = edge[0]
			var resolved := SceneTransition._resolve_scene_path(target_ref)
			_check(not resolved.is_empty() and ResourceLoader.exists(resolved), "doorway target exists: %s -> %s" % [room_path, target_ref])
			var target: Node = _load_unadded(resolved)
			if target != null:
				var sid: String = edge[1]
				_check(sid.is_empty() or target.find_child(sid, true, false) is Marker2D, "doorway spawn marker exists: %s -> %s (%s)" % [room_path, resolved, sid])
				target.free()

	# Story pickups exist in the right stub rooms and cannot be skipped.
	var pickup_probe: Node = _load_unadded("res://scenes/world/ability_pickup.tscn")
	var pickup_col := pickup_probe.get_node_or_null("CollisionShape2D") as CollisionShape2D if pickup_probe != null else null
	var pickup_rect := pickup_col.shape as RectangleShape2D if pickup_col != null else null
	_check(pickup_rect != null and pickup_rect.size.x >= 100.0 and pickup_rect.size.y >= 2000.0, "ability pickup trigger spans the room vertically")
	if pickup_probe != null:
		pickup_probe.free()
	for pickup_case in [["res://scenes/world/road_to_castle.tscn", "BrotherWeapon1", "brother_weapon_1"], ["res://scenes/world/monk_journey.tscn", "DashPickup", "dash"], ["res://scenes/world/monk_sanctum.tscn", "BlessingPickup", "blessing"], ["res://scenes/world/monk_sanctum.tscn", "RollPickup", "roll"], ["res://scenes/castle_gate.tscn", "BrotherWeapon2", "brother_weapon_2"]]:
		var pr: Node = _load_unadded(String(pickup_case[0]))
		var pn: Node = pr.get_node_or_null(String(pickup_case[1])) if pr != null else null
		_check(pn != null and str(pn.get("ability")) == String(pickup_case[2]), "pickup %s (%s) in %s" % [pickup_case[1], pickup_case[2], pickup_case[0]])
		if pr != null:
			pr.free()

	# Sandbox scenes opt into every ability; real-game rooms follow run unlocks except direct/shortcut entry.
	for test_scene_path in ["res://scenes/test_room.tscn", "res://scenes/scroll_test.tscn", "res://scenes/combat_showcase_test.tscn"]:
		var test_scene: Node = _load_unadded(String(test_scene_path))
		var test_player := test_scene.get_node_or_null("Player") as Player if test_scene != null else null
		_check(test_player != null and test_player.unlock_all_for_test, "test scene unlocks all abilities: %s" % test_scene_path)
		if test_scene != null:
			test_scene.free()
	for real_scene_path in ["res://scenes/castle_interior_test.tscn", "res://scenes/boss_arena_test.tscn"]:
		var real_scene: Node = _load_unadded(String(real_scene_path))
		var real_player := real_scene.get_node_or_null("Player") as Player if real_scene != null else null
		_check(real_scene != null and bool(real_scene.get("standalone_unlock_all")) and real_player != null and not real_player.unlock_all_for_test, "real-game scene follows run unlocks: %s" % real_scene_path)
		if real_scene != null:
			real_scene.free()

	# Castle interior showcase contents.
	var interior: Node = _load_unadded("res://scenes/castle_interior_test.tscn")
	_check(interior != null, "castle interior scene instantiates")
	if interior != null:
		_check(int(interior.get("limit_right")) == 5280 and int(interior.get("limit_top")) == -768 and int(interior.get("limit_bottom")) >= 144, "castle interior camera limits cover the multi-tier room and visible pit")
		var pit_vis := interior.get_node_or_null("PitVisuals")
		_check(pit_vis != null and pit_vis.get_node_or_null("PitVoid") != null and pit_vis.get_node_or_null("PitSpikes") is Polygon2D, "castle interior pit has dark void and visible spikes")
		_check(interior.get_node_or_null("CastleShrine") is CheckpointShrine, "castle interior has a checkpoint shrine")
		_check(interior.get_node_or_null("PitPlatform") is MovingPlatform, "castle interior has a moving platform")
		_check(interior.get_node_or_null("Crumble1") is CrumblingPlatform and interior.get_node_or_null("Crumble2") is CrumblingPlatform, "castle interior has crumbling platforms")
		_check(interior.get_node_or_null("GatePlate") is PressurePlate and interior.get_node_or_null("GateLever") is LeverSwitch and interior.get_node_or_null("AlcoveGate") is SlidingGate, "castle interior has pressure plate, lever and sliding gate")
		_check(interior.get_node_or_null("GatePlate").get("channel") == "interior_gate" and interior.get_node_or_null("AlcoveGate").get("channel") == "interior_gate", "interior plate and gate share a channel")
		var trap_a := interior.get_node_or_null("VoidTrapA")
		var trap_b := interior.get_node_or_null("VoidTrapB")
		_check(trap_a is Area2D and trap_b is Area2D, "castle interior has void pit hazards")
		if trap_a != null and trap_b != null:
			_check(int(trap_a.get("mode")) == 1 and trap_a.get("respawn_marker") is Marker2D and (trap_a as Node2D).position.y <= 144.0, "void trap teleports to a respawn marker inside visible pit")
			_check(int(trap_b.get("mode")) == 1 and trap_b.get("respawn_marker") is Marker2D and (trap_b as Node2D).position.y <= 144.0, "second void trap teleports to a respawn marker inside visible pit")
			var spikes_poly := pit_vis.get_node_or_null("PitSpikes") as Polygon2D
			if spikes_poly != null:
				var spike_rect := _polygon_global_rect(spikes_poly)
				var ra := _shape_global_rect(trap_a.get_node("CollisionShape2D") as CollisionShape2D)
				var rb := _shape_global_rect(trap_b.get_node("CollisionShape2D") as CollisionShape2D)
				var covered := Rect2(Vector2(minf(ra.position.x, rb.position.x), minf(ra.position.y, rb.position.y)), Vector2.ZERO)
				covered = covered.expand(ra.end)
				covered = covered.expand(rb.position)
				covered = covered.expand(rb.end)
				_check(covered.encloses(spike_rect) and ra.end.x >= rb.position.x, "castle interior pit spike hit areas cover the full drawn spikes (%s vs %s)" % [str(covered), str(spike_rect)])
		var trap_scene := _load_unadded("res://scenes/trap_hazard.tscn")
		if trap_scene != null:
			var trap_vis := trap_scene.get_node("ColorRect") as ColorRect
			var trap_rect := Rect2(trap_vis.position, trap_vis.size)
			var trap_hit := _shape_global_rect(trap_scene.get_node("CollisionShape2D") as CollisionShape2D)
			_check(trap_rect.encloses(trap_hit) and trap_hit.encloses(trap_rect), "trap hazard hit area matches its visible rect")
			trap_scene.free()
		var crate := interior.get_node_or_null("CrateA") as BreakableProp
		_check(crate != null and crate.pickup_type != "heal" and interior.get_node_or_null("HealCrate") == null, "castle interior has no healing crate")
		_check(interior.get_node_or_null("PatrolEnemy") != null and interior.get_node_or_null("CinderStalker") != null and interior.get_node_or_null("PallidCantor") != null and interior.get_node_or_null("IronPenitent") != null, "castle interior showcases all four enemy types")
		var vault_door := interior.get_node_or_null("VaultDoor")
		_check(vault_door != null and bool(vault_door.get("locked")) and str(vault_door.get("unlock_channel")) == "boss_defeated", "vault door starts locked behind the boss victory channel")
		interior.free()

	# Entry modes: normal play keeps only picked-up abilities; F6 and Arena shortcut unlock all.
	var saved_entered := SceneTransition.scene_entered_via_transition
	var saved_shortcut := SceneTransition.shortcut_unlock_all
	var saved_entry_spawn := SceneTransition.entry_spawn_id
	GameState.reset_to_new_game()
	SceneTransition.scene_entered_via_transition = true
	SceneTransition.shortcut_unlock_all = false
	SceneTransition.restore_full_stats()
	var arena_normal: Node = _load_unadded("res://scenes/boss_arena_test.tscn")
	add_child(arena_normal)
	await get_tree().process_frame
	var arena_normal_player := arena_normal.get_node("Player") as Player
	_check(not arena_normal_player.unlock_all_for_test and not arena_normal_player.has_dash and not arena_normal_player.has_roll and not arena_normal_player.has_weapon and not arena_normal_player.has_blessing, "normal playthrough grants only picked-up abilities in boss arena")
	_check(arena_normal.get_node_or_null("CheckpointShrine") == null and bool(arena_normal.get("healing_disabled")), "boss arena has no healing shrine")
	arena_normal_player._set_hp(2)
	arena_normal_player.heal(5)
	_check(arena_normal_player.hp == 2, "boss arena blocks healing")
	_check(bool(arena_normal.get("retry_at_checkpoint")) and str(arena_normal.get("retry_target_scene")) == "res://scenes/castle_interior_test.tscn", "boss arena retries at the pre-arena shrine")
	arena_normal.queue_free()
	await get_tree().process_frame

	GameState.reset_to_new_game()
	SceneTransition.restore_full_stats()
	SceneTransition.scene_entered_via_transition = false
	SceneTransition.shortcut_unlock_all = false
	var arena_direct: Node = _load_unadded("res://scenes/boss_arena_test.tscn")
	add_child(arena_direct)
	await get_tree().process_frame
	var arena_direct_player := arena_direct.get_node("Player") as Player
	_check(arena_direct_player.unlock_all_for_test and arena_direct_player.has_weapon and arena_direct_player.has_heavy and arena_direct_player.has_dash and arena_direct_player.has_roll and arena_direct_player.has_blessing and not arena_direct_player.has_double_jump, "direct F6 boss arena grants all abilities except double jump")
	_check(SceneTransition.shortcut_unlock_all, "direct F6 standalone run keeps unlock-all for connected scenes")
	arena_direct.queue_free()
	await get_tree().process_frame

	GameState.reset_to_new_game()
	SceneTransition.restore_full_stats()
	SceneTransition.scene_entered_via_transition = true
	SceneTransition.shortcut_unlock_all = true
	var arena_shortcut: Node = _load_unadded("res://scenes/boss_arena_test.tscn")
	add_child(arena_shortcut)
	await get_tree().process_frame
	var arena_shortcut_player := arena_shortcut.get_node("Player") as Player
	_check(arena_shortcut_player.unlock_all_for_test and arena_shortcut_player.has_blessing and arena_shortcut_player.has_weapon, "title Arena shortcut grants all abilities")
	arena_shortcut.queue_free()
	await get_tree().process_frame

	GameState.reset_to_new_game()
	SceneTransition.restore_full_stats()
	SceneTransition.scene_entered_via_transition = true
	SceneTransition.shortcut_unlock_all = false
	var interior_normal: Node = _load_unadded("res://scenes/castle_interior_test.tscn")
	add_child(interior_normal)
	await get_tree().process_frame
	var interior_normal_player := interior_normal.get_node("Player") as Player
	_check(not interior_normal_player.unlock_all_for_test and not interior_normal_player.has_dash and not interior_normal_player.has_blessing, "normal playthrough grants only picked-up abilities in castle interior")
	interior_normal.queue_free()
	await get_tree().process_frame

	# Retry spawns at the pre-arena CastleShrine position with full HP.
	GameState.reset_to_new_game()
	SceneTransition.restore_full_stats()
	SceneTransition.scene_entered_via_transition = true
	SceneTransition.shortcut_unlock_all = false
	SceneTransition.next_spawn_id = "CastleInterior"
	var interior_retry: Node = _load_unadded("res://scenes/castle_interior_test.tscn")
	add_child(interior_retry)
	await get_tree().process_frame
	await get_tree().physics_frame
	var retry_player := interior_retry.get_node("Player") as Player
	var castle_shrine := interior_retry.get_node_or_null("CastleShrine") as CheckpointShrine
	_check(castle_shrine != null and retry_player.global_position.distance_to(castle_shrine.global_position + castle_shrine.respawn_offset) < 2.0, "arena retry spawns at the pre-arena shrine (pos=%s shrine=%s expected=%s)" % [str(retry_player.global_position), str(castle_shrine.global_position if castle_shrine != null else Vector2.ZERO), str(castle_shrine.global_position + castle_shrine.respawn_offset if castle_shrine != null else Vector2.ZERO)])
	_check(retry_player.hp == retry_player.max_hp, "arena retry starts at full HP (hp=%d max=%d)" % [retry_player.hp, retry_player.max_hp])
	interior_retry.queue_free()
	await get_tree().process_frame
	SceneTransition.next_spawn_id = ""
	SceneTransition.scene_entered_via_transition = saved_entered
	SceneTransition.shortcut_unlock_all = saved_shortcut
	SceneTransition.entry_spawn_id = saved_entry_spawn
	SceneTransition.restore_full_stats()
	GameState.reset_defaults()

	# Vault door opens when the boss_defeated channel activates.
	SceneTransition.scene_entered_via_transition = true
	SceneTransition.shortcut_unlock_all = false
	var live_interior: Node = _load_unadded("res://scenes/castle_interior_test.tscn")
	if live_interior != null:
		add_child(live_interior)
		await get_tree().process_frame
		var vd: Node = live_interior.get_node_or_null("VaultDoor")
		_check(vd != null and bool(vd.get("locked")), "vault door is locked before boss victory")
		GameState.set_channel("boss_defeated", true, true)
		await get_tree().process_frame
		_check(vd != null and not bool(vd.get("locked")), "vault door unlocks when boss_defeated activates")
		var seal := live_interior.get_node_or_null("VaultSeal") as CanvasItem
		_check(seal != null and not seal.visible, "vault seal hides when unlocked")
		live_interior.queue_free()
		await get_tree().process_frame
		GameState.set_channel("boss_defeated", false, false)
		GameState.reset_defaults()
		SceneTransition.restore_full_stats()
		SceneTransition.cancel_hitstop()
	SceneTransition.scene_entered_via_transition = saved_entered
	SceneTransition.shortcut_unlock_all = saved_shortcut
	await get_tree().process_frame

func _run_phase_h_checks(p: Player) -> void:
	# --- Phase H: Part 6 Step 1 (house opening, death zones, Gloamwing, 6 fps boss) ---
	GameState.reset_defaults()
	SceneTransition.restore_full_stats()
	SceneTransition.cancel_hitstop()
	Input.action_release("interact")
	Input.action_release("crouch")
	p.set_physics_process(true)
	p.is_invulnerable = false
	p._hurt_invuln_timer = 0.0
	p._hurt_stun_timer = 0.0
	p._cancel_attack(true)
	p._cancel_roll_if_active()
	p._cancel_dash_if_active()
	p._clear_buffers()
	p._set_hp(p.max_hp)
	p.global_position = Vector2(-350, -42)
	p.velocity = Vector2.ZERO
	await get_tree().physics_frame
	await get_tree().physics_frame

	# Safe ledge tracking ignores moving and crumbling platforms.
	_check(p._has_safe_position and p._last_safe_position.distance_to(Vector2(-350, -42)) < 2.0, "solid ground records the last safe ledge")
	var static_safe := p._last_safe_position
	var mover: MovingPlatform = load("res://scenes/world/moving_platform.tscn").instantiate()
	mover.autostart = false
	mover.position = Vector2(-350, -300)
	add_child(mover)
	await get_tree().physics_frame
	p.global_position = Vector2(-350, -356)
	p.velocity = Vector2.ZERO
	var platform_guard := 0
	while not p.is_on_floor() and platform_guard < 30:
		await get_tree().physics_frame
		platform_guard += 1
	_check(p.is_on_floor() and p._last_safe_position.distance_to(static_safe) < 2.0, "moving platform never becomes the safe ledge")
	mover.queue_free()
	await get_tree().process_frame

	var crumble: CrumblingPlatform = load("res://scenes/world/crumbling_platform.tscn").instantiate()
	crumble.position = Vector2(-350, -300)
	add_child(crumble)
	crumble.set_physics_process(false)
	await get_tree().physics_frame
	p.global_position = Vector2(-350, -356)
	p.velocity = Vector2.ZERO
	platform_guard = 0
	while not p.is_on_floor() and platform_guard < 30:
		await get_tree().physics_frame
		platform_guard += 1
	_check(p.is_on_floor() and p._last_safe_position.distance_to(static_safe) < 2.0, "crumbling platform never becomes the safe ledge")
	crumble.queue_free()
	await get_tree().process_frame

	p.global_position = Vector2(-350, -42)
	p.velocity = Vector2.ZERO
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(p._last_safe_position.distance_to(Vector2(-350, -42)) < 2.0, "returning to solid ground refreshes the safe ledge")

	# Death zone costs 1 HP and teleports back to the last safe ledge.
	p._last_safe_position = Vector2(-350, -42)
	p._has_safe_position = true
	p._set_hp(4)
	var death_zone: Area2D = load("res://scenes/world/death_zone.tscn").instantiate()
	death_zone.position = Vector2(-200, -10)
	add_child(death_zone)
	await get_tree().process_frame
	_check(death_zone.collision_mask == 2 and death_zone.get_node_or_null("Spikes") is Polygon2D and death_zone.get_node_or_null("Void") is ColorRect, "death zone is a visible player-layer pit hazard")
	var dz_spikes := death_zone.get_node("Spikes") as Polygon2D
	var dz_rect := _shape_global_rect(death_zone.get_node("CollisionShape2D") as CollisionShape2D)
	_check(dz_rect.encloses(_polygon_global_rect(dz_spikes)), "death zone hit area covers its drawn pit spikes")
	p.global_position = Vector2(-200, -42)
	p.velocity = Vector2.ZERO
	p.set_physics_process(false)
	for i in 5:
		await get_tree().physics_frame
	var fall_start_ms := Time.get_ticks_msec()
	p.set_physics_process(true)
	var busy_guard := 0
	while not SceneTransition.is_busy() and busy_guard < 30:
		await get_tree().physics_frame
		busy_guard += 1
	_check(SceneTransition.is_busy(), "death zone fall starts the respawn fade")
	_check(p._hurt_flash_timer > 0.0 and bool(p.visual.get("_flash")), "fall respawn flashes hurt immediately")
	var hp_during := p.hp
	_check(not p.take_damage(1, Vector2.ZERO) and p.hp == hp_during, "fall respawn blocks damage during the fade")
	Input.action_press("move_right")
	var input_blocked_ok := true
	for i in 5:
		await get_tree().physics_frame
		if absf(p.velocity.x) > 1.0:
			input_blocked_ok = false
	Input.action_release("move_right")
	_check(input_blocked_ok, "fall respawn blocks player input during the fade")
	var teleport_guard := 0
	while SceneTransition.is_busy() and teleport_guard < 3000:
		await get_tree().process_frame
		teleport_guard += 1
	var fall_elapsed_ms := Time.get_ticks_msec() - fall_start_ms
	_check(fall_elapsed_ms >= 600 and fall_elapsed_ms <= 1500, "fall respawn fade out/move/fade in takes ~0.8 s (%d ms)" % fall_elapsed_ms)
	_check(p.hp == 3 and not p._is_dead, "death zone costs exactly 1 HP")
	_check(p.global_position.distance_to(Vector2(-350, -42)) < 2.0, "death zone returns player to the last safe ledge")
	death_zone.queue_free()
	await get_tree().process_frame
	p.is_invulnerable = false
	p._hurt_invuln_timer = 0.0
	p._hurt_stun_timer = 0.0
	p.global_position = Vector2(-350, -42)
	p.velocity = Vector2.ZERO
	await get_tree().physics_frame

	# At 0 HP a death-zone fall is a normal death (respawn requested).
	var dead_player: Player = load("res://scenes/player.tscn").instantiate()
	dead_player.respawn_delay = 3600.0
	add_child(dead_player)
	dead_player.global_position = Vector2(-450, -42)
	await get_tree().physics_frame
	await get_tree().physics_frame
	dead_player._last_safe_position = Vector2(-450, -42)
	dead_player._has_safe_position = true
	dead_player._set_hp(1)
	dead_player.apply_death_zone_fall()
	_check(dead_player.hp == 0 and dead_player._is_dead and SceneTransition.is_busy(), "death zone at 0 HP triggers normal death respawn")
	SceneTransition._busy = false
	SceneTransition.cancel_hitstop()
	dead_player.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# Gloamwing: hover -> telegraph -> swoop, contact damage, heavy stagger only, pogo, rest respawn.
	var gw: Gloamwing = load("res://scenes/gloamwing.tscn").instantiate()
	gw.hover_delay = 5.0
	gw.position = Vector2(-350, -240)
	add_child(gw)
	gw.get_node("VisibleOnScreenEnabler2D").queue_free()
	gw.process_mode = Node.PROCESS_MODE_PAUSABLE
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(gw.collision_layer == 4 and gw.collision_mask == 1 and gw.contact_damage > 0 and gw.get_node_or_null("ContactHitbox") is Area2D, "gloamwing layers and contact hitbox")
	_check(gw.respawn_on_rest and gw.respawn_delay <= 0.0 and gw.find_children("*", "ProgressBar", true, false).is_empty(), "gloamwing rest-respawns and has no HP bar")
	var hover_start := gw.global_position
	for i in 12:
		await get_tree().physics_frame
	_check(gw._state == Gloamwing.State.HOVER and gw.global_position.distance_to(hover_start) > 0.2, "gloamwing hovers around its perch")
	gw._enter_telegraph()
	await get_tree().physics_frame
	_check(gw._state == Gloamwing.State.TELEGRAPH and gw._visual.scale.y < 0.95 and is_equal_approx(gw._visual.modulate.r, gw.telegraph_tint.r), "gloamwing telegraphs with compressed tinted pose")
	gw._enter_swoop()
	_check(gw._state == Gloamwing.State.SWOOP and is_equal_approx(gw.velocity.length(), gw.swoop_speed) and gw.velocity.normalized().dot(gw._swoop_dir.normalized()) > 0.99, "gloamwing swoops along its telegraphed direction")
	gw.set_physics_process(false)
	p.is_invulnerable = false
	p._hurt_invuln_timer = 0.0
	p._hurt_stun_timer = 0.0
	p._set_hp(p.max_hp)
	var p_hp_before_contact := p.hp
	p.global_position = gw.global_position
	p.velocity = Vector2.ZERO
	for i in 5:
		await get_tree().physics_frame
	gw._tick_contact_damage()
	_check(p.hp == p_hp_before_contact - gw.contact_damage, "gloamwing contact damages the player")
	p._hurt_invuln_timer = 0.0
	p._hurt_stun_timer = 0.0
	p._set_hp(p.max_hp)
	p.velocity = Vector2.ZERO
	gw._enter_hover()
	gw.velocity = Vector2.ZERO
	var gw_hp := gw.hp
	_check(gw.take_damage(1, 400.0, false) and gw._state == Gloamwing.State.HOVER and is_zero_approx(gw.velocity.x), "light attack does not stagger gliding enemy")
	_check(gw.take_damage(1, 400.0, true) and gw._state == Gloamwing.State.STAGGER and gw.velocity.x > 0.0 and gw.velocity.y < 0.0, "heavy attack staggers gliding enemy")
	_check(gw.hp == gw_hp - 2, "gloamwing took both hits")
	SceneTransition.cancel_hitstop()

	# Down-air pogo bounces off the flyer and resets the air dash.
	GameState.brother_weapon_1 = true
	p.refresh_unlocks()
	gw.global_position = Vector2(-350, -150)
	gw.velocity = Vector2.ZERO
	gw._enter_hover()
	await get_tree().physics_frame
	p.global_position = Vector2(-350, -213)
	p.velocity = Vector2.ZERO
	p._cancel_attack(true)
	p._hurt_invuln_timer = 0.0
	p._hurt_stun_timer = 0.0
	p._set_hp(p.max_hp)
	await get_tree().physics_frame
	await get_tree().physics_frame
	p._air_dashes_left = 0
	Input.action_press("crouch")
	p._buffer_light = 0.2
	var pogo_hit := false
	for i in 40:
		await get_tree().physics_frame
		if p.velocity.y <= p.pogo_bounce_velocity * 0.5:
			pogo_hit = true
			break
	Input.action_release("crouch")
	_check(pogo_hit and gw.hp == gw_hp - 3, "down-air pogo bounces off gloamwing and damages it")
	_check(p._air_dashes_left == p.air_dashes_per_airtime, "pogo on gloamwing resets air dash")
	SceneTransition.cancel_hitstop()
	p._cancel_attack(true)
	p._clear_buffers()

	# Killing it leaves it dead until a shrine rest brings it back at its perch.
	gw.take_damage(99, 0.0, true)
	_check(gw.is_dead() and gw._state == Gloamwing.State.DEAD and not gw._visual.visible, "gloamwing dies and hides")
	var original_save_path: String = SaveManager.save_path
	SaveManager.save_path = "user://test_vertical_slice_p6_save.json"
	SaveManager.delete_save()
	var rest_shrine: CheckpointShrine = load("res://scenes/world/checkpoint_shrine.tscn").instantiate()
	rest_shrine.checkpoint_id = "P6Rest"
	add_child(rest_shrine)
	await get_tree().process_frame
	rest_shrine._try_activate(p)
	_check(not gw.is_dead() and gw.hp == gw.max_hp and gw._state == Gloamwing.State.HOVER and gw._visual.visible and gw.global_position.distance_to(gw._spawn_position) < 1.0, "shrine rest respawns gloamwing at its perch")
	rest_shrine.queue_free()
	SaveManager.delete_save()
	SaveManager.save_path = original_save_path
	gw.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# New Game house opening: letter + armory gear gate the front door and wall jump.
	GameState.reset_to_new_game()
	var house: Node = load("res://scenes/world/brother_house.tscn").instantiate()
	add_child(house)
	await get_tree().process_frame
	await get_tree().physics_frame
	var house_player := house.get_node("Player") as Player
	var house_door := house.get_node("Door") as Area2D
	var house_logic := house.get_node("HouseLogic")
	_check(house_player != null and house_player.global_position.distance_to(Vector2(220, -42)) < 2.0, "house spawns the player inside")
	_check(bool(house_door.get("locked")) and not GameState.has_climbing_gear and not house_player.has_wall_jump, "house starts with door locked, gear missing and wall jump locked")
	_check(house.get_node("GearIcon").visible and not house.get_node("TextLayer/Panel").visible, "house gear icon shows and letter panel starts hidden")
	var letter_spot := house.get_node("LetterSpot") as Area2D
	var door_shape := house_door.get_node("CollisionShape2D") as CollisionShape2D
	var letter_shape := letter_spot.get_node("CollisionShape2D") as CollisionShape2D
	var door_half := ((door_shape.shape as RectangleShape2D).size.x * 0.5) if door_shape != null else 32.0
	var letter_half := ((letter_shape.shape as RectangleShape2D).size.x * 0.5) if letter_shape != null else 80.0
	_check((house_door.global_position.x - door_half) - (letter_spot.global_position.x + letter_half) >= 48.0, "letter spot is at least one player body width from the door")
	house_player.global_position = Vector2(1560, -42)
	house_player.velocity = Vector2.ZERO
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(not SceneTransition.is_busy(), "locked house door does not travel")
	house_player.global_position = Vector2(1300, -42)
	house_player.velocity = Vector2.ZERO
	await get_tree().physics_frame
	await get_tree().physics_frame
	var prompt := house.get_node("PromptLayer/PromptLabel") as Label
	Input.action_press("interact")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("interact")
	await get_tree().physics_frame
	_check(letter_spot.overlaps_body(house_player) and house.get_node("TextLayer/Panel").visible, "E reads the letter and opens the text panel")
	_check(not prompt.visible or prompt.text.is_empty(), "house prompt hides while the letter panel is open")
	_check(bool(house_door.get("locked")) and bool(house_logic.get("_letter_read")), "letter alone does not open the door")
	house_player.global_position = Vector2(900, -42)
	house_player.velocity = Vector2.ZERO
	for i in 5:
		await get_tree().physics_frame
	_check(not house.get_node("TextLayer/Panel").visible and bool(house_door.get("locked")), "panel closes after leaving the letter spot and door stays locked without gear (panel=%s pOpen=%s proc=%s playerMatch=%s locked=%s pos=%s overlap=%s gear=%s)" % [str(house.get_node("TextLayer/Panel").visible), str(house_logic.get("_panel_open")), str(house_logic.is_physics_processing()), str(house_logic.get("_player") == house_player), str(house_door.get("locked")), str(house_player.global_position), str(letter_spot.overlaps_body(house_player)), str(GameState.has_climbing_gear)])
	house_player.global_position = Vector2(440, -42)
	house_player.velocity = Vector2.ZERO
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_press("interact")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("interact")
	await get_tree().physics_frame
	_check(GameState.has_climbing_gear and GameState.has_ability("climbing_gear") and house_player.has_wall_jump, "E takes climbing gear and unlocks wall jump")
	_check(not bool(house_door.get("locked")) and not house.get_node("DoorSeal").visible and not house.get_node("GearIcon").visible, "letter + gear unlock the house door and hide the gear")
	_check(not house.get_node("TextLayer/Panel").visible, "letter panel stays closed after taking gear")
	var house_toast := house.get_node_or_null("Toast")
	var toast_label: Label = null
	if house_toast != null and house_toast.get_child_count() > 0:
		toast_label = house_toast.get_child(0) as Label
	_check(house_toast != null and toast_label != null and toast_label.text.contains("front door is unlocked"), "taking gear after closing letter shows the unlock toast")
	_check(not prompt.visible or prompt.text.is_empty(), "house prompt hides while a toast is showing")
	_check(house.find_children("Toast", "", false, false).size() == 1, "house shows at most one toast at a time")
	Toast.show_toast(house, "Second toast")
	await get_tree().process_frame
	_check(house.find_children("Toast", "", false, false).size() == 1, "new toast replaces the previous toast instead of stacking")
	house.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# Gear taken while the letter panel is still open must not unlock the door until the panel closes.
	GameState.reset_to_new_game()
	var panel_house: Node = load("res://scenes/world/brother_house.tscn").instantiate()
	add_child(panel_house)
	await get_tree().process_frame
	await get_tree().physics_frame
	var panel_house_player := panel_house.get_node("Player") as Player
	var panel_house_door := panel_house.get_node("Door") as Area2D
	panel_house_player.global_position = Vector2(1300, -42)
	panel_house_player.velocity = Vector2.ZERO
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_press("interact")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("interact")
	await get_tree().physics_frame
	_check(panel_house.get_node("TextLayer/Panel").visible, "second house letter panel opens")
	panel_house.get_node("HouseLogic").call("_take_gear")
	await get_tree().physics_frame
	_check(GameState.has_climbing_gear and bool(panel_house_door.get("locked")) and panel_house.get_node("DoorSeal").visible, "gear taken while the letter panel is open leaves the door locked")
	panel_house_player.global_position = Vector2(900, -42)
	panel_house_player.velocity = Vector2.ZERO
	for i in 5:
		await get_tree().physics_frame
	_check(not panel_house.get_node("TextLayer/Panel").visible and not bool(panel_house_door.get("locked")) and not panel_house.get_node("DoorSeal").visible, "closing the letter panel unlocks the door once gear is owned (panel=%s locked=%s seal=%s pos=%s overlap=%s)" % [str(panel_house.get_node("TextLayer/Panel").visible), str(panel_house_door.get("locked")), str(panel_house.get_node("DoorSeal").visible), str(panel_house_player.global_position), str((panel_house.get_node("LetterSpot") as Area2D).overlaps_body(panel_house_player))])
	_check(panel_house.find_children("Toast", "", false, false).size() == 1, "unlocking after panel close keeps a single toast")
	panel_house.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# After town: road room actually contains a death-zone pit and the flying enemy.
	var road: Node = _load_unadded("res://scenes/world/road_to_castle.tscn")
	_check(road != null and road.get_node_or_null("PitDeathZone") is Area2D and road.get_node_or_null("Gloamwing") is Gloamwing, "road_to_castle places a death zone and gloamwing")
	if road != null:
		road.free()

	Input.action_release("interact")
	Input.action_release("crouch")
	GameState.reset_defaults()
	GameState.brother_weapon_1 = false
	p.set_physics_process(true)
	p.refresh_unlocks()
	p.is_invulnerable = false
	p._hurt_invuln_timer = 0.0
	p._hurt_stun_timer = 0.0
	p._set_hp(p.max_hp)
	p.global_position = Vector2(-350, -42)
	p.velocity = Vector2.ZERO
	SceneTransition.restore_full_stats()
	SceneTransition.cancel_hitstop()
	await get_tree().physics_frame
	await get_tree().physics_frame

func _run_phase_g_checks(p: Player) -> void:
	# --- Phase G: AudioManager hooks, settings buses and locked invariants ---
	GameState.reset_defaults()
	_check(AudioManager != null, "AudioManager autoload exists")
	for bus_name in ["SFX", "Music"]:
		_check(AudioServer.get_bus_index(bus_name) != -1, "AudioManager creates the %s bus" % bus_name)
	for sfx_name in ["light_swing", "hit_light", "hit_heavy", "hurt", "guard_break", "enemy_die", "jump", "dash", "roll", "checkpoint", "gate_open", "boss_surge", "blessing_break", "ui_click"]:
		_check(AudioManager.SFX_NAMES.has(sfx_name), "AudioManager knows sfx hook: %s" % sfx_name)
	var before: int = AudioManager.event_count("ui_click")
	_check(not AudioManager.play_sfx("not_a_real_sfx"), "unknown sfx is a safe no-op")
	_check(not AudioManager.play_sfx("ui_click"), "missing audio file is a safe silent no-op")
	_check(AudioManager.event_count("ui_click") == before + 1, "known sfx hook still records its event")
	_check(not AudioManager.play_music("missing_track"), "missing music track is a safe no-op")
	AudioManager.stop_music()
	_check(AudioManager.has_sfx("ui_click") == ResourceLoader.exists("res://audio/sfx/ui_click.wav"), "audio manager reports sfx availability truthfully")

	GameState.set_setting("audio_master", 50.0)
	_check(is_equal_approx(AudioServer.get_bus_volume_db(0), linear_to_db(0.5)), "master slider drives the Master bus")
	GameState.set_setting("audio_master", 0.0)
	_check(AudioServer.is_bus_mute(0), "master slider at 0 mutes the Master bus")
	GameState.set_setting("audio_master", 80.0)
	_check(not AudioServer.is_bus_mute(0), "master slider above 0 unmutes the Master bus")
	GameState.set_setting("audio_sfx", 40.0)
	_check(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX")), linear_to_db(0.4)), "SFX slider drives the SFX bus")
	GameState.set_setting("audio_music", 30.0)
	_check(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")), linear_to_db(0.3)), "Music slider drives the Music bus")
	GameState.audio_sfx = 80.0
	GameState.audio_music = 55.0
	GameState.set_setting("audio_master", 80.0)

	# Locked invariants: double jump stays cut everywhere.
	_check(not p.has_double_jump, "player has_double_jump stays false")
	_check(not GameState.unlock_ability("double_jump"), "GameState rejects double jump unlocks")
	_check(not GameState.ABILITY_NAMES.has("double_jump"), "double jump is not an ability pickup option")
	for enemy_script in ["res://scripts/enemy_base.gd", "res://scripts/dummy_enemy.gd", "res://scripts/patrol_enemy.gd", "res://scripts/cinder_stalker.gd", "res://scripts/pallid_cantor.gd", "res://scripts/iron_penitent.gd", "res://scripts/gloamwing.gd", "res://scripts/boss_prototype.gd"]:
		var src_script: Script = load(enemy_script)
		var code: String = src_script.source_code if src_script != null else ""
		_check(not code.contains("hp_bar_size") and not code.contains("hp_bar_offset") and not code.contains("func _draw"), "no floating HP bar drawing in %s" % enemy_script)

	# Main scene, physics interpolation, New Game target and time-scale ownership invariants.
	var main_scene := SceneTransition._resolve_scene_path(str(ProjectSettings.get_setting("application/run/main_scene")))
	_check(main_scene.ends_with("title_screen.tscn"), "main scene is title_screen.tscn")
	_check(bool(ProjectSettings.get_setting("physics/common/physics_interpolation")), "physics interpolation is enabled")
	var title_script: Script = load("res://scripts/title_screen.gd")
	var title_constants: Dictionary = title_script.get_script_constant_map() if title_script != null else {}
	_check(String(title_constants.get("START_SCENE", "")) == "res://scenes/world/brother_house.tscn", "New Game starts at brother_house.tscn")
	_check(p.camera.zoom.is_equal_approx(Vector2(1.5, 1.5)), "player Camera2D zoom is (1.5, 1.5)")
	for action_name in ["move_left", "move_right", "jump", "crouch", "light_attack", "heavy_attack", "dash", "roll", "interact", "pause"]:
		_check(InputMap.has_action(action_name), "InputMap has action: %s" % action_name)
		var has_pad := false
		for ev in InputMap.action_get_events(action_name):
			if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				has_pad = true
				break
		_check(has_pad, "action has gamepad binding: %s" % action_name)
	var showcase: Node = _load_unadded("res://scenes/combat_showcase_test.tscn")
	_check(showcase != null, "combat showcase loads")
	if showcase != null:
		var sp := showcase.get_node_or_null("Player") as Player
		_check(sp != null and sp.has_wall_jump, "combat showcase enables has_wall_jump")
		_check(showcase.get_node_or_null("CrateStamina") == null, "combat showcase removes stamina crate")
		showcase.free()
	# No dummy enemies in playable rooms (dummy_enemy.tscn stays available for tests).
	var playable_rooms: Array[String] = [
		"res://scenes/world/brother_house.tscn",
		"res://scenes/world/town_start.tscn",
		"res://scenes/world/road_to_castle.tscn",
		"res://scenes/world/monk_journey.tscn",
		"res://scenes/world/monk_sanctum.tscn",
		"res://scenes/world/empty_vault_end.tscn",
		"res://scenes/scroll_test.tscn",
		"res://scenes/castle_gate.tscn",
		"res://scenes/castle_interior_test.tscn",
		"res://scenes/boss_arena_test.tscn",
		"res://scenes/combat_showcase_test.tscn",
	]
	for room_path in playable_rooms:
		var playable: Node = _load_unadded(String(room_path))
		if playable != null:
			var has_dummy := false
			var stack: Array[Node] = [playable]
			while not stack.is_empty():
				var n: Node = stack.pop_back()
				if n is DummyEnemy:
					has_dummy = true
					break
				for c in n.get_children():
					stack.append(c)
			_check(not has_dummy, "no dummy enemy in playable room: %s" % room_path)
			playable.free()
	_check(ResourceLoader.exists("res://scenes/dummy_enemy.tscn"), "dummy_enemy.tscn kept for tests")
	_check(is_equal_approx(Engine.time_scale, 1.0), "time scale is normal after all system checks")
	_check(not get_tree().paused, "tree is unpaused after all system checks")
	SceneTransition.cancel_hitstop()
	GameState.reset_defaults()

func _visual_matches_hitbox(p: Player, visual: Node2D) -> bool:
	var rect_node := visual.get_node_or_null("ColorRect") as ColorRect
	if rect_node == null or not p.is_attack_active():
		return false
	var a := visual.to_global(rect_node.position)
	var b := visual.to_global(rect_node.position + rect_node.size)
	var visual_rect := Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), Vector2(absf(b.x - a.x), absf(b.y - a.y)))
	var hit_rect := p.get_attack_rect_global()
	return visual_rect.position.distance_to(hit_rect.position) <= 0.5 and visual_rect.size.distance_to(hit_rect.size) <= 0.5

func _verify_down_air_visual_frames(p: Player, facing: float) -> void:
	p._cancel_attack(true)
	p._cancel_roll_if_active()
	p._cancel_dash_if_active()
	p._hurt_invuln_timer = 0.0
	p._hurt_stun_timer = 0.0
	p._light_cooldown_timer = 0.0
	p._heavy_cooldown_timer = 0.0
	p._combo_index = -1
	p._combo_window_timer = 0.0
	p.is_invulnerable = false
	p._set_hp(p.max_hp)
	p._facing = facing
	p._sync_facing_visuals()
	p.global_position = Vector2(-100, -240)
	p.velocity = Vector2.ZERO
	Input.action_release("crouch")
	await get_tree().physics_frame
	await get_tree().physics_frame
	# Horizontal swing first, so the next down attack follows a horizontal pose.
	p._buffer_light = 0.2
	var guard := 0
	while p._attack_state == Player.AttackState.NONE and guard < 20:
		await get_tree().physics_frame
		guard += 1
	guard = 0
	while not p.is_attack_active() and guard < 20:
		await get_tree().physics_frame
		guard += 1
	_check(p._attack_dir == Player.AttackDir.HORIZONTAL and p.attack_visual.visible and not p.down_visual.visible, "horizontal attack shows only horizontal visual facing %s" % str(facing))
	_check(_visual_matches_hitbox(p, p.attack_visual), "horizontal visible swing matches hitbox exactly facing %s" % str(facing))
	p._cancel_attack(true)
	await get_tree().physics_frame
	p.global_position = Vector2(-100, -240)
	p.velocity = Vector2.ZERO
	Input.action_press("crouch")
	p._buffer_light = 0.2
	guard = 0
	while p._attack_state == Player.AttackState.NONE and guard < 20:
		await get_tree().physics_frame
		guard += 1
	Input.action_release("crouch")
	_check(p._attack_dir == Player.AttackDir.DOWN and p.down_visual.visible and not p.attack_visual.visible, "down air attack shows only its own vertical visual facing %s" % str(facing))
	var frames := 0
	var angle_ok := true
	var rect_ok := true
	while p._attack_state != Player.AttackState.NONE and frames < 120:
		if not is_zero_approx(p.down_visual.rotation) or not is_zero_approx(p.down_visual.rotation_degrees) or not p.down_visual.scale.is_equal_approx(Vector2.ONE):
			angle_ok = false
		if p.attack_visual.visible:
			angle_ok = false
		if p.is_attack_active():
			if not p.down_visual.visible:
				angle_ok = false
			if not _visual_matches_hitbox(p, p.down_visual):
				rect_ok = false
		await get_tree().physics_frame
		frames += 1
	_check(angle_ok and frames > 2, "down air visual is never rotated/tweened through an angle facing %s (%s frames)" % [str(facing), str(frames)])
	_check(rect_ok, "down air visible swing matches hitbox exactly facing %s" % str(facing))
	p._cancel_attack(true)
	p._light_cooldown_timer = 0.0
	p._hurt_stun_timer = 0.0
	await get_tree().physics_frame

func _check_attack_then_movement(p: Player, attack_facing: float, hold_action: String, use_roll: bool) -> void:
	p._cancel_attack(true)
	p._cancel_roll_if_active()
	p._cancel_dash_if_active()
	p._hurt_invuln_timer = 0.0
	p._hurt_stun_timer = 0.0
	p._dash_cooldown_timer = 0.0
	p._roll_cooldown_timer = 0.0
	p._light_cooldown_timer = 0.0
	p._heavy_cooldown_timer = 0.0
	p._combo_index = -1
	p._combo_window_timer = 0.0
	p.global_position = Vector2(-300, -42)
	p.velocity = Vector2.ZERO
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("crouch")
	p._facing = attack_facing
	p._sync_facing_visuals()
	await get_tree().physics_frame
	await get_tree().physics_frame
	p._buffer_light = 0.2
	var guard := 0
	while p._attack_state != Player.AttackState.COOLDOWN and guard < 120:
		await get_tree().physics_frame
		guard += 1
	if not hold_action.is_empty():
		Input.action_press(hold_action)
	if use_roll:
		p._buffer_roll = 0.2
	else:
		p._buffer_dash = 0.2
	guard = 0
	while guard < 30:
		await get_tree().physics_frame
		guard += 1
		if use_roll and p._roll_timer > 0.0:
			break
		if not use_roll and p._dash_timer > 0.0:
			break
	var moved_dir := p._roll_direction if use_roll else p._dash_direction
	var expected := attack_facing if hold_action.is_empty() else -attack_facing
	_check(signf(moved_dir) == expected, "%s after attack facing %s uses held direction (%s)" % ["roll" if use_roll else "dash", str(attack_facing), str(expected)])
	_check(signf(p._facing) == expected, "facing follows %s direction" % ("roll" if use_roll else "dash"))
	if not hold_action.is_empty():
		Input.action_release(hold_action)
	p._cancel_roll_if_active()
	p._cancel_dash_if_active()
	p._dash_cooldown_timer = 0.0
	p._roll_cooldown_timer = 0.0
	p._light_cooldown_timer = 0.0
	await get_tree().physics_frame

func _shape_global_rect(shape_node: CollisionShape2D) -> Rect2:
	var rect := shape_node.shape as RectangleShape2D
	if rect == null:
		return Rect2()
	var xf := shape_node.global_transform
	var a := xf * Vector2(-rect.size.x * 0.5, -rect.size.y * 0.5)
	var b := xf * Vector2(rect.size.x * 0.5, rect.size.y * 0.5)
	return Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), Vector2(absf(b.x - a.x), absf(b.y - a.y)))

func _polygon_global_rect(poly: Polygon2D) -> Rect2:
	if poly == null or poly.polygon.is_empty():
		return Rect2()
	var out := Rect2(poly.to_global(poly.polygon[0]), Vector2.ZERO)
	for pt in poly.polygon:
		out = out.expand(poly.to_global(pt))
	return out

func _key_codes_for_action(action: String) -> Array:
	var out: Array = []
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var k := ev as InputEventKey
			out.append(int(k.physical_keycode) if k.physical_keycode != 0 else int(k.keycode))
	return out

func _joy_buttons_for_action(action: String) -> Array:
	var out: Array = []
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton:
			out.append(int((ev as InputEventJoypadButton).button_index))
	return out

func _has_stick_up(action: String) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadMotion:
			var m := ev as InputEventJoypadMotion
			if m.axis == JOY_AXIS_LEFT_Y and m.axis_value < -0.5:
				return true
	return false

func _verify_up_attack(p: Player, on_ground: bool, heavy: bool, weapon: bool) -> void:
	p._cancel_attack(true)
	p._cancel_roll_if_active()
	p._cancel_dash_if_active()
	p._hurt_invuln_timer = 0.0
	p._hurt_stun_timer = 0.0
	p._light_cooldown_timer = 0.0
	p._heavy_cooldown_timer = 0.0
	p._dash_cooldown_timer = 0.0
	p._roll_cooldown_timer = 0.0
	p._buffer_light = 0.0
	p._buffer_heavy = 0.0
	p._buffer_dash = 0.0
	p._buffer_roll = 0.0
	p._combo_index = -1
	p._combo_window_timer = 0.0
	p.is_invulnerable = true
	p._set_hp(p.max_hp)
	p.has_weapon = weapon
	p.has_heavy = heavy
	p._facing = 1.0
	p._sync_facing_visuals()
	Input.action_release("crouch")
	Input.action_release("aim_up")
	p.global_position = Vector2(-420, -42) if on_ground else Vector2(-420, -800)
	p.velocity = Vector2.ZERO
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_press("aim_up")
	if heavy:
		p._buffer_heavy = 0.2
	else:
		p._buffer_light = 0.2
	var guard := 0
	while p._attack_state == Player.AttackState.NONE and guard < 20:
		await get_tree().physics_frame
		guard += 1
	var label := "%s %s %s" % ["ground" if on_ground else "air", "heavy" if heavy else "light", "weapon" if weapon else "fists"]
	_check(p._attack_dir == Player.AttackDir.UP, "up attack picks UP (%s)" % label)
	var frames := 0
	var pose_ok := true
	var rect_ok := true
	var geom_ok := true
	var saw_active := false
	while p._attack_state != Player.AttackState.NONE and frames < 180:
		if p._attack_dir != Player.AttackDir.UP:
			pose_ok = false
		if not is_zero_approx(p.up_visual.rotation) or not p.up_visual.scale.is_equal_approx(Vector2.ONE):
			pose_ok = false
		if p.attack_visual.visible or p.down_visual.visible:
			pose_ok = false
		if p._attack_state != Player.AttackState.COOLDOWN and not p.up_visual.visible:
			pose_ok = false
		if p.is_attack_active():
			saw_active = true
			if not _visual_matches_hitbox(p, p.up_visual):
				rect_ok = false
			var hit := p.get_attack_rect_global()
			var center_ok := absf(hit.get_center().y - (p.global_position.y - 62.4)) <= 1.0 and absf(hit.get_center().x - p.global_position.x) <= 1.0
			if hit.size.distance_to(Vector2(50.4, 72.0)) > 0.5 or not center_ok:
				geom_ok = false
		await get_tree().physics_frame
		frames += 1
	Input.action_release("aim_up")
	_check(pose_ok and frames > 2, "up attack visual is vertical from first frame (%s, %s frames)" % [label, str(frames)])
	_check(rect_ok and saw_active, "up attack visible swing matches hitbox (%s)" % label)
	_check(geom_ok, "up attack hitbox is 50.4x72 above the player (%s)" % label)
	p._cancel_attack(true)
	p._light_cooldown_timer = 0.0
	p._heavy_cooldown_timer = 0.0
	p._hurt_stun_timer = 0.0
	p.has_weapon = false
	p.has_heavy = false
	p.is_invulnerable = false
	await get_tree().physics_frame

func _run_phase_part6_checks(p: Player) -> void:
	# --- Part 6 A1: brother letter text, panel fit, town text ---
	var expected_letter := "Little brother,\nYou will not have expected to see my hand again. We left much unsaid, and what we did say, we said badly.\nThings are not well at home. I have tried everything a sensible man would try. Now I am going to try the other things.\nThere is a place past the old road where, I am told, nothing is refused to those willing to pay. I did not ask the price. I find I do not care to.\nI have packed the way we were taught to, when there may be no walking back.\nI want nothing from you. I only could not leave without one person knowing which way I went.\nYour brother"
	var opening_script := load("res://scripts/house_opening.gd") as Script
	var opening_inst: Node = opening_script.new() if opening_script != null else null
	_check(opening_inst != null and String(opening_inst.get("letter_text")) == expected_letter, "house letter uses the exact brother letter text")
	if opening_inst != null:
		opening_inst.free()
	for text_path in ["res://scenes/world/brother_house.tscn", "res://scenes/world/town_start.tscn", "res://scripts/house_opening.gd"]:
		var raw := FileAccess.get_file_as_string(text_path).to_lower()
		_check(raw.find("fallen") == -1, "no fallen-kingdom text in %s" % text_path)
	var house: Node = _load_unadded("res://scenes/world/brother_house.tscn")
	if house != null:
		add_child(house)
		await get_tree().process_frame
		var panel := house.get_node_or_null("TextLayer/Panel") as Control
		var header := house.get_node_or_null("TextLayer/Panel/Header") as Label
		var letter := house.get_node_or_null("TextLayer/Panel/LetterLabel") as Label
		_check(letter != null and letter.text == expected_letter, "house letter panel shows the full letter")
		if panel != null and header != null and letter != null:
			var panel_rect := Rect2(Vector2.ZERO, panel.size)
			_check(panel_rect.encloses(Rect2(header.position, header.size)) and panel_rect.encloses(Rect2(letter.position, letter.size)), "letter panel contains header and letter label")
			var font := letter.get_theme_font("font")
			var font_size := letter.get_theme_font_size("font_size")
			var text_size := font.get_multiline_string_size(expected_letter, HORIZONTAL_ALIGNMENT_LEFT, letter.size.x, font_size)
			_check(text_size.y <= letter.size.y, "letter text height %.1f fits inside label height %.1f" % [text_size.y, letter.size.y])
		house.queue_free()
		await get_tree().process_frame

	# --- Part 6 A2: jump/aim/interact bindings and up attack ---
	var jump_keys := _key_codes_for_action("jump")
	_check(jump_keys.size() == 2 and jump_keys.has(KEY_SPACE) and jump_keys.has(KEY_W), "jump is bound to Space and W on keyboard (%s)" % str(jump_keys))
	var jump_buttons := _joy_buttons_for_action("jump")
	_check(jump_buttons.has(JOY_BUTTON_A), "jump bound to gamepad A")
	_check(not jump_keys.has(KEY_UP), "Up no longer jumps")
	var aim_keys := _key_codes_for_action("aim_up")
	_check(aim_keys.has(KEY_W) and aim_keys.has(KEY_UP), "aim_up bound to W and Up")
	_check(_joy_buttons_for_action("aim_up").has(JOY_BUTTON_DPAD_UP) and _has_stick_up("aim_up"), "aim_up bound to D-pad up and stick up")
	_check(not _joy_buttons_for_action("interact").has(JOY_BUTTON_DPAD_UP) and not _key_codes_for_action("interact").has(KEY_UP), "interact no longer uses D-pad up or Up arrow")
	_check(p.has_double_jump == false, "double jump stays cut")
	for on_ground in [true, false]:
		for heavy in [false, true]:
			for weapon in [false, true]:
				await _verify_up_attack(p, on_ground, heavy, weapon)
	# Park the player during the long runtime section so the dormant boss cannot hurt them.
	p.set_physics_process(false)
	p.global_position = Vector2(-300, -42)
	p.velocity = Vector2.ZERO

	# --- Part 6 B: monk_journey vertical climb structure and runtime ---
	# Arrive as a real New Game does: climbing gear from the house + weapon 1 from the road.
	GameState.reset_to_new_game()
	GameState.unlock_ability("climbing_gear")
	GameState.unlock_ability("brother_weapon_1")
	GameState.set_channel("monk_shortcut", false, false)
	SceneTransition.next_spawn_id = ""
	var journey: Node = _load_unadded("res://scenes/world/monk_journey.tscn")
	_check(journey != null, "monk_journey loads")
	if journey != null:
		var height := float(journey.get("limit_bottom")) - float(journey.get("limit_top"))
		_check(height >= 5760.0, "monk_journey is at least 8 screens tall (%.0f px)" % height)
		_check(int(journey.get("limit_right")) - int(journey.get("limit_left")) >= 1280, "monk_journey is at least one screen wide")
		add_child(journey)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var journey_player := journey.get_node_or_null("Player") as Player
		_check(journey_player != null and journey_player.has_wall_jump and journey_player.has_weapon and not journey_player.has_dash and not journey_player.has_heavy and not journey_player.has_roll, "monk_journey arrival has climbing gear + weapon 1 only (no dash/roll/heavy yet)")
		var enemies := journey.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is EnemyBase)
		_check(enemies.size() == 20, "monk_journey keeps its 20 enemies (%d)" % enemies.size())
		var gloam_count := enemies.filter(func(n: Node) -> bool: return n is Gloamwing).size()
		var ground_count := enemies.filter(func(n: Node) -> bool: return not (n is Gloamwing)).size()
		_check(enemies.size() >= 14, "monk_journey has at least 14 enemies (%d)" % enemies.size())
		_check(gloam_count >= 3, "monk_journey has Gloamwings in shafts (%d)" % gloam_count)
		_check(ground_count >= 4, "monk_journey has ground enemies on ledges (%d)" % ground_count)
		var blades := journey.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is SwingingBlade)
		var blocks := journey.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is FallingBlock)
		var spikes := journey.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is RhythmSpike)
		var movers := journey.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is MovingPlatform)
		var crumbles := journey.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is CrumblingPlatform)
		_check(blades.size() >= 1 and blocks.size() >= 1 and spikes.size() >= 2, "monk_journey has blades, falling blocks and rhythm spikes")
		_check(movers.size() >= 2 and crumbles.size() >= 3, "monk_journey has moving and crumbling platforms")
		var death_zones := journey.find_children("*", "", true, false).filter(func(n: Node) -> bool:
			var scr: Variant = n.get_script()
			return scr is Script and String((scr as Script).resource_path).ends_with("death_zone.gd"))
		_check(death_zones.size() >= 1, "monk_journey has a death zone below")
		var shrines := journey.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is CheckpointShrine)
		var shrine_ids: Array = shrines.map(func(n: Node) -> String: return String(n.get("checkpoint_id")))
		_check(shrines.size() >= 2 and shrine_ids.has("MonkMid") and shrine_ids.has("MonkTop"), "monk_journey has mid and top shrines (%s)" % str(shrine_ids))
		var pickup := journey.get_node_or_null("DashPickup")
		var chimney_l := journey.get_node_or_null("Platforms/ChimneyLeft") as Node2D
		var chimney_r := journey.get_node_or_null("Platforms/ChimneyRight") as Node2D
		_check(pickup != null and String(pickup.get("ability")) == "dash", "monk_journey dash pickup exists")
		if pickup != null and chimney_l != null and chimney_r != null:
			var pshape := pickup.get_node_or_null("CollisionShape2D") as CollisionShape2D
			var prect := pshape.shape as RectangleShape2D if pshape != null else null
			var inner_left := chimney_l.position.x + 40.0
			var inner_right := chimney_r.position.x - 40.0
			if prect != null:
				var pl: float = (pickup as Node2D).position.x - prect.size.x * 0.5
				var pr: float = (pickup as Node2D).position.x + prect.size.x * 0.5
				_check(pickup.position.x > inner_left and pickup.position.x < inner_right, "dash pickup sits inside the chimney")
				_check(pl - inner_left < 48.0 and inner_right - pr < 48.0, "dash pickup collider leaves no player-width gap in the chimney")
				_check(prect.size.y >= 600.0, "dash pickup collider spans the chimney height")
		var lever := journey.get_node_or_null("ShortcutLever")
		var sgate := journey.get_node_or_null("ShortcutGate")
		_check(lever != null and sgate != null and String(lever.get("channel")) == String(sgate.get("channel")) and String(lever.get("channel")) == "monk_shortcut", "shortcut lever and gate share a channel")
		var mid_shrine := journey.get_node_or_null("MidShrine") as Node2D
		if sgate != null and mid_shrine != null:
			_check(sgate.position.y < mid_shrine.position.y - 200.0 and absf(sgate.position.x - mid_shrine.position.x) < 600.0, "shortcut gate opens a drop loop back toward the mid shrine")
		# Traps warn before hurting.
		var warned := {"blade": false, "block": false, "spike": false}
		var dangerous_without_warn := false
		for i in 240:
			for b in blades:
				if (b as SwingingBlade).get_state() == SwingingBlade.State.TELEGRAPH:
					warned["blade"] = true
				if (b as SwingingBlade).is_dangerous() and not warned["blade"]:
					dangerous_without_warn = true
			for b in blocks:
				if (b as FallingBlock).get_state() == FallingBlock.State.TELEGRAPH:
					warned["block"] = true
				if (b as FallingBlock).is_dangerous() and not warned["block"]:
					dangerous_without_warn = true
			for s in spikes:
				if (s as RhythmSpike).get_state() == RhythmSpike.State.WARNING:
					warned["spike"] = true
				if (s as RhythmSpike).is_dangerous() and not warned["spike"]:
					dangerous_without_warn = true
			await get_tree().physics_frame
		_check(warned["blade"] and warned["block"] and warned["spike"] and not dangerous_without_warn, "every trap telegraphs before it can hurt (%s)" % str(warned))
		# Locked fights close on entry and open only when every enemy inside is dead.
		var fights := journey.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is LockedFight)
		_check(fights.size() >= 3, "monk_journey has at least 3 locked fight ledges (%d)" % fights.size())
		var room_player := journey.get_node_or_null("Player") as Player
		var fights_ok := true
		var reset_ok := true
		var skip_proof := true
		var fail_log: Array = []
		for f in fights:
			var fight := f as LockedFight
			var gl := fight.get_node_or_null(fight.gate_left) as StaticBody2D
			var gr := fight.get_node_or_null(fight.gate_right) as StaticBody2D
			var trig := fight.get_node_or_null(fight.trigger) as Area2D
			if gl == null or gr == null or trig == null or room_player == null:
				fights_ok = false
				fail_log.append("missing nodes " + str(fight.name))
				continue
			var lcol := gl.get_node("CollisionShape2D") as CollisionShape2D
			var rcol := gr.get_node("CollisionShape2D") as CollisionShape2D
			var tshape := (trig.get_node("CollisionShape2D") as CollisionShape2D).shape as RectangleShape2D
			if not lcol.disabled or not rcol.disabled:
				fights_ok = false
				fail_log.append(str(fight.name) + " gates start open")
			if tshape.size.x < (gr.position.x - gl.position.x) - 180.0 or tshape.size.y < 400.0:
				skip_proof = false
				fail_log.append(str(fight.name) + " trigger too small " + str(tshape.size))
			var f_enemies := fight.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is EnemyBase)
			if f_enemies.is_empty():
				fights_ok = false
				fail_log.append(str(fight.name) + " no enemies")
			for e in f_enemies:
				if bool(e.get("respawn_on_rest")) or float(e.get("respawn_delay")) > 0.0:
					reset_ok = false
			room_player.global_position = trig.global_position
			room_player.velocity = Vector2.ZERO
			await get_tree().physics_frame
			await get_tree().physics_frame
			await get_tree().process_frame
			if not fight.is_active() or lcol.disabled or rcol.disabled:
				fights_ok = false
				fail_log.append("%s after enter active=%s lcol=%s rcol=%s" % [str(fight.name), str(fight.is_active()), str(lcol.disabled), str(rcol.disabled)])
			# Kill all but one: gates must stay shut.
			for i in f_enemies.size() - 1:
				var enemy_i := f_enemies[i] as EnemyBase
				enemy_i.take_damage(9999, 0.0, true)
			await get_tree().physics_frame
			if fight.is_cleared() or lcol.disabled:
				fights_ok = false
				fail_log.append(str(fight.name) + " opened early")
			(f_enemies[f_enemies.size() - 1] as EnemyBase).take_damage(9999, 0.0, true)
			await get_tree().physics_frame
			await get_tree().physics_frame
			if not fight.is_cleared() or not lcol.disabled or not rcol.disabled:
				fights_ok = false
				fail_log.append("%s after clear cleared=%s lcol=%s rcol=%s" % [str(fight.name), str(fight.is_cleared()), str(lcol.disabled), str(rcol.disabled)])
			room_player.global_position = Vector2(180, -42)
			room_player.velocity = Vector2.ZERO
			await get_tree().physics_frame
		_check(fights_ok, "locked fights close gates on entry and open only when all inside enemies die %s" % str(fail_log))
		_check(reset_ok, "locked fight enemies never respawn without a scene reload")
		_check(skip_proof, "locked fight triggers span the full interior between gates")
		# Every locked fight has internal ledges at different heights; Gloamwings are reachable with jump + up attack.
		var ledges_ok := true
		var reach_ok := true
		var ledge_log: Array = []
		var jump_height := (journey_player.jump_velocity * journey_player.jump_velocity) / (2.0 * absf(journey_player.gravity)) if journey_player != null else 150.0
		for f in fights:
			var fight := f as LockedFight
			var gl := fight.get_node_or_null(fight.gate_left) as StaticBody2D
			var gr := fight.get_node_or_null(fight.gate_right) as StaticBody2D
			var lroot := fight.get_node_or_null("Ledges")
			if gl == null or gr == null or lroot == null:
				ledges_ok = false
				ledge_log.append(str(fight.name) + " missing ledges/gates")
				continue
			var gl_rect := _shape_global_rect(gl.get_node("CollisionShape2D") as CollisionShape2D)
			var floor_y := gl_rect.end.y
			var ceiling_y := gl_rect.position.y
			var inner_left := gl.position.x + gl_rect.size.x * 0.5
			var inner_right := gr.position.x - gl_rect.size.x * 0.5
			var surfaces: Array = [[inner_left, inner_right, floor_y]]
			var heights: Array = []
			for ledge in lroot.get_children():
				if not (ledge is StaticBody2D):
					continue
				var lrect := _shape_global_rect(ledge.get_node("CollisionShape2D") as CollisionShape2D)
				var ltop := lrect.position.y
				heights.append(roundi(ltop))
				if lrect.position.x < inner_left - 1.0 or lrect.end.x > inner_right + 1.0 or ltop <= ceiling_y or lrect.end.y >= floor_y:
					ledges_ok = false
					ledge_log.append("%s ledge out of bounds %s" % [str(fight.name), str(lrect)])
				surfaces.append([lrect.position.x, lrect.end.x, ltop])
			var distinct_heights := {}
			for h in heights:
				distinct_heights[h] = true
			if distinct_heights.size() < 2 or surfaces.size() < 3:
				ledges_ok = false
				ledge_log.append("%s needs ledges at 2+ heights (%s)" % [str(fight.name), str(heights)])
			# Each ledge must be reachable from the floor or another ledge with a normal jump.
			for i in range(1, surfaces.size()):
				var s: Array = surfaces[i]
				var supported := false
				for j in surfaces.size():
					if i == j:
						continue
					var sup: Array = surfaces[j]
					var rise: float = float(sup[2]) - float(s[2])
					if rise <= 0.0 or rise > jump_height * 0.95:
						continue
					var gap_x: float = maxf(0.0, maxf(float(sup[0]) - float(s[1]), float(s[0]) - float(sup[1])))
					if gap_x <= 240.0:
						supported = true
						break
				if not supported:
					reach_ok = false
					ledge_log.append("%s ledge unreachable %s" % [str(fight.name), str(s)])
			# Gloamwing reachable from a fight surface by jumping and up-attacking.
			for e in fight.find_children("*", "", true, false):
				if not (e is Gloamwing):
					continue
				var gw_node := e as Gloamwing
				var gw_ok := false
				for s in surfaces:
					var surf_top: float = float(s[2])
					var in_x := gw_node.global_position.x >= float(s[0]) - 60.0 and gw_node.global_position.x <= float(s[1]) + 60.0
					var up_top := surf_top - 140.4 - jump_height
					if in_x and up_top <= gw_node.global_position.y + 18.0:
						gw_ok = true
						break
				if not gw_ok:
					reach_ok = false
					ledge_log.append("%s gloamwing unreachable at %s" % [str(fight.name), str(gw_node.global_position)])
		_check(ledges_ok, "every locked fight has internal ledges at 2+ heights inside its gates %s" % str(ledge_log))
		_check(reach_ok, "every locked fight ledge is jump-reachable and its Gloamwing is reachable with jump + up attack %s" % str(ledge_log))
		# Shortcut gate opens on the lever channel.
		if sgate != null and lever != null:
			var closed_pos: Vector2 = sgate.position
			GameState.set_channel(String(lever.get("channel")), true, false)
			for i in 90:
				await get_tree().physics_frame
			_check(sgate.position.distance_to(closed_pos) > 100.0, "shortcut gate opens when its lever channel activates")
			GameState.set_channel(String(lever.get("channel")), false, false)
		# Path clarity: solid outer boundaries and small lantern markers.
		var boundaries := journey.get_node_or_null("Boundaries")
		var boundary_ok := boundaries != null
		if boundaries != null:
			for bname in ["LeftWall", "RightWall", "Ceiling", "Floor"]:
				var b := boundaries.get_node_or_null(bname) as StaticBody2D
				if b == null or b.collision_layer != 1 or b.get_node_or_null("CollisionShape2D") == null:
					boundary_ok = false
		_check(boundary_ok, "monk_journey has solid boundary walls, ceiling and floor")
		var lanterns_root := journey.get_node_or_null("Lanterns")
		_check(lanterns_root != null and lanterns_root.get_child_count() >= 4, "monk_journey has lantern direction markers")
		# Hidden checkpoints: about every 3 sections, safe spots off fights/pits/moving platforms.
		var hidden := journey.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is HiddenCheckpoint)
		_check(hidden.size() == 3, "monk_journey has 3 hidden checkpoints (%d)" % hidden.size())
		var hidden_safe := true
		var hidden_log: Array = []
		for h in hidden:
			var hc := h as HiddenCheckpoint
			for f in fights:
				if (f as Node).is_ancestor_of(hc):
					hidden_safe = false
					hidden_log.append(str(hc.name) + " inside fight")
				var trig := (f as LockedFight).get_node_or_null((f as LockedFight).trigger) as Area2D
				if trig != null:
					var hrect := _shape_global_rect(hc.get_node("CollisionShape2D") as CollisionShape2D)
					var trect := _shape_global_rect(trig.get_node("CollisionShape2D") as CollisionShape2D)
					if hrect.intersects(trect):
						hidden_safe = false
						hidden_log.append(str(hc.name) + " inside fight trigger")
			var space := hc.get_world_2d().direct_space_state
			var from := hc.global_position + hc.respawn_offset + Vector2(0.0, 20.0)
			var hit := space.intersect_ray(PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, 120.0), 1))
			var collider: Object = hit.get("collider") if not hit.is_empty() else null
			if not (collider is StaticBody2D) or not hit.get("normal", Vector2.ZERO).is_equal_approx(Vector2.UP):
				hidden_safe = false
				hidden_log.append(str(hc.name) + " no solid floor " + str(collider))
		_check(hidden_safe, "hidden checkpoints stand on solid floor, never inside a locked fight %s" % str(hidden_log))
		# Cleared locked fights are remembered across a scene reload.
		_check(GameState.is_fight_cleared("res://scenes/world/monk_journey.tscn::Fights/Fight1") and GameState.is_fight_cleared("res://scenes/world/monk_journey.tscn::Fights/Fight2") and GameState.is_fight_cleared("res://scenes/world/monk_journey.tscn::Fights/Fight3"), "cleared locked fights are remembered")
		# Touching a hidden checkpoint saves silently, heals nothing and sets respawn.
		var original_hidden_save: String = SaveManager.save_path
		SaveManager.save_path = "user://test_hidden_checkpoint_save.json"
		SaveManager.delete_save()
		if hidden.size() > 0 and journey_player != null:
			var hc0 := hidden[0] as HiddenCheckpoint
			journey_player._set_hp(2)
			GameState.checkpoint_id = ""
			GameState.checkpoint_scene = ""
			SceneTransition.entry_spawn_id = ""
			journey_player.global_position = hc0.global_position + hc0.respawn_offset
			journey_player.velocity = Vector2.ZERO
			for i in 4:
				await get_tree().physics_frame
			_check(GameState.checkpoint_id == hc0.checkpoint_id and SceneTransition.entry_spawn_id == hc0.checkpoint_id, "hidden checkpoint saves its id as respawn point")
			_check(GameState.checkpoint_position.distance_to(hc0.global_position + hc0.respawn_offset) < 1.0, "hidden checkpoint saves its safe respawn position")
			_check(SaveManager.has_save(), "hidden checkpoint writes the save")
			_check(journey_player.hp == 2, "hidden checkpoint does not heal on touch")
			_check(get_node_or_null("Toast") == null, "hidden checkpoint shows no message")
			_check(hc0.find_children("*", "ColorRect", true, false).is_empty(), "hidden checkpoint has no visible marker")
		SaveManager.delete_save()
		SaveManager.save_path = original_hidden_save
		GameState.checkpoint_id = ""
		GameState.checkpoint_scene = ""
		journey.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
		SceneTransition.next_spawn_id = ""
		var reloaded: Node = _load_unadded("res://scenes/world/monk_journey.tscn")
		if reloaded != null:
			add_child(reloaded)
			await get_tree().physics_frame
			await get_tree().physics_frame
			var reload_ok := true
			for f in reloaded.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is LockedFight):
				var rf := f as LockedFight
				var rgl := rf.get_node_or_null(rf.gate_left) as StaticBody2D
				var rgr := rf.get_node_or_null(rf.gate_right) as StaticBody2D
				if not rf.is_cleared():
					reload_ok = false
				if rgl != null and not (rgl.get_node("CollisionShape2D") as CollisionShape2D).disabled:
					reload_ok = false
				if rgr != null and not (rgr.get_node("CollisionShape2D") as CollisionShape2D).disabled:
					reload_ok = false
				for e in rf.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is EnemyBase):
					if not (e as EnemyBase).is_dead():
						reload_ok = false
			_check(reload_ok, "cleared fights stay cleared and open after scene reload")
			reloaded.queue_free()
			await get_tree().process_frame
			await get_tree().process_frame
		SceneTransition.entry_spawn_id = ""
	GameState.reset_defaults()

func _count_particles(node: Node) -> int:
	var count := 0
	for child in node.get_children():
		if child is CPUParticles2D:
			count += 1
		count += _count_particles(child)
	return count
