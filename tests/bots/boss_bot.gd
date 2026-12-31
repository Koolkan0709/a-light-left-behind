class_name BossBot
extends Node

## Test-only player bot for the Guardian fight. It plays by simple rules a
## person could follow: it only uses what is visible on screen (tells, marked
## zones, projectiles) and waits `reaction_time` before answering a new attack.
## Drives the real Player through Input actions and input buffers.
##
## Its playbook, attack by attack:
##   Chain Lunge    - crouch under the thrown chain, then run past the chain's
##                    end or roll through the Guardian as it drags itself in.
##   Leaping Slam   - leave the marked landing zone, hop the shockwave.
##   Chain Sweep    - jump the low sweep (phase 2: roll, then stay grounded).
##   Dark Orbs      - strike them back, or roll if one gets too close.
##   Shadow Pillars - keep running one way; roll when it has to turn around.
##   Falling Chains - stand in a gap between the marked columns.

var player: Player
var boss: BossPrototype
## Seconds between an attack starting and the bot responding to it.
var reaction_time := 0.2
## 0 = only dodges, 1 = attacks whenever it is safe.
var aggression := 1.0
var enabled := true

var stats := {"rolls": 0, "jumps": 0, "attacks": 0, "deflects": 0}

var _clock := 0.0
var _seen_attack := -1
var _seen_state := -1
var _aware_at := 0.0
var _lock_seen: Dictionary = {}
var _run_dir := 0.0
var _rolled_for_state := -1

const BODY_HALF := 24.0

func _ready() -> void:
	process_physics_priority = -100

func _exit_tree() -> void:
	_release_all()

func _release_all() -> void:
	for action in ["move_left", "move_right", "crouch", "jump"]:
		Input.action_release(action)

