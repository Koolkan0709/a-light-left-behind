class_name BossFightHarness
extends Node

## Test-only: runs whole Guardian fights in the real arena with BossBot at the
## controls and records what happened. The player is never allowed to truly die
## (that would reload the scene); a lethal hit ends the attempt instead.

const ARENA := "res://scenes/boss_arena_test.tscn"

var arena: Node
var boss: BossPrototype
var player: Player
var bot: BossBot

var _last_hp := 0
var _clock := 0.0
var _lethal := false
var _hits: Array = []
var _attacks: Dictionary = {}
var _phase_times: Dictionary = {}
var _state_started := 0.0
var _watch_state := -1
var _longest_state := 0.0
var _longest_state_id := -1
var _out_of_bounds := 0
var _running := false
## Unit tests switch this on to learn what hit the player.
var log_hits := false

func setup() -> void:
	arena = load(ARENA).instantiate()
	add_child(arena)
	boss = arena.get_node("Boss") as BossPrototype
	player = arena.get_node("Player") as Player
	# Hit-stop runs on the wall clock; switch it off so runs are repeatable.
	var no_stop: Array[float] = [0.0, 0.0, 0.0]
	player.light_hitstop_combo = no_stop
	player.heavy_hitstop = 0.0
	player.hp_changed.connect(_on_hp_changed)
	boss.attack_started.connect(_on_attack_started)
	boss.phase_changed.connect(_on_phase_changed)
	bot = BossBot.new()
	bot.player = player
	bot.boss = boss
	bot.enabled = false
	add_child(bot)
	_last_hp = player.hp

func _on_hp_changed(current: int, _maximum: int) -> void:
	if (_running or log_hits) and current < _last_hp:
		_hits.append({
			"t": snappedf(_clock, 0.01),
			"amount": _last_hp - current,
			"state": BossPrototype.State.keys()[boss._state],
			"attack": BossPrototype.Attack.keys()[boss._current_attack],
			"boss_hp": boss.hp,
			"dx": snappedf(player.global_position.x - boss.global_position.x, 1.0),
			"py": snappedf(player.global_position.y, 1.0),
			"touching": _touching(),
		})
	if current <= 0:
		_lethal = true
		player.hp = 1
		current = 1
	_last_hp = current

## Names of the enemy hitboxes overlapping the player right now.
func _touching() -> Array:
	var names: Array = []
	var space := player.get_world_2d().direct_space_state
	if space == null:
		return names
	var query := PhysicsShapeQueryParameters2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(52.0, 88.0)
	query.shape = rect
	query.transform = Transform2D(0.0, player.global_position)
	query.collision_mask = 16
	query.collide_with_areas = true
	query.collide_with_bodies = false
	for hit in space.intersect_shape(query, 8):
		var collider := hit["collider"] as Node
		if collider == null:
			continue
		var script: Script = collider.get_script()
		names.append(script.resource_path.get_file().get_basename() if script != null else String(collider.name))
	return names

func _on_attack_started(attack: int) -> void:
	if not _running:
		return
	var key: String = BossPrototype.Attack.keys()[attack]
	_attacks[key] = int(_attacks.get(key, 0)) + 1

func _on_phase_changed(phase: int) -> void:
	if _running:
		_phase_times[phase] = snappedf(_clock, 0.01)

func _physics_process(delta: float) -> void:
	if not _running:
		return
	_clock += delta
	if boss._state != _watch_state:
		_watch_state = boss._state
		_state_started = _clock
	elif boss._state != BossPrototype.State.DORMANT and boss._state != BossPrototype.State.DEAD:
		var held := _clock - _state_started
		if held > _longest_state:
			_longest_state = held
			_longest_state_id = boss._state
	var bounds := boss._arena_bounds()
	if boss.global_position.x < bounds.x + 60.0 or boss.global_position.x > bounds.y - 60.0 or boss.global_position.y > 20.0 or boss.global_position.y < -1000.0:
		_out_of_bounds += 1

func clear_field() -> void:
	for group in ["boss_hazards", "enemy_projectiles"]:
		for node in get_tree().get_nodes_in_group(group):
			node.queue_free()

## Plays one attempt. Returns a Dictionary of results.
func run_attempt(seed_value: int, reaction_time: float, max_seconds := 240.0, aggression := 1.0) -> Dictionary:
	bot.enabled = false
	bot._release_all()
	clear_field()
	if boss.is_dead() or boss._state != BossPrototype.State.DORMANT:
		boss._respawn()
	GameState.set_channel("boss_defeated", false, true)
	# A won attempt unlocks the exit; lock it again so the bot cannot walk out.
	var door := arena.get_node_or_null("ExitDoor")
	if door != null:
		door.call("set_locked", true)
	boss._rng.seed = seed_value
	GameState.has_blessing = true
	player.has_blessing = true
	player.is_invulnerable = false
	player._hurt_invuln_timer = 0.0
	player._hurt_stun_timer = 0.0
	player._cancel_attack(true)
	player._cancel_roll_if_active()
	player._cancel_dash_if_active()
	player._roll_cooldown_timer = 0.0
	player._dash_cooldown_timer = 0.0
	player._set_hp(player.max_hp)
	_last_hp = player.hp
	player.global_position = Vector2(boss.global_position.x - 480.0, -42.0)
	player.velocity = Vector2.ZERO
	await get_tree().physics_frame
	await get_tree().physics_frame
	_clock = 0.0
	_lethal = false
	_hits = []
	_attacks = {}
	_phase_times = {}
	_watch_state = -1
	_longest_state = 0.0
	_longest_state_id = -1
	_out_of_bounds = 0
	bot.reaction_time = reaction_time
	bot.aggression = aggression
	bot.stats = {"rolls": 0, "jumps": 0, "attacks": 0, "deflects": 0}
	bot.enabled = true
	var ai_was := boss.ai_enabled
	boss.ai_enabled = true
	_running = true
	while _clock < max_seconds and not _lethal and not boss.is_dead():
		await get_tree().physics_frame
	_running = false
	boss.ai_enabled = ai_was
	bot.enabled = false
	bot._release_all()
	var won := boss.is_dead()
	var result := {
		"seed": seed_value,
		"reaction": reaction_time,
		"win": won,
		"died": _lethal,
		"time": snappedf(_clock, 0.1),
		"boss_hp": boss.hp,
		"surged": boss._surged,
		"player_hp": player.hp,
		"hits": _hits.duplicate(true),
		"attacks": _attacks.duplicate(),
		"phase_times": _phase_times.duplicate(),
		"longest_state": snappedf(_longest_state, 0.01),
		"longest_state_name": BossPrototype.State.keys()[_longest_state_id] if _longest_state_id >= 0 else "",
		"out_of_bounds": _out_of_bounds,
		"bot": bot.stats.duplicate(),
	}
	clear_field()
	if won:
		# Reset before the exit can open, or the bot's player would walk out of the test.
		boss._respawn()
	await get_tree().physics_frame
	return result
