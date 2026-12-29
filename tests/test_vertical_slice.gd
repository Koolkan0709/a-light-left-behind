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

	player._change_stamina(100.0)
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
	_check(is_equal_approx(dummy.velocity.x, 400.0), "dummy knockback multiplier applies")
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
	var patrol_attack: Area2D = patrol.get_node("AttackHitbox")
	_check(patrol_attack.collision_layer == 16 and patrol_attack.collision_mask == 2, "patrol attack hitbox layers")
	var shape: CollisionShape2D = patrol.get_node("AttackHitbox/CollisionShape2D")
	_check(shape.disabled and not patrol_attack.monitoring, "patrol attack window starts off")
	var patrol_hp := patrol.hp
	patrol._enter_telegraph()
	patrol.take_damage(1, 100.0)
	_check(patrol._state == PatrolEnemy.State.STAGGER, "hit staggers patrol telegraph")
	_check(patrol.hp == patrol_hp - 1, "patrol takes damage")
	_check(not patrol_attack.monitoring, "stagger keeps attack window off")
	patrol.take_damage(99, 0.0)
	_check(patrol.is_dead() and patrol._state == PatrolEnemy.State.DEAD, "patrol dies")
	_check(not patrol._visual.visible, "dead patrol hidden")
	_check(not patrol_attack.monitoring, "dead patrol attack window off")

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

	# 3-hit light combo: buffered chain, distinct damage on finisher.
	var combo_damages: Array[int] = []
	var guard := 0
	for expected_idx in 3:
		p._buffer_light = 0.2
		guard = 0
		while p.get_combo_index() != expected_idx and guard < 40:
			await get_tree().physics_frame
			guard += 1
		combo_damages.append(p._attack_damage)
		guard = 0
		while p._attack_state != Player.AttackState.COOLDOWN and guard < 90:
			await get_tree().physics_frame
			guard += 1
	_check(combo_damages == [1, 1, 2], "light combo damage steps [1,1,2] (got %s)" % str(combo_damages))
	var guard_none := 0
	while p._attack_state != Player.AttackState.NONE and guard_none < 90:
		await get_tree().physics_frame
		guard_none += 1

	# Heavy: windup anticipation before the active hitbox, costs stamina.
	p._buffer_heavy = 0.2
	for i in 20:
		await get_tree().physics_frame
		if p._attack_state != Player.AttackState.NONE:
			break
	_check(p._attack_state == Player.AttackState.WINDUP, "heavy starts in windup")
	_check(not p.is_attack_active(), "heavy windup is not active")
	_check(p.stamina < p.max_stamina - 20.0, "heavy spends stamina")
	guard = 0
	while not p.is_attack_active() and guard < 40:
		await get_tree().physics_frame
		guard += 1
	_check(p.is_attack_active() and p._attack_kind == Player.AttackKind.HEAVY, "heavy becomes active after windup")
	guard = 0
	while p._attack_state != Player.AttackState.NONE and guard < 120:
		await get_tree().physics_frame
		guard += 1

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
	p.stamina = p.max_stamina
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

	# --- Phase C: VFX, breakable crate, 3 invented enemies ---
	p._cancel_attack(true)
	p._buffer_dash = 0.0
	p._cancel_dash_if_active()
	p.global_position = Vector2(-300, -42)
	p.velocity = Vector2.ZERO
	p.stamina = p.max_stamina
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
	var orbs := get_tree().get_nodes_in_group("pickup_orbs")
	_check(orbs.size() == 1 and orbs[0].pickup_type == "heal", "crate drops one heal orb")
	var hp_before := p.hp
	p.global_position = Vector2(-150, -42)
	for i in 10:
		await get_tree().physics_frame
	_check(p.hp > hp_before and p.hp == p.max_hp and get_tree().get_nodes_in_group("pickup_orbs").is_empty(), "heal orb restores hp (clamped) and is consumed")
	var full_orb := PickupOrb.new()
	full_orb.pickup_type = "heal"
	full_orb.amount = 1
	add_child(full_orb)
	full_orb.global_position = p.global_position
	for i in 8:
		await get_tree().physics_frame
	_check(is_instance_valid(full_orb) and p.hp == p.max_hp, "heal orb is not wasted at full hp")
	full_orb.queue_free()
	p._change_stamina(20.0)
	var stamina_orb := PickupOrb.new()
	stamina_orb.pickup_type = "stamina"
	stamina_orb.amount = 2
	add_child(stamina_orb)
	stamina_orb.global_position = p.global_position
	for i in 8:
		await get_tree().physics_frame
	_check(p.stamina > 25.0 and not is_instance_valid(stamina_orb), "stamina orb refills only when missing")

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
	stalker.take_damage(1, 200.0, true)
	_check(stalker._state == CinderStalker.State.STAGGER and stalker.hp == stalker.max_hp - 1, "heavy hit staggers stalker")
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
	_check(cantor.contact_damage == 0 and cantor.knockback_multiplier < 1.2, "cantor is a fragile ranged caster")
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
	pen.global_position = Vector2(500, -52)
	await get_tree().physics_frame
	_check(pen.collision_layer == 4 and pen.collision_mask == 1, "penitent layers")
	_check(pen.knockback_multiplier < 0.5 and pen.max_hp >= 8, "penitent is a heavy armored unit")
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
	_check(is_equal_approx(pen.velocity.x, -300.0 * pen.knockback_multiplier), "penitent knockback resistance applies")
	pen.velocity = Vector2.ZERO
	_check(pen.take_damage(2, -300.0, true), "heavy front hit lands")
	_check(pen._state == IronPenitent.State.GUARD_BROKEN and not pen._guard_plate.visible, "heavy front hit breaks guard")
	var broken_hp := pen.hp
	pen.take_damage(2, -300.0, false)
	_check(pen.hp == broken_hp - 2, "guard-broken penitent takes full damage")
	pen._state = IronPenitent.State.IDLE
	pen.velocity = Vector2.ZERO
	pen._facing = 1.0
	var rear_hp := pen.hp
	pen.take_damage(2, 300.0, false)
	_check(pen.hp == rear_hp - 2 and pen._state == IronPenitent.State.STAGGER, "rear hits deal full damage and stagger")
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
	_check(boss.max_hp >= 20 and boss.knockback_multiplier < 0.25, "boss is durable and knockback resistant")
	var boss_rect := boss.get_node("Visual/ColorRect") as ColorRect
	_check(boss_rect.size.y >= 225.0 and boss_rect.size.y <= 300.0, "boss placeholder is 225-300 px tall")
	_check(boss.get("hp_bar_size") == null and boss.find_children("*", "ProgressBar", true, false).is_empty(), "boss has zero floating hp bars")
	_check(boss._title_bar is CanvasLayer and not boss._title_bar.visible, "boss title bar starts hidden")
	_check(boss._state == BossPrototype.State.DORMANT and boss._visual.scale.y < 0.8, "boss starts slumped and dormant")
	var pacing: BossPacing = boss.get_node("Pacing") as BossPacing
	_check(pacing.visual_fps_step > 0.0 and is_equal_approx(pacing.attack_tempo_scale, 0.5) and pacing.surge_enabled, "pacing helper exposes tuning knobs")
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
	_check(pacing.consume_visual_tick(0.2, true, false) and not pacing.consume_visual_tick(0.01, true, false), "visual pose steps at visual_fps_step")
	_check(pacing.tremor_offset(0.05, true, false).length() > 0.0 and pacing.tremor_offset(0.05, false, true) == Vector2.ZERO, "tremor only while suppressed")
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

	# ~50% HP Surge: smooth 60fps single strike; Blessing Break survives at 1 HP.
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
	var target_hp := int(ceil(float(boss.max_hp) * boss.surge_trigger_ratio))
	var surge_trigger_damage := boss.hp - target_hp
	_check(surge_trigger_damage > 0 and boss.take_damage(surge_trigger_damage, 0.0, false), "boss reaches surge threshold")
	_check(boss._state == BossPrototype.State.SURGE and boss._surged and boss.hp == target_hp, "50% HP triggers the Surge")
	_check(not boss._is_suppressed() and is_equal_approx(boss._state_delta(1.0), 1.0), "Surge releases local clock to smooth 60fps")
	_check(is_equal_approx(Engine.time_scale, 1.0), "Surge never alters Engine.time_scale")
	var surge_guard := 0
	while p.has_blessing and surge_guard < 120:
		await get_tree().physics_frame
		surge_guard += 1
	_check(not p.has_blessing and not GameState.has_blessing, "blessed lethal surge consumes Blessing")
	_check(p.hp == 1 and p.is_alive(), "Blessing Break caps dark-power surge at 1 HP")
	_check(p.velocity.x < 0.0, "Blessing Break knocks the player back")
	var phase2_guard := 0
	while boss._phase < 2 and phase2_guard < 120:
		await get_tree().physics_frame
		phase2_guard += 1
	_check(boss._phase == 2 and boss._surged and boss._state == BossPrototype.State.RECOVER, "Surge ends in phase 2 recovery")
	_check(is_equal_approx(boss._state_delta(1.0), 0.5 * boss.phase2_tempo_multiplier), "phase 2 runs faster combo tempo")
	p.is_invulnerable = true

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
	_check(not test_door.get("locked"), "boss victory unlocks the exit doorway")
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(boss._attack_shape.disabled and boss._collision_shape.disabled and not boss._attack_hitbox.monitoring, "dead boss leaves no active hitbox or collision")
	p.global_position = Vector2(-560, -42)
	p.velocity = Vector2.ZERO
	boss._respawn()
	await get_tree().physics_frame
	_check(not boss.is_dead() and boss.hp == boss.max_hp and boss._state == BossPrototype.State.DORMANT, "boss respawn resets to full HP and dormant")
	_check(not boss._title_bar.visible and boss._visual.visible and not boss._collision_shape.disabled, "boss respawn restores visual and collision")
	_check(is_equal_approx(Engine.time_scale, 1.0), "boss fight leaves Engine.time_scale at 1.0")

	# Unblessed dark-power surge stays lethal and requests a clean room reset (kept last).
	p.is_invulnerable = false
	p._hurt_invuln_timer = 0.0
	p.has_blessing = false
	GameState.has_blessing = false
	p._set_hp(p.max_hp)
	var lethal_hit: bool = p.take_damage(boss.surge_damage, Vector2(-300.0, -120.0), true)
	_check(lethal_hit and p.hp == 0 and not p.is_alive(), "unblessed dark-power surge is lethal")
	_check(SceneTransition.is_busy(), "player death requests a clean room reset")

	if _failures.is_empty():
		print("VERTICAL_SLICE_TESTS_PASS")
		get_tree().quit(0)
	else:
		print("VERTICAL_SLICE_TESTS_FAIL: " + "; ".join(_failures))
		get_tree().quit(1)

func _count_particles(node: Node) -> int:
	var count := 0
	for child in node.get_children():
		if child is CPUParticles2D:
			count += 1
		count += _count_particles(child)
	return count