func _physics_process(delta: float) -> void:
	if not enabled or player == null or boss == null or not is_instance_valid(player) or not is_instance_valid(boss):
		return
	_clock += delta
	if boss._current_attack != _seen_attack or (boss._state != _seen_state and boss._state == BossPrototype.State.SURGE):
		_seen_attack = boss._current_attack
		_aware_at = _clock + reaction_time
		_run_dir = 0.0
	_seen_state = boss._state
	var aware := _clock >= _aware_at
	if not player.is_alive() or boss.is_dead() or boss._state == BossPrototype.State.DORMANT:
		_apply(0.0, false)
		return
	var px := player.global_position.x
	var bx := boss.global_position.x
	var side := signf(px - bx)
	if is_zero_approx(side):
		side = 1.0
	var bounds := boss._arena_bounds()
	var lo := bounds.x + 36.0
	var hi := bounds.y - 36.0
	var st := boss._state
	var S := BossPrototype.State
	var on_floor := player.is_on_floor()
	var roll_ready := on_floor and player._roll_cooldown_timer <= 0.0 and player._roll_timer <= 0.0

	# --- 1. Unsafe stretches of floor: [x_from, x_to] ---
	var danger: Array = []
	var boss_grounded := st != S.SLAM_LEAP and not (st == S.VAULT and boss._vault_launched) and st != S.HOP and st != S.SURGE
	var boss_zone := Vector2(bx - 60.0 - BODY_HALF - 44.0, bx + 60.0 + BODY_HALF + 44.0)
	var pillar_tracking := false
	for node in get_tree().get_nodes_in_group("boss_hazards"):
		if not is_instance_valid(node):
			continue
		var n2 := node as Node2D
		if node is GuardianPillar:
			var pillar := node as GuardianPillar
			var ph := pillar.phase()
			if ph == GuardianPillar.Phase.TRACK:
				pillar_tracking = true
			elif ph == GuardianPillar.Phase.LOCKED or ph == GuardianPillar.Phase.ERUPT:
				var id := node.get_instance_id()
				if not _lock_seen.has(id):
					_lock_seen[id] = _clock
				# The mark is watched as it follows, so the lock is half expected.
				if _clock - float(_lock_seen[id]) >= reaction_time * 0.5:
					var half_p := pillar.width * 0.5 + BODY_HALF + 14.0
					danger.append(Vector2(n2.global_position.x - half_p, n2.global_position.x + half_p))
		elif node is GuardianChainDrop:
			var drop := node as GuardianChainDrop
			var dph := drop.phase()
			if dph == GuardianChainDrop.Phase.FALL or (dph == GuardianChainDrop.Phase.WARN and drop._timer < drop.warn_time - reaction_time):
				var half_d := drop.width * 0.5 + BODY_HALF + 3.0
				danger.append(Vector2(n2.global_position.x - half_d, n2.global_position.x + half_d))

	var want_x := px
	var has_goal := false
	var crouch := false
	var jump := false
	var roll_dir := 0.0
	var attack := false
	var hold_ground := false
	var may_attack := true

	# --- 2. Answer the current attack ---
	if aware:
		match st:
			S.LUNGE_TELL, S.LUNGE_THROW:
				var tip := bx + boss._lunge_dir * (BossPrototype.BODY_HALF_WIDTH + boss._chain_max + 40.0)
				if _between(px, bx, tip):
					var remaining_tell := boss._state_timer / maxf(boss._state_delta(1.0), 0.01) if st == S.LUNGE_TELL else 0.0
					if remaining_tell < 0.3:
						crouch = true
						may_attack = false
			S.LUNGE_TAUT, S.LUNGE_PULL:
				var path_end := boss._pull_target_x + boss._lunge_dir * (boss.lunge_reach + boss.lunge_box_size.x * 0.5 + BODY_HALF + 26.0)
				if _between(px, bx, path_end):
					may_attack = false
					var escape := absf(path_end - px)
					var time_left := absf(px - bx) / maxf(boss.lunge_pull_speed, 1.0)
					if st == S.LUNGE_TAUT:
						time_left += boss._state_timer / maxf(boss._state_delta(1.0), 0.01)
					if escape / player.speed < time_left - 0.1:
						want_x = path_end + boss._lunge_dir * 30.0
						has_goal = true
					elif st == S.LUNGE_PULL and absf(px - bx) < 250.0 and _rolled_for_state != st:
						roll_dir = -boss._lunge_dir
						_rolled_for_state = st
					else:
						has_goal = true
			S.SLAM_TELL, S.SLAM_LEAP:
				var half := boss.slam_width * 0.5 + BODY_HALF + 34.0
				danger.append(Vector2(boss._slam_target_x - half, boss._slam_target_x + half))
				if st == S.SLAM_LEAP:
					may_attack = false
			S.SLAM_IMPACT:
				var half2 := boss.slam_width * 0.5 + BODY_HALF + 20.0
				danger.append(Vector2(bx - half2, bx + half2))
			S.VAULT:
				danger.append(Vector2(boss._vault_target_x - 150.0, boss._vault_target_x + 150.0))
			S.SWEEP_TELL, S.SWEEP:
				var lane_end := bx + boss._sweep_dir * (BossPrototype.BODY_HALF_WIDTH + boss.sweep_reach + 34.0)
				if _between(px, bx, lane_end):
					var remaining := boss._state_timer / maxf(boss._state_delta(1.0), 0.01) if st == S.SWEEP_TELL else 0.0
					if boss._sweep_is_double():
						if remaining <= 0.09 and _rolled_for_state != S.SWEEP_TELL and roll_ready:
							roll_dir = boss._sweep_dir
							_rolled_for_state = S.SWEEP_TELL
					elif remaining <= 0.13 and on_floor:
						jump = true
			S.SWEEP_HIGH_TELL, S.SWEEP_HIGH:
				hold_ground = true
			S.PILLAR_TELL, S.PILLAR_CAST:
				if is_zero_approx(_run_dir):
					var room := (hi - px) if side > 0.0 else (px - lo)
					_run_dir = side if room >= 700.0 else -side
	if st != S.LUNGE_PULL and st != S.SWEEP_TELL and st != S.SWEEP:
		_rolled_for_state = -1

	# --- 3. Shadow pillars: keep running one way ---
	var running := not is_zero_approx(_run_dir) and (st == S.PILLAR_TELL or st == S.PILLAR_CAST or pillar_tracking or _in_any(px, danger))
	if running:
		may_attack = false
		if (_run_dir > 0.0 and px > hi - 150.0) or (_run_dir < 0.0 and px < lo + 150.0):
			_run_dir = -_run_dir
		var ahead := px + _run_dir * 150.0
		var blocked_by_boss := boss_grounded and _between(bx, px, px + _run_dir * 215.0)
		var blocked_by_hazard := false
		for iv in danger:
			var v: Vector2 = iv
			if not (px > v.x and px < v.y) and _overlaps(px, ahead, v):
				blocked_by_hazard = true
		if (blocked_by_boss or blocked_by_hazard) and roll_ready:
			roll_dir = _run_dir
		elif blocked_by_boss:
			_run_dir = -_run_dir
		want_x = px + _run_dir * 200.0
		has_goal = true
	elif not pillar_tracking and st != S.PILLAR_TELL and st != S.PILLAR_CAST and not _in_any(px, danger):
		_run_dir = 0.0

	# --- 4. Projectiles ---
	for node in get_tree().get_nodes_in_group("enemy_projectiles"):
		var proj := node as EnemyProjectile
		if proj == null or not is_instance_valid(proj) or proj.is_deflected():
			continue
		var rel := proj.global_position - player.global_position
		if proj.direction.dot(-rel.normalized()) <= 0.2:
			continue
		if not proj.deflectable:
			# Floor shockwave: hop it.
			if absf(rel.y) < 70.0 and absf(rel.x) < 86.0 + proj.speed * 0.1 and on_floor and not hold_ground:
				jump = true
		elif rel.length() < 150.0:
			var level := absf(rel.y) < 34.0
			if level and absf(rel.x) < 128.0 and player._attack_state == Player.AttackState.NONE and player._light_cooldown_timer <= 0.0:
				_face(signf(rel.x))
				attack = true
				stats["deflects"] = int(stats["deflects"]) + 1
			elif rel.length() < 100.0 and roll_ready:
				# Too steep or too late to strike: roll under and past it.
				roll_dir = signf(rel.x) if not is_zero_approx(rel.x) else side

	# --- 5. Offence: stand at striking distance when the Guardian is open ---
	var open := st == S.RECOVER or st == S.EXHAUSTED or st == S.ORB_TELL or st == S.ORB_CAST or st == S.RAIN_TELL \
		or st == S.RAIN_CAST or st == S.IDLE or st == S.SWEEP_HIGH_TELL or st == S.LUNGE_TELL or st == S.SWEEP_TELL or st == S.SLAM_TELL
	if not aware:
		open = open or st == S.PILLAR_TELL
	open = open and may_attack and aggression > 0.0 and boss_grounded
	if not has_goal and not crouch:
		if open:
			want_x = bx + side * 152.0
		elif boss_grounded and absf(px - bx) < 300.0 and st != S.SWEEP and st != S.SWEEP_HIGH:
			want_x = bx + side * 320.0
	if boss_grounded and not running:
		danger.append(boss_zone)
	want_x = clampf(want_x, lo, hi)
	var goal := _nearest_safe(want_x, px, danger, lo, hi)
	var move := 0.0
	if not crouch and absf(goal - px) > 6.0:
		move = signf(goal - px)

	# --- 6. Strike when in reach, stopped and facing the Guardian ---
	# (A running swing slides the player forward, so it stops first.)
	if open and not crouch and absf(px - bx) < 180.0 and absf(player.velocity.x) < 160.0 and absf(player.global_position.y - (boss.global_position.y + 87.0)) < 80.0:
		if player.get_facing() * side < 0.0:
			attack = true
		elif is_zero_approx(move) and player._attack_state == Player.AttackState.NONE:
			_face(-side)
	if hold_ground:
		jump = false

	# --- 7. Send the inputs ---
	if roll_dir != 0.0 and roll_ready:
		_apply(roll_dir, false)
		player._buffer_roll = player.roll_buffer_time
		stats["rolls"] = int(stats["rolls"]) + 1
		return
	_apply(move, crouch)
	if jump and on_floor:
		player._jump_buffer_timer = player.jump_buffer_time
		stats["jumps"] = int(stats["jumps"]) + 1
	if attack and player._attack_state == Player.AttackState.NONE:
		player._buffer_light = player.attack_buffer_time
		stats["attacks"] = int(stats["attacks"]) + 1

func _face(dir: float) -> void:
	if is_zero_approx(dir):
		return
	player._facing = signf(dir)
	player._sync_facing_visuals()

func _apply(move: float, crouch: bool) -> void:
	if move < 0.0:
		Input.action_press("move_left")
		Input.action_release("move_right")
	elif move > 0.0:
		Input.action_press("move_right")
		Input.action_release("move_left")
	else:
		Input.action_release("move_left")
		Input.action_release("move_right")
	if crouch:
		Input.action_press("crouch")
	else:
		Input.action_release("crouch")

func _in_any(x: float, intervals: Array) -> bool:
	for iv in intervals:
		var v: Vector2 = iv
		if x > v.x and x < v.y:
			return true
	return false

func _between(x: float, a: float, b: float) -> bool:
	return x >= minf(a, b) and x <= maxf(a, b)

func _overlaps(a: float, b: float, iv: Vector2) -> bool:
	return maxf(a, b) > iv.x and minf(a, b) < iv.y

## The safe spot closest to `want`. Free gaps are what is left of the floor once
## every unsafe stretch is removed; a gap the bot already stands in wins ties.
func _nearest_safe(want: float, from: float, intervals: Array, lo: float, hi: float) -> float:
	var sorted: Array = intervals.duplicate()
	sorted.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var gaps: Array = []
	var cursor := lo
	for iv in sorted:
		var v: Vector2 = iv
		if v.x > cursor:
			gaps.append(Vector2(cursor, minf(v.x, hi)))
		cursor = maxf(cursor, v.y)
		if cursor >= hi:
			break
	if cursor < hi:
		gaps.append(Vector2(cursor, hi))
	if gaps.is_empty():
		return from
	var best := from
	var best_cost := INF
	for g in gaps:
		var gap: Vector2 = g
		var width := gap.y - gap.x
		if width < 6.0:
			continue
		var pad := minf(10.0, width * 0.5)
		var spot := clampf(want, gap.x + pad, gap.y - pad)
		# Reaching the spot matters more than how close it is to the wish.
		var cost := absf(spot - from) + absf(spot - want) * 0.35
		if cost < best_cost:
			best_cost = cost
			best = spot
	return best
