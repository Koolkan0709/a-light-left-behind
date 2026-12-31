class_name BossPrototype
extends EnemyBase

## The Guardian.
## Slumped and silent until the player approaches, then it fights like a leaping
## arena boss: it hops and vaults around the hall and uses six attacks. Every
## attack has a visible tell and a recovery window to punish:
##   1. Chain Lunge    - throws a chain along a marked lane, then drags itself down it.
##   2. Leaping Slam   - leaps onto a marked spot; shockwaves run along the floor both ways.
##   3. Chain Sweep    - low sweep to jump over (phase 2 adds a high return sweep).
##   4. Dark Orbs      - slow homing orbs; a timed attack sends them back at it.
##   5. Shadow Pillars - marks the ground under the player, then pillars erupt.
##   6. Falling Chains - phase 2 only; marked columns drop from the ceiling.
## Its local clock runs slowed and its poses step at ~6 fps with tremor
## (BossPacing; Engine.time_scale is never touched). Phase 2 starts at 30 HP and
## chains attacks together, ending each chain exhausted. At 21 HP it surges once
## per attempt: the room goes dark, the player is left at 1 HP (never killed)
## and keeps only a small circle of light.
##
## Timing note: "boss-clock seconds" run at half speed in phase 1 and 0.75x in
## phase 2, so 0.5 boss-clock seconds is 1.0 s of real time in phase 1 and
## 0.67 s in phase 2. Active hit windows and flight arcs use real seconds.

enum State {
	DORMANT,
	AWAKENING,
	IDLE,
	HOP,
	VAULT,
	LUNGE_TELL,
	LUNGE_THROW,
	LUNGE_TAUT,
	LUNGE_PULL,
	SLAM_TELL,
	SLAM_LEAP,
	SLAM_IMPACT,
	SWEEP_TELL,
	SWEEP,
	SWEEP_HIGH_TELL,
	SWEEP_HIGH,
	ORB_TELL,
	ORB_CAST,
	PILLAR_TELL,
	PILLAR_CAST,
	RAIN_TELL,
	RAIN_CAST,
	SURGE,
	RECOVER,
	EXHAUSTED,
	DEAD,
}

enum Attack { NONE, LUNGE, SLAM, SWEEP, ORBS, PILLARS, RAIN, HOP_IN, HOP_OUT, VAULT }

const BODY_HALF_HEIGHT := 129.0
const BODY_HALF_WIDTH := 85.0
const PLAYER_HALF_HEIGHT := 42.0
const AIR_WATCHDOG := 3.0

@export_group("Arena / Wake")
@export var start_facing := -1.0
@export var wake_range := 520.0
@export var wake_height := 320.0
@export var wake_time := 0.85
## Landing spots stay this far from the arena walls.
@export var arena_margin := 120.0
## 0 = a different attack order every attempt; any other number repeats the same order.
@export var ai_seed := 0
## Off = the Guardian wakes and stands idle; attacks only run when called (used by tests).
@export var ai_enabled := true

@export_group("Rhythm (boss-clock seconds)")
@export var attack_cooldown := 0.35
@export var recover_time := 0.75
@export var close_range := 320.0
@export var mid_range := 760.0

@export_group("1. Chain Lunge")
@export var lunge_tell_time := 0.5
@export var lunge_chain_reach := 560.0
@export var lunge_chain_speed := 2600.0
## Height of the chain lane's centre above the floor. A crouch ducks under it.
@export var lunge_chain_height := 66.0
@export var lunge_chain_thickness := 36.0
@export var lunge_chain_damage := 1
@export var lunge_taut_time := 0.3
@export var lunge_pull_speed := 1150.0
@export var lunge_stop_short := 110.0
@export var lunge_damage := 2
@export var lunge_knockback := 620.0
@export var lunge_lift := -300.0
@export var lunge_reach := 100.0
@export var lunge_box_size := Vector2(150, 176)
@export var lunge_recover_time := 0.7

@export_group("2. Leaping Slam")
@export var slam_tell_time := 0.4
@export var slam_apex := 380.0
@export var slam_max_distance := 1000.0
@export var slam_width := 330.0
@export var slam_height := 120.0
## Real seconds.
@export var slam_active_time := 0.14
@export var slam_damage := 2
@export var slam_knockback := 700.0
@export var slam_lift := -360.0
@export var slam_recover_time := 0.75
@export var shockwave_speed := 440.0
@export var shockwave_damage := 1
@export var shockwave_range := 820.0
@export var shockwave_size := Vector2(40, 48)
@export var shockwave_knockback := 480.0
@export var shockwave_lift := -260.0
@export var shockwave_color := Color(0.74, 0.5, 1.0, 1.0)

@export_group("3. Chain Sweep")
@export var sweep_tell_time := 0.45
@export var sweep_reach := 430.0
@export var sweep_low_height := 62.0
## Real seconds.
@export var sweep_active_time := 0.16
@export var sweep_damage := 1
@export var sweep_knockback := 560.0
@export var sweep_lift := -420.0
@export var sweep_high_tell_time := 0.25
## The high sweep covers this band above the floor. A standing player is under it.
@export var sweep_high_bottom := 100.0
@export var sweep_high_top := 230.0
@export var sweep_recover_time := 0.6

@export_group("4. Dark Orbs")
@export var orb_tell_time := 0.5
@export var orb_count := 3
@export var orb_count_phase2 := 4
@export var orb_interval := 0.22
@export var orb_speed := 250.0
@export var orb_speed_phase2 := 290.0
@export var orb_turn_rate := 1.4
@export var orb_homing_time := 1.6
@export var orb_lifetime := 5.5
@export var orb_size := 30.0
@export var orb_damage := 1
@export var orb_deflected_damage := 2
@export var orb_recover_time := 0.5
@export var orb_color := Color(0.6, 0.34, 0.98, 1.0)

@export_group("5. Shadow Pillars")
@export var pillar_tell_time := 0.45
@export var pillar_count := 3
@export var pillar_count_phase2 := 5
@export var pillar_interval := 0.4
## Real seconds the mark follows the player before it locks.
@export var pillar_track_time := 0.3
## Real seconds between the mark locking and the pillar erupting.
@export var pillar_fuse_time := 0.5
@export var pillar_fuse_time_phase2 := 0.4
@export var pillar_active_time := 0.3
@export var pillar_width := 96.0
@export var pillar_height := 520.0
@export var pillar_damage := 1
@export var pillar_recover_time := 0.5

@export_group("6. Falling Chains (phase 2)")
@export var rain_tell_time := 0.5
@export var rain_waves := 2
@export var rain_wave_gap := 0.55
@export var rain_spacing := 260.0
@export var rain_span := 1560.0
## Real seconds a column is marked before its chain falls.
@export var rain_warn_time := 0.85
@export var rain_fall_speed := 2400.0
@export var rain_width := 54.0
@export var rain_damage := 1
@export var rain_recover_time := 0.6
@export var rain_fallback_height := 840.0

@export_group("Movement")
@export var hop_speed := 620.0
@export var hop_lift := 700.0
@export var vault_tell_time := 0.18
@export var vault_apex := 400.0
@export var vault_overshoot := 340.0

@export_group("Surge (Locked Beat)")
@export var surge_trigger_hp := 21
@export var surge_snap_time := 0.35
@export var surge_wait_time := 2.0
@export var surge_invuln_time := 2.0
@export var surge_damage := 99
@export var surge_knockback := 560.0
@export var surge_lift := -260.0
@export var surge_recover_time := 0.9
@export var surge_arena_margin := 150.0
@export var surge_leap_lift := 1100.0
@export var surge_light_radius := 190.0
@export var surge_darkness := 0.96
@export var surge_aura_color := Color(0.28, 0.06, 0.38, 0.55)
@export var chain_flash_color := Color(1.0, 0.62, 0.95, 0.95)
@export var chain_dim_color := Color(0.25, 0.08, 0.32, 0.55)

@export_group("Phase 2")
@export var phase2_hp := 30
@export var phase2_tempo_multiplier := 1.5
@export var combo_followup_time := 0.2
## Real seconds.
@export var exhaust_time := 1.6
@export var exhausted_damage_bonus := 1

@export_group("Fairness")
## Roll i-frames keep protecting against body contact this long after a roll ends,
## so a roll can pass through the Guardian.
@export var contact_roll_grace := 0.12
## At or below this player HP the Guardian falters: its tells run slower.
@export var falter_player_hp := 1
## Tell clock multiplier while faltering (0.8 = tells last 25% longer). 1 = off.
@export_range(0.3, 1.0) var falter_tell_scale := 0.8

@export_group("Visuals & UI")
@export var show_title_bar := true
## Seconds the title stays up after waking. 0 = stays for the whole fight.
@export var title_hold_time := 4.5
@export var exit_door_path: NodePath
## Seconds after the Guardian falls before the exit opens, so the moment can land.
@export var exit_unlock_delay := 1.4
@export var dormant_tint := Color(0.55, 0.57, 0.64, 1.0)
@export var telegraph_tint := Color(1.0, 0.44, 0.24, 1.0)
@export var magic_tint := Color(0.78, 0.6, 1.0, 1.0)
@export var surge_tint := Color(1.0, 0.96, 0.86, 1.0)
@export var exhaust_tint := Color(0.56, 0.72, 0.96, 1.0)
@export var lunge_box_color := Color(1.0, 0.52, 0.3, 0.65)
@export var slam_box_color := Color(1.0, 0.4, 0.2, 0.65)
@export var sweep_box_color := Color(1.0, 0.6, 0.32, 0.7)
@export var warn_color := Color(1.0, 0.58, 0.28, 0.3)
@export var visor_glow_color := Color(1.0, 0.72, 0.4, 0.85)

@export_group("Music")
@export var music_phase1 := "boss_phase1"
@export var music_phase2 := "boss_phase2"

@export_group("Camera")
## Leans the player's camera toward the Guardian so both stay in view.
@export var camera_lean_enabled := true
@export var camera_lean_max := 380.0
@export var camera_lean_speed := 3.0

signal phase_changed(phase: int)
signal surge_started
signal defeated
signal attack_started(attack: int)

@onready var _pacing: BossPacing = get_node_or_null("Pacing") as BossPacing
@onready var _title_bar: CanvasLayer = get_node_or_null("TitleBar") as CanvasLayer
@onready var _title_root: Control = get_node_or_null("TitleBar/Root") as Control
@onready var _attack_hitbox: Area2D = $AttackHitbox
@onready var _attack_shape: CollisionShape2D = $AttackHitbox/CollisionShape2D
@onready var _attack_visual: Node2D = $AttackHitbox/Visual
@onready var _attack_rect: ColorRect = $AttackHitbox/Visual/ColorRect
@onready var _surge_aura: ColorRect = get_node_or_null("SurgeAura") as ColorRect
@onready var _chains: GuardianChainVisual = get_node_or_null("Visual/Chains") as GuardianChainVisual
@onready var _chain_visual: GuardianChainVisual = get_node_or_null("ChainVisual") as GuardianChainVisual
@onready var _tells: GuardianTellPainter = get_node_or_null("Tells") as GuardianTellPainter
@onready var _arm_left: ColorRect = get_node_or_null("Visual/ArmLeft") as ColorRect
@onready var _arm_right: ColorRect = get_node_or_null("Visual/ArmRight") as ColorRect
@onready var _surge_overlay: CanvasLayer = get_node_or_null("SurgeOverlay") as CanvasLayer
@onready var _darkness: ColorRect = get_node_or_null("SurgeOverlay/Darkness") as ColorRect
@onready var _warnings: Control = get_node_or_null("SurgeOverlay/Warnings") as Control

var _state := State.DORMANT
var _phase := 0
var _surged := false
var _surge_pending := false
var _surge_hit_applied := false
var _state_timer := 0.0
var _state_age := 0.0
var _think_timer := 0.0
var _facing := -1.0
var _current_attack: int = Attack.NONE
var _last_attack: int = Attack.NONE
var _last_was_move := false
var _last_chain_first: int = Attack.NONE
var _rain_rest := 0
var _phase2_opener := false
var _queue: Array[int] = []
var _chain_active := false
var _exhaust_after := false
var _hit_bodies: Array[Node2D] = []
var _spawned: Array[Node] = []
var _rng := RandomNumberGenerator.new()
var _floor_y := 0.0
var _contact_grace := 0.0
var _player: Player

var _lunge_dir := -1.0
var _chain_len := 0.0
var _chain_max := 0.0
var _chain_tip_x := 0.0
var _pull_target_x := 0.0
var _slam_target_x := 0.0
var _sweep_dir := -1.0
var _orbs_left := 0
var _orb_total := 0
var _orb_charge_root: Node2D
var _orb_charges: Array[Polygon2D] = []
var _pillars_left := 0
var _rain_wave := 0
var _vault_target_x := 0.0
var _vault_launched := false

var _surge_stage := 0
var _surge_anim := 0.0
var _surge_leap_timer := 0.0
var _dark_active := false
var _dark_material: ShaderMaterial
var _wake_t := 0.0
var _visual_frame := 0
var _title_age := 0.0
var _own_tells: Array = []
var _lean := 0.0
var _exit_unlock_timer := 0.0
var _lean_camera: Camera2D

var _target_pose_scale := Vector2.ONE
var _target_pose_offset := Vector2.ZERO

func _ready() -> void:
	super._ready()
	_facing = signf(start_facing) if not is_zero_approx(start_facing) else -1.0
	if ai_seed != 0:
		_rng.seed = ai_seed
	else:
		_rng.randomize()
	if _attack_shape.shape != null:
		_attack_shape.shape = _attack_shape.shape.duplicate()
	if _darkness != null:
		_dark_material = _darkness.material as ShaderMaterial
	if _tells != null:
		_tells.top_level = true
		_tells.global_position = Vector2.ZERO
	if _chains != null:
		_chains.set_strands(_binding_strands())
		_chains.set_color(chain_dim_color)
	_floor_y = global_position.y + BODY_HALF_HEIGHT
	_build_orb_charges()
	_enter_dormant()

func _exit_tree() -> void:
	_clear_hazards()
	if _lean_camera != null and is_instance_valid(_lean_camera):
		_lean_camera.position.x = 0.0

func _physics_process(delta: float) -> void:
	if _dead:
		_tick_respawn(delta)
		_update_camera_lean(delta)
		if _exit_unlock_timer > 0.0:
			_exit_unlock_timer -= delta
			if _exit_unlock_timer <= 0.0:
				_unlock_exit_door()
		return
	_tick_flash(delta)
	_player = get_tree().get_first_node_in_group("player") as Player
	_state_age += delta
	_tick_contact_grace(delta)
	# The slam hurts through its own, bigger landing hit, so body contact is off for it.
	if _state != State.SURGE and _state != State.SLAM_LEAP and _state != State.SLAM_IMPACT:
		_tick_boss_contact_damage()
	var suppressed := _is_suppressed()
	var surging := _state == State.SURGE
	match _state:
		State.DORMANT:
			_tick_dormant(delta)
		State.AWAKENING:
			_tick_awakening(delta)
		State.IDLE:
			_tick_idle(delta)
		State.HOP:
			_tick_hop(delta)
		State.VAULT:
			_tick_vault(delta)
		State.LUNGE_TELL:
			_tick_lunge_tell(delta)
		State.LUNGE_THROW:
			_tick_lunge_throw(delta)
		State.LUNGE_TAUT:
			_tick_lunge_taut(delta)
		State.LUNGE_PULL:
			_tick_lunge_pull(delta)
		State.SLAM_TELL:
			_tick_slam_tell(delta)
		State.SLAM_LEAP:
			_tick_slam_leap(delta)
		State.SLAM_IMPACT:
			_tick_slam_impact(delta)
		State.SWEEP_TELL:
			_tick_sweep_tell(delta)
		State.SWEEP:
			_tick_sweep(delta)
		State.SWEEP_HIGH_TELL:
			_tick_sweep_high_tell(delta)
		State.SWEEP_HIGH:
			_tick_sweep_high(delta)
		State.ORB_TELL:
			_tick_orb_tell(delta)
		State.ORB_CAST:
			_tick_orb_cast(delta)
		State.PILLAR_TELL:
			_tick_pillar_tell(delta)
		State.PILLAR_CAST:
			_tick_pillar_cast(delta)
		State.RAIN_TELL:
			_tick_rain_tell(delta)
		State.RAIN_CAST:
			_tick_rain_cast(delta)
		State.SURGE:
			_tick_surge(delta)
		State.RECOVER:
			_tick_recover(delta)
		State.EXHAUSTED:
			_tick_exhausted(delta)
		State.DEAD:
			pass
	_update_visual_motion(delta, suppressed, surging)
	_update_tells()
	_update_darkness()
	_update_camera_lean(delta)
	_tick_title(delta)

func _allows_knockback(_is_heavy: bool) -> bool:
	return false

func take_damage(amount: int, knockback_x: float, is_heavy := false) -> bool:
	if _dead or amount <= 0:
		return false
	if _state == State.DORMANT:
		_awaken()
	var final_amount := amount
	if _state == State.EXHAUSTED:
		final_amount += exhausted_damage_bonus
	if _surge_enabled() and not _surged:
		var floor_hp := surge_trigger_hp if hp > surge_trigger_hp else 1
		if hp - final_amount < floor_hp:
			final_amount = maxi(hp - floor_hp, 0)
	if final_amount <= 0:
		if not _surged and hp <= surge_trigger_hp:
			_update_phase_after_damage()
		return false
	var applied := super.take_damage(final_amount, knockback_x, is_heavy)
	if applied and not _dead:
		_update_phase_after_damage()
	return applied

func _die() -> void:
	_state = State.DEAD
	_queue.clear()
	_chain_active = false
	_surge_stage = 0
	_cancel_attack()
	_clear_chain()
	_clear_hazards()
	_hide_orb_charges()
	_clear_darkness()
	_show_arms(false)
	_own_tells = []
	if _tells != null:
		_tells.set_boxes([])
	if _title_bar != null:
		_title_bar.visible = false
	if _surge_aura != null:
		_surge_aura.visible = false
	if _chains != null:
		_chains.visible = false
	if _visual != null:
		_visual.set_flash(false)
		_visual.set_tint(Color.WHITE)
		_visual.set_pose(Vector2.ONE, Vector2.ZERO)
	super._die()
	var vfx := _vfx_parent()
	if vfx != null:
		VfxHelper.death_burst(vfx, global_position, Color(1.0, 0.84, 0.55, 1.0))
		VfxHelper.hit_spark(vfx, global_position, Color(1.0, 0.94, 0.75, 1.0), true)
		VfxHelper.dust_puff(vfx, _feet_pos(), 0.0, 1.6)
	_sfx("boss_die")
	AudioManager.stop_music()
	_shake_player(0.8)
	GameState.set_channel("boss_defeated", true, true)
	if exit_unlock_delay > 0.0:
		_exit_unlock_timer = exit_unlock_delay
	else:
		_unlock_exit_door()
	defeated.emit()

func _respawn() -> void:
	super._respawn()
	_exit_unlock_timer = 0.0
	AudioManager.stop_music()
	_enter_dormant()

# --- Small shared pieces ------------------------------------------------------

func _set_state(next: State, timer := 0.0) -> void:
	_state = next
	_state_timer = timer
	_state_age = 0.0

func _begin(attack: int, next: State, timer := 0.0) -> void:
	_cancel_attack()
	_clear_chain()
	_current_attack = attack
	_last_was_move = _is_move(attack)
	if not _last_was_move:
		_last_attack = attack
	_set_state(next, timer)
	attack_started.emit(attack)

func _is_move(attack: int) -> bool:
	return attack == Attack.HOP_IN or attack == Attack.HOP_OUT or attack == Attack.VAULT

func _ground_tick(delta: float) -> void:
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	if is_on_floor():
		_floor_y = global_position.y + BODY_HALF_HEIGHT

func _air_tick(delta: float) -> void:
	if not is_on_floor() or velocity.y < 0.0:
		velocity.y += gravity * delta
	move_and_slide()

## Launches a ballistic leap that covers dx pixels and peaks apex pixels up.
func _launch(dx: float, apex: float) -> void:
	var g := maxf(gravity, 1.0)
	var vy := sqrt(2.0 * g * maxf(apex, 10.0))
	var air_time := 2.0 * vy / g
	velocity = Vector2(dx / air_time, -vy)

func _sfx(sfx_name: String) -> void:
	AudioManager.play_sfx(sfx_name, 0.04)

func _set_tint(color: Color) -> void:
	if _visual != null:
		_visual.set_tint(color)

func _crouch_pose(pose_scale: Vector2, lean := 0.0) -> void:
	# Squash that keeps the feet planted.
	_set_pose(pose_scale, Vector2(lean, BODY_HALF_HEIGHT * (1.0 - pose_scale.y)))

func _track(node: Node) -> void:
	if _spawned.size() > 32:
		var alive: Array[Node] = []
		for n in _spawned:
			if n != null and is_instance_valid(n) and not n.is_queued_for_deletion():
				alive.append(n)
		_spawned = alive
	_spawned.append(node)

func _clear_hazards() -> void:
	for node in _spawned:
		if node != null and is_instance_valid(node) and not node.is_queued_for_deletion():
			node.queue_free()
	_spawned.clear()

func _clear_chain() -> void:
	if _chain_visual != null:
		_chain_visual.clear()

# --- State entries: rest states -----------------------------------------------

func _enter_dormant() -> void:
	_set_state(State.DORMANT)
	_phase = 0
	_surged = false
	_surge_pending = false
	_surge_hit_applied = false
	_surge_stage = 0
	_surge_anim = 0.0
	_queue.clear()
	_chain_active = false
	_exhaust_after = false
	_current_attack = Attack.NONE
	_last_attack = Attack.NONE
	_last_was_move = false
	_last_chain_first = Attack.NONE
	_rain_rest = 0
	_phase2_opener = false
	_think_timer = 0.0
	_contact_grace = 0.0
	_title_age = 0.0
	velocity.x = 0.0
	_cancel_attack()
	_clear_chain()
	_clear_hazards()
	_hide_orb_charges()
	_clear_darkness()
	_show_arms(false)
	_own_tells = []
	if _tells != null:
		_tells.set_boxes([])
	if _pacing != null:
		_pacing.reset()
	if _surge_aura != null:
		_surge_aura.visible = false
	if _chains != null:
		_chains.visible = false
	if _title_bar != null:
		_title_bar.visible = false
	_face_visual()
	_set_pose(_slump_scale(), Vector2(0.0, BODY_HALF_HEIGHT * (1.0 - _slump_scale().y)))
	_set_tint(dormant_tint)

func _awaken() -> void:
	if _state != State.DORMANT:
		return
	_set_state(State.AWAKENING, wake_time)
	_wake_t = 0.0
	velocity.x = 0.0
	_phase = 0
	_title_age = 0.0
	if _title_bar != null:
		_title_bar.visible = show_title_bar
	if _title_root != null:
		_title_root.modulate.a = 1.0
	_sfx("boss_wake")
	AudioManager.play_music(music_phase1)
	VfxHelper.dust_puff(_vfx_parent(), _feet_pos(), 0.0, 1.2)

func _enter_idle(cooldown := true) -> void:
	_set_state(State.IDLE)
	_current_attack = Attack.NONE
	_queue.clear()
	_chain_active = false
	_exhaust_after = false
	_think_timer = attack_cooldown if cooldown else 0.0
	_cancel_attack()
	_clear_chain()
	_hide_orb_charges()
	_show_arms(false)
	_set_pose(Vector2.ONE, Vector2.ZERO)
	_set_tint(Color.WHITE)

func _start_recover(duration: float, exhaust_after := false) -> void:
	_set_state(State.RECOVER, duration)
	_exhaust_after = exhaust_after
	_cancel_attack()
	_clear_chain()
	_hide_orb_charges()
	_show_arms(false)
	_crouch_pose(Vector2(1.08, 0.88))
	_set_tint(Color(0.8, 0.8, 0.86))

func _enter_exhausted() -> void:
	_set_state(State.EXHAUSTED, exhaust_time)
	_queue.clear()
	_chain_active = false
	_exhaust_after = false
	velocity.x = 0.0
	_cancel_attack()
	_clear_chain()
	var slump := _slump_scale()
	_set_pose(slump, Vector2(0.0, BODY_HALF_HEIGHT * (1.0 - slump.y)))
	_set_tint(exhaust_tint)
	_sfx("boss_exhaust")
	VfxHelper.dust_puff(_vfx_parent(), _feet_pos(), 0.0, 1.0)

## Ends an attack: chains into the next queued attack, or drops into the
## recovery window (phase 1) or exhaustion (end of a phase 2 chain).
func _finish_attack(recover: float) -> void:
	_cancel_attack()
	_clear_chain()
	velocity.x = 0.0
	if not _queue.is_empty():
		_start_recover(combo_followup_time)
	elif _chain_active:
		_chain_active = false
		_start_recover(combo_followup_time, true)
	else:
		_start_recover(recover)

# --- Per-state ticks: rest states ---------------------------------------------

func _tick_dormant(delta: float) -> void:
	_ground_tick(delta)
	velocity.x = 0.0
	if _valid_player():
		var dx := _player.global_position.x - global_position.x
		var dy := _player.global_position.y - global_position.y
		if absf(dx) <= wake_range and absf(dy) <= wake_height:
			_awaken()

func _tick_awakening(delta: float) -> void:
	_ground_tick(delta)
	velocity.x = 0.0
	_state_timer = maxf(_state_timer - delta, 0.0)
	_wake_t = clampf(1.0 - _state_timer / maxf(wake_time, 0.01), 0.0, 1.0)
	var ease_t := smoothstep(0.0, 1.0, _wake_t)
	var slump := _slump_scale()
	_target_pose_scale = slump.lerp(Vector2.ONE, ease_t)
	_target_pose_offset = Vector2(0.0, BODY_HALF_HEIGHT * (1.0 - _target_pose_scale.y))
	_set_tint(dormant_tint.lerp(Color.WHITE, ease_t))
	if _state_timer <= 0.0:
		_set_tint(Color.WHITE)
		if _phase < 1:
			_phase = 1
			phase_changed.emit(1)
		if _phase < 2 and hp <= phase2_hp:
			_enter_phase_two()
		if _surge_pending:
			_surge_pending = false
			_begin_surge()
		else:
			_enter_idle()

func _tick_idle(delta: float) -> void:
	_ground_tick(delta)
	if not _valid_player():
		return
	var dx := _player.global_position.x - global_position.x
	_face_point(dx)
	if not ai_enabled:
		return
	_think_timer = maxf(_think_timer - _state_delta(delta), 0.0)
	if _think_timer <= 0.0:
		_choose_next(dx)

func _tick_recover(delta: float) -> void:
	_ground_tick(delta)
	_state_timer -= _state_delta(delta)
	if _state_timer > 0.0:
		return
	if not _queue.is_empty():
		var next: int = _queue.pop_front()
		_start_attack(next)
	elif _exhaust_after:
		_enter_exhausted()
	else:
		_enter_idle()

func _tick_exhausted(delta: float) -> void:
	_ground_tick(delta)
	_state_timer -= delta
	if _state_timer <= 0.0:
		_enter_idle()

# --- Choosing what to do ------------------------------------------------------

func _choose_next(dx: float) -> void:
	var dist := absf(dx)
	if _phase >= 2:
		_queue = _pick_chain(dist)
		_chain_active = true
		_last_chain_first = _queue[0]
		_rain_rest = 2 if _queue[0] == Attack.RAIN else maxi(_rain_rest - 1, 0)
		var first: int = _queue.pop_front()
		_start_attack(first)
	else:
		_queue.clear()
		_chain_active = false
		_start_attack(_pick_single(dist))

func _start_attack(attack: int) -> void:
	match attack:
		Attack.LUNGE:
			_start_lunge()
		Attack.SLAM:
			_start_slam()
		Attack.SWEEP:
			_start_sweep()
		Attack.ORBS:
			_start_orbs()
		Attack.PILLARS:
			_start_pillars()
		Attack.RAIN:
			_start_rain()
		Attack.HOP_IN:
			_start_hop(1.0)
		Attack.HOP_OUT:
			_start_hop(-1.0)
		Attack.VAULT:
			_start_vault()
		_:
			_enter_idle()

## Phase 1: one attack (or one reposition) at a time, chosen by distance.
func _pick_single(dist: float) -> int:
	var options: Array[int] = []
	var weights: Array[float] = []
	if _player_is_high():
		options = [Attack.ORBS, Attack.PILLARS, Attack.SLAM]
		weights = [2.0, 5.0, 2.0]
	elif dist <= close_range:
		options = [Attack.SWEEP, Attack.PILLARS, Attack.HOP_OUT, Attack.VAULT, Attack.SLAM]
		weights = [3.0, 2.0, 2.0, 3.0, 2.0]
		if _player_cornered():
			# Give a cornered player room instead of boxing them in.
			weights[2] = 5.0
			weights[3] = 0.0
	elif dist <= mid_range:
		options = [Attack.LUNGE, Attack.SLAM, Attack.ORBS, Attack.PILLARS]
		weights = [4.0, 3.0, 3.0, 2.0]
	else:
		options = [Attack.SLAM, Attack.ORBS, Attack.HOP_IN]
		weights = [4.0, 3.0, 2.0]
	for i in options.size():
		if options[i] == _last_attack:
			weights[i] *= 0.2
		if _last_was_move and _is_move(options[i]):
			weights[i] = 0.0
	return options[_weighted_pick(weights)]

## Phase 2: short chains of attacks that end in exhaustion.
func _pick_chain(dist: float) -> Array[int]:
	if _phase2_opener:
		# Phase 2 always opens with its own attack, so it is first met in the light.
		_phase2_opener = false
		var opener: Array[int] = [Attack.RAIN]
		return opener
	var chains: Array = []
	var weights: Array[float] = []
	if _player_is_high():
		chains = [[Attack.ORBS, Attack.SLAM], [Attack.PILLARS, Attack.SLAM], [Attack.RAIN]]
		weights = [2.0, 4.0, 3.0]
	elif dist <= close_range:
		chains = [[Attack.SWEEP, Attack.SLAM], [Attack.PILLARS, Attack.SLAM], [Attack.SWEEP, Attack.LUNGE], [Attack.RAIN]]
		weights = [3.0, 2.0, 2.0, 1.0]
	elif dist <= mid_range:
		chains = [[Attack.LUNGE, Attack.SLAM], [Attack.SLAM, Attack.SWEEP], [Attack.ORBS, Attack.LUNGE], [Attack.PILLARS, Attack.SLAM], [Attack.RAIN]]
		weights = [3.0, 3.0, 2.0, 2.0, 2.0]
	else:
		chains = [[Attack.SLAM, Attack.SWEEP], [Attack.ORBS, Attack.SLAM], [Attack.RAIN]]
		weights = [4.0, 3.0, 2.0]
	for i in chains.size():
		var first: int = chains[i][0]
		if first == _last_chain_first:
			weights[i] *= 0.2
		if first == Attack.RAIN and _rain_rest > 0:
			weights[i] = 0.0
	var picked: Array = chains[_weighted_pick(weights)]
	var result: Array[int] = []
	for a in picked:
		result.append(int(a))
	return result

func _weighted_pick(weights: Array[float]) -> int:
	var total := 0.0
	for w in weights:
		total += w
	if total <= 0.0:
		return 0
	var roll := _rng.randf() * total
	for i in weights.size():
		roll -= weights[i]
		if roll <= 0.0:
			return i
	return weights.size() - 1

func _player_is_high() -> bool:
	if not _valid_player():
		return false
	return _floor_y - (_player.global_position.y + PLAYER_HALF_HEIGHT) > 200.0

func _player_cornered() -> bool:
	if not _valid_player():
		return false
	var bounds := _arena_bounds()
	var px := _player.global_position.x
	return px - bounds.x < 230.0 or bounds.y - px < 230.0

# --- Movement: hop and vault --------------------------------------------------

## toward > 0 hops at the player, toward < 0 hops away from them.
func _start_hop(toward := 1.0, allow_fallback := true) -> void:
	var away := toward <= 0.0
	var dir := _dir_to_player() * (-1.0 if away else 1.0)
	var bounds := _arena_bounds()
	var room := (global_position.x - bounds.x) if dir < 0.0 else (bounds.y - global_position.x)
	if room < arena_margin + 180.0:
		# No room that way. Backing into a wall would mean hopping through the
		# player, so go over them instead, with the vault's landing mark.
		if away and allow_fallback:
			_start_vault(false)
		else:
			_skip_move()
		return
	_begin(Attack.HOP_OUT if away else Attack.HOP_IN, State.HOP)
	_face_player()
	velocity = Vector2(dir * hop_speed, -hop_lift)
	_set_pose(Vector2(0.88, 1.12), Vector2.ZERO)
	_set_tint(Color.WHITE)
	_sfx("boss_leap")
	VfxHelper.dust_puff(_vfx_parent(), _feet_pos(), dir, 1.0)

## A reposition that had nowhere to go: think again soon, and pick an attack next.
func _skip_move() -> void:
	_enter_idle()
	_last_was_move = true
	_think_timer = attack_cooldown * 0.4

func _tick_hop(delta: float) -> void:
	_air_tick(delta)
	if (_state_age > 0.08 and is_on_floor()) or _state_age > AIR_WATCHDOG:
		velocity.x = 0.0
		_floor_y = global_position.y + BODY_HALF_HEIGHT
		VfxHelper.dust_puff(_vfx_parent(), _feet_pos(), 0.0, 1.1)
		_enter_idle()
		_think_timer = attack_cooldown * 0.4

## Leaps over the player to land behind them. No attack: only the body hurts.
func _start_vault(allow_fallback := true) -> void:
	var px := _player.global_position.x if _valid_player() else global_position.x
	var side := _dir_to_player()
	var target := _clamp_to_arena(px + side * vault_overshoot)
	if absf(target - px) < BODY_HALF_WIDTH + 130.0:
		# The far side is walled off: back away instead.
		if allow_fallback:
			_start_hop(-1.0, false)
		else:
			_skip_move()
		return
	_begin(Attack.VAULT, State.VAULT, vault_tell_time)
	_vault_target_x = target
	_vault_launched = false
	velocity.x = 0.0
	_face_player()
	_crouch_pose(Vector2(1.1, 0.84))
	_set_tint(Color.WHITE)

func _tick_vault(delta: float) -> void:
	if not _vault_launched:
		_ground_tick(delta)
		_state_timer -= _state_delta(delta)
		if _state_timer <= 0.0:
			_vault_launched = true
			_state_age = 0.0
			_launch(_vault_target_x - global_position.x, vault_apex)
			_set_pose(Vector2(0.86, 1.16), Vector2.ZERO)
			_sfx("boss_leap")
			VfxHelper.dust_puff(_vfx_parent(), _feet_pos(), signf(velocity.x), 1.4)
		return
	_air_tick(delta)
	if (_state_age > 0.12 and is_on_floor()) or _state_age > AIR_WATCHDOG:
		velocity = Vector2.ZERO
		_floor_y = global_position.y + BODY_HALF_HEIGHT
		_shake_player(0.18)
		VfxHelper.dust_puff(_vfx_parent(), _feet_pos(), 0.0, 1.4)
		_face_player()
		_enter_idle()
		_think_timer = attack_cooldown * 0.4

# --- 1. Chain Lunge -----------------------------------------------------------

func _start_lunge() -> void:
	_begin(Attack.LUNGE, State.LUNGE_TELL, lunge_tell_time)
	velocity.x = 0.0
	_face_player()
	_lunge_dir = _facing
	_chain_len = 0.0
	_chain_max = _measure_chain_reach(_lunge_dir)
	_crouch_pose(Vector2(0.92, 1.08), -_facing * 12.0)
	_set_tint(telegraph_tint)
	_sfx("boss_tell")

func _tick_lunge_tell(delta: float) -> void:
	_ground_tick(delta)
	# Tracks the player for the first part of the tell, then commits.
	if _state_timer > lunge_tell_time * 0.35:
		_face_player()
		_lunge_dir = _facing
		_chain_max = _measure_chain_reach(_lunge_dir)
	_state_timer -= _state_delta(delta)
	if _state_timer <= 0.0:
		_enter_lunge_throw()

func _enter_lunge_throw() -> void:
	_set_state(State.LUNGE_THROW)
	_hit_bodies.clear()
	_lunge_dir = _facing
	_chain_max = _measure_chain_reach(_lunge_dir)
	_chain_len = 0.0
	_set_pose(Vector2(1.12, 0.94), Vector2(_facing * 8.0, BODY_HALF_HEIGHT * 0.06))
	_set_tint(Color.WHITE)
	_sfx("boss_chain")

func _tick_lunge_throw(delta: float) -> void:
	_ground_tick(delta)
	_chain_len = minf(_chain_len + lunge_chain_speed * delta, _chain_max)
	var lane_y := BODY_HALF_HEIGHT - lunge_chain_height
	_enable_attack(Vector2(maxf(_chain_len, 8.0), lunge_chain_thickness), Vector2(_lunge_dir * (BODY_HALF_WIDTH + _chain_len * 0.5), lane_y), lunge_box_color)
	_show_thrown_chain(global_position.x + _lunge_dir * (BODY_HALF_WIDTH + _chain_len), false)
	_tick_attack_hit(lunge_chain_damage, lunge_knockback * 0.6, lunge_lift * 0.6, _lunge_dir)
	if _chain_len >= _chain_max or _state_age > 1.0:
		_enter_lunge_taut()

func _enter_lunge_taut() -> void:
	_set_state(State.LUNGE_TAUT, lunge_taut_time)
	_cancel_attack()
	_chain_tip_x = global_position.x + _lunge_dir * (BODY_HALF_WIDTH + _chain_len)
	_pull_target_x = _chain_tip_x - _lunge_dir * (BODY_HALF_WIDTH + lunge_stop_short)
	_crouch_pose(Vector2(0.94, 1.06), -_facing * 10.0)
	_set_tint(telegraph_tint)
	VfxHelper.dust_puff(_vfx_parent(), Vector2(_chain_tip_x, _floor_y - lunge_chain_height), -_lunge_dir, 0.9)

func _tick_lunge_taut(delta: float) -> void:
	_ground_tick(delta)
	_show_thrown_chain(_chain_tip_x, true)
	_state_timer -= _state_delta(delta)
	if _state_timer <= 0.0:
		_enter_lunge_pull()

func _enter_lunge_pull() -> void:
	_set_state(State.LUNGE_PULL)
	_hit_bodies.clear()
	if (_pull_target_x - global_position.x) * _lunge_dir <= 4.0:
		# Too close to a wall for the chain to carry it anywhere.
		_after_lunge()
		return
	velocity.x = _lunge_dir * lunge_pull_speed
	_face_visual()
	_set_pose(Vector2(1.24, 0.86), Vector2(0.0, BODY_HALF_HEIGHT * 0.14))
	_set_tint(Color.WHITE)
	_enable_attack(lunge_box_size, Vector2(_lunge_dir * lunge_reach, -8.0), lunge_box_color)
	_sfx("boss_leap")
	VfxHelper.dust_puff(_vfx_parent(), _feet_pos(), _lunge_dir, 1.3)

func _tick_lunge_pull(delta: float) -> void:
	_apply_gravity(delta)
	velocity.x = _lunge_dir * lunge_pull_speed
	move_and_slide()
	_show_thrown_chain(_chain_tip_x, true)
	_tick_attack_hit(lunge_damage, lunge_knockback, lunge_lift, _lunge_dir)
	var remaining := (_pull_target_x - global_position.x) * _lunge_dir
	if remaining <= 0.0 or is_on_wall() or _state_age > 1.2:
		_after_lunge()

func _after_lunge() -> void:
	velocity.x = 0.0
	_finish_attack(lunge_recover_time)

## How far the chain can fly before it meets a wall.
func _measure_chain_reach(dir: float) -> float:
	var space := get_world_2d().direct_space_state
	if space == null:
		return lunge_chain_reach
	var from := Vector2(global_position.x + dir * BODY_HALF_WIDTH, _floor_y - lunge_chain_height)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(dir * lunge_chain_reach, 0.0), 1)
	query.exclude = [get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return lunge_chain_reach
	var hit_pos: Vector2 = hit["position"]
	return clampf(absf(hit_pos.x - from.x) - 6.0, 0.0, lunge_chain_reach)

func _show_thrown_chain(tip_world_x: float, taut: bool) -> void:
	if _chain_visual == null:
		return
	var hand := Vector2(_lunge_dir * (BODY_HALF_WIDTH - 10.0), BODY_HALF_HEIGHT - lunge_chain_height)
	var tip := Vector2(tip_world_x - global_position.x, BODY_HALF_HEIGHT - lunge_chain_height)
	if (tip.x - hand.x) * _lunge_dir < 4.0:
		_chain_visual.clear()
		return
	var flash := taut and int(_state_age * 16.0) % 2 == 0
	_chain_visual.set_color(chain_flash_color if flash else Color(0.6, 0.56, 0.66, 1.0))
	_chain_visual.set_line(hand, tip, 0.0)

# --- 2. Leaping Slam ----------------------------------------------------------

func _start_slam() -> void:
	_begin(Attack.SLAM, State.SLAM_TELL, slam_tell_time)
	velocity.x = 0.0
	_face_player()
	_slam_target_x = _slam_aim_x()
	_crouch_pose(Vector2(1.1, 0.82))
	_set_tint(telegraph_tint)
	_sfx("boss_tell")

func _slam_aim_x() -> float:
	var px := _player.global_position.x if _valid_player() else global_position.x
	var dx := clampf(px - global_position.x, -slam_max_distance, slam_max_distance)
	return _clamp_to_arena(global_position.x + dx)

func _tick_slam_tell(delta: float) -> void:
	_ground_tick(delta)
	# The landing mark follows the player, then locks before takeoff.
	if _state_timer > slam_tell_time * 0.3:
		_slam_target_x = _slam_aim_x()
		_face_point(_slam_target_x - global_position.x)
	_state_timer -= _state_delta(delta)
	if _state_timer <= 0.0:
		_enter_slam_leap()

func _enter_slam_leap() -> void:
	_set_state(State.SLAM_LEAP)
	_launch(_slam_target_x - global_position.x, slam_apex)
	_set_pose(Vector2(0.86, 1.16), Vector2.ZERO)
	_set_tint(Color.WHITE)
	_sfx("boss_leap")
	VfxHelper.dust_puff(_vfx_parent(), _feet_pos(), signf(velocity.x), 1.5)

func _tick_slam_leap(delta: float) -> void:
	_air_tick(delta)
	if (_state_age > 0.12 and is_on_floor()) or _state_age > AIR_WATCHDOG:
		_enter_slam_impact()

func _enter_slam_impact() -> void:
	_set_state(State.SLAM_IMPACT, slam_active_time)
	_hit_bodies.clear()
	velocity = Vector2.ZERO
	_floor_y = global_position.y + BODY_HALF_HEIGHT
	_crouch_pose(Vector2(1.16, 0.84))
	_set_tint(Color.WHITE)
	_enable_attack(Vector2(slam_width, slam_height), Vector2(0.0, BODY_HALF_HEIGHT - slam_height * 0.5), slam_box_color)
	_spawn_shockwave(-1.0)
	_spawn_shockwave(1.0)
	_sfx("boss_slam")
	_shake_player(0.4 if _player_near(global_position, 520.0) else 0.16)
	VfxHelper.dust_puff(_vfx_parent(), _feet_pos() + Vector2(-70.0, 0.0), 1.0, 1.5)
	VfxHelper.dust_puff(_vfx_parent(), _feet_pos() + Vector2(70.0, 0.0), -1.0, 1.5)

func _tick_slam_impact(delta: float) -> void:
	_ground_tick(delta)
	_tick_attack_hit(slam_damage, slam_knockback, slam_lift, 0.0)
	_state_timer -= delta
	if _state_timer <= 0.0:
		_finish_attack(slam_recover_time)

func _spawn_shockwave(dir: float) -> EnemyProjectile:
	var parent := _vfx_parent()
	if parent == null:
		return null
	var wave := EnemyProjectile.new()
	wave.speed = shockwave_speed
	wave.damage = shockwave_damage
	wave.lifetime = shockwave_range / maxf(shockwave_speed, 1.0)
	wave.direction = Vector2(dir, 0.0)
	wave.color = shockwave_color
	wave.size = shockwave_size
	wave.deflectable = false
	wave.knockback = shockwave_knockback
	wave.knockback_lift = shockwave_lift
	parent.add_child(wave)
	wave.global_position = Vector2(global_position.x + dir * (BODY_HALF_WIDTH + 24.0), _floor_y - shockwave_size.y * 0.5 - 2.0)
	wave.reset_physics_interpolation()
	_track(wave)
	return wave

# --- 3. Chain Sweep -----------------------------------------------------------

func _start_sweep() -> void:
	_begin(Attack.SWEEP, State.SWEEP_TELL, sweep_tell_time)
	velocity.x = 0.0
	_face_player()
	_sweep_dir = _facing
	_crouch_pose(Vector2(1.06, 0.9), -_facing * 14.0)
	_set_tint(telegraph_tint)
	_sfx("boss_tell")

func _tick_sweep_tell(delta: float) -> void:
	_ground_tick(delta)
	if _state_timer > sweep_tell_time * 0.35:
		_face_player()
		_sweep_dir = _facing
	_show_sweep_chain(0.0, true, false)
	_state_timer -= _state_delta(delta)
	if _state_timer <= 0.0:
		_enter_sweep()

func _enter_sweep() -> void:
	_set_state(State.SWEEP, sweep_active_time)
	_hit_bodies.clear()
	_sweep_dir = _facing
	_set_pose(Vector2(1.14, 0.92), Vector2(_facing * 12.0, BODY_HALF_HEIGHT * 0.08))
	_set_tint(Color.WHITE)
	_enable_attack(Vector2(sweep_reach, sweep_low_height), Vector2(_sweep_dir * (BODY_HALF_WIDTH + sweep_reach * 0.5), BODY_HALF_HEIGHT - sweep_low_height * 0.5), sweep_box_color)
	_sfx("boss_sweep")
	VfxHelper.dust_puff(_vfx_parent(), _feet_pos() + Vector2(_sweep_dir * (BODY_HALF_WIDTH + sweep_reach * 0.5), 0.0), _sweep_dir, 1.2)

func _tick_sweep(delta: float) -> void:
	_ground_tick(delta)
	_tick_attack_hit(sweep_damage, sweep_knockback, sweep_lift, _sweep_dir)
	_show_sweep_chain(1.0 - clampf(_state_timer / maxf(sweep_active_time, 0.01), 0.0, 1.0), false, false)
	_state_timer -= delta
	if _state_timer <= 0.0:
		if _sweep_is_double():
			_enter_sweep_high_tell()
		else:
			_finish_attack(sweep_recover_time)

func _sweep_is_double() -> bool:
	return _phase >= 2

func _enter_sweep_high_tell() -> void:
	_set_state(State.SWEEP_HIGH_TELL, sweep_high_tell_time)
	_cancel_attack()
	_set_pose(Vector2(0.94, 1.1), Vector2(_facing * 6.0, 0.0))
	_set_tint(telegraph_tint)
	_sfx("boss_tell")

func _tick_sweep_high_tell(delta: float) -> void:
	_ground_tick(delta)
	_show_sweep_chain(1.0, true, true)
	_state_timer -= _state_delta(delta)
	if _state_timer <= 0.0:
		_enter_sweep_high()

func _enter_sweep_high() -> void:
	_set_state(State.SWEEP_HIGH, sweep_active_time)
	_hit_bodies.clear()
	_set_pose(Vector2(1.12, 0.96), Vector2(-_facing * 8.0, 0.0))
	_set_tint(Color.WHITE)
	var band := sweep_high_top - sweep_high_bottom
	_enable_attack(Vector2(sweep_reach, band), Vector2(_sweep_dir * (BODY_HALF_WIDTH + sweep_reach * 0.5), BODY_HALF_HEIGHT - (sweep_high_bottom + sweep_high_top) * 0.5), sweep_box_color)
	_sfx("boss_sweep")

func _tick_sweep_high(delta: float) -> void:
	_ground_tick(delta)
	_tick_attack_hit(sweep_damage, sweep_knockback, sweep_lift * 0.5, _sweep_dir)
	_show_sweep_chain(clampf(_state_timer / maxf(sweep_active_time, 0.01), 0.0, 1.0), false, true)
	_state_timer -= delta
	if _state_timer <= 0.0:
		_finish_attack(sweep_recover_time)

## progress 0..1 sweeps the chain tip out along the lane.
func _show_sweep_chain(progress: float, tell: bool, high: bool) -> void:
	if _chain_visual == null:
		return
	var up := (sweep_high_bottom + sweep_high_top) * 0.5 if high else sweep_low_height * 0.45
	var hand := Vector2(_sweep_dir * (BODY_HALF_WIDTH - 12.0), BODY_HALF_HEIGHT - maxf(up, 60.0))
	var reach := sweep_reach * (0.25 if tell and not high else progress)
	if tell and high:
		reach = sweep_reach
	var tip := Vector2(_sweep_dir * (BODY_HALF_WIDTH + maxf(reach, 30.0)), BODY_HALF_HEIGHT - up)
	_chain_visual.set_color(chain_flash_color if (tell and int(_state_age * 14.0) % 2 == 0) else Color(0.6, 0.56, 0.66, 1.0))
	_chain_visual.set_line(hand, tip, 10.0 if tell else 0.0)

# --- 4. Dark Orbs -------------------------------------------------------------

func _start_orbs() -> void:
	_begin(Attack.ORBS, State.ORB_TELL, orb_tell_time)
	velocity.x = 0.0
	_face_player()
	_orb_total = clampi(orb_count_phase2 if _phase >= 2 else orb_count, 1, _orb_charges.size())
	_orbs_left = _orb_total
	_set_pose(Vector2(0.94, 1.08), Vector2.ZERO)
	_set_tint(magic_tint)
	_show_orb_charges(_orb_total)
	_sfx("boss_tell")

func _tick_orb_tell(delta: float) -> void:
	_ground_tick(delta)
	_face_player()
	var grow := 1.0 - clampf(_state_timer / maxf(orb_tell_time, 0.01), 0.0, 1.0)
	_scale_orb_charges(0.25 + 0.75 * grow)
	_state_timer -= _state_delta(delta)
	if _state_timer <= 0.0:
		_enter_orb_cast()

func _enter_orb_cast() -> void:
	_set_state(State.ORB_CAST, 0.0)
	_scale_orb_charges(1.0)
	_set_tint(Color.WHITE)

func _tick_orb_cast(delta: float) -> void:
	_ground_tick(delta)
	_face_player()
	_state_timer -= _state_delta(delta)
	if _state_timer > 0.0:
		return
	if _orbs_left > 0:
		_release_orb(_orb_total - _orbs_left)
		_orbs_left -= 1
		_state_timer = orb_interval
	else:
		_hide_orb_charges()
		_finish_attack(orb_recover_time)

func _orb_slot(index: int, total: int) -> Vector2:
	var x := (float(index) - float(total - 1) * 0.5) * 58.0
	var y := -BODY_HALF_HEIGHT - 48.0 - (22.0 if index % 2 == 1 else 0.0)
	return Vector2(x, y)

func _build_orb_charges() -> void:
	_orb_charge_root = Node2D.new()
	_orb_charge_root.name = "OrbCharges"
	_orb_charge_root.z_index = 3
	add_child(_orb_charge_root)
	for i in 5:
		var charge := Polygon2D.new()
		charge.polygon = EnemyProjectile._circle_points(orb_size * 0.5, 16)
		charge.color = orb_color
		charge.visible = false
		_orb_charge_root.add_child(charge)
		_orb_charges.append(charge)

func _show_orb_charges(total: int) -> void:
	for i in _orb_charges.size():
		var charge := _orb_charges[i]
		charge.visible = i < total
		if i < total:
			charge.position = _orb_slot(i, total)
			charge.scale = Vector2(0.25, 0.25)

func _scale_orb_charges(amount: float) -> void:
	for charge in _orb_charges:
		if charge.visible:
			charge.scale = Vector2(amount, amount)

func _hide_orb_charges() -> void:
	for charge in _orb_charges:
		charge.visible = false

func _release_orb(index: int) -> EnemyProjectile:
	if index >= 0 and index < _orb_charges.size():
		_orb_charges[index].visible = false
	var from := global_position + _orb_slot(index, _orb_total)
	_sfx("boss_orb")
	return _spawn_orb(from)

func _spawn_orb(from: Vector2) -> EnemyProjectile:
	var parent := _vfx_parent()
	if parent == null:
		return null
	var orb := EnemyProjectile.new()
	orb.speed = orb_speed_phase2 if _phase >= 2 else orb_speed
	orb.damage = orb_damage
	orb.lifetime = orb_lifetime
	orb.color = orb_color
	orb.size = Vector2(orb_size, orb_size)
	orb.deflectable = true
	orb.deflected_damage = orb_deflected_damage
	orb.homing_turn_rate = orb_turn_rate
	orb.homing_time = orb_homing_time
	orb.round_visual = true
	orb.deflect_target = self
	var aim := Vector2(_facing, 0.4)
	if _valid_player():
		aim = _player.global_position - from
	orb.direction = aim
	parent.add_child(orb)
	orb.global_position = from
	orb.reset_physics_interpolation()
	_track(orb)
	return orb

# --- 5. Shadow Pillars --------------------------------------------------------

func _start_pillars() -> void:
	_begin(Attack.PILLARS, State.PILLAR_TELL, pillar_tell_time)
	velocity.x = 0.0
	_face_player()
	_pillars_left = maxi(pillar_count_phase2 if _phase >= 2 else pillar_count, 1)
	_crouch_pose(Vector2(1.12, 0.8))
	_set_tint(magic_tint)
	_sfx("boss_tell")

func _tick_pillar_tell(delta: float) -> void:
	_ground_tick(delta)
	_state_timer -= _state_delta(delta)
	if _state_timer <= 0.0:
		_set_state(State.PILLAR_CAST, 0.0)

func _tick_pillar_cast(delta: float) -> void:
	_ground_tick(delta)
	_state_timer -= _state_delta(delta)
	if _state_timer > 0.0:
		return
	if _pillars_left > 0:
		_spawn_pillar()
		_pillars_left -= 1
		_state_timer = pillar_interval
	else:
		_finish_attack(pillar_recover_time)

func _spawn_pillar() -> GuardianPillar:
	var parent := _vfx_parent()
	if parent == null:
		return null
	var bounds := _arena_bounds()
	var pillar := GuardianPillar.new()
	pillar.track_time = pillar_track_time
	pillar.fuse_time = pillar_fuse_time_phase2 if _phase >= 2 else pillar_fuse_time
	pillar.active_time = pillar_active_time
	pillar.width = pillar_width
	pillar.height = pillar_height
	if _player_is_high():
		# No hiding up a wall: the pillar grows to reach.
		var reach := _floor_y - _player.global_position.y + 190.0
		pillar.height = clampf(reach, pillar_height, _ceiling_height_at(_player.global_position.x) - 12.0)
	pillar.damage = pillar_damage
	pillar.min_x = bounds.x + pillar_width * 0.5
	pillar.max_x = bounds.y - pillar_width * 0.5
	pillar.mark_color = orb_color
	parent.add_child(pillar)
	var px := _player.global_position.x if _valid_player() else global_position.x + _facing * 200.0
	pillar.global_position = Vector2(clampf(px, pillar.min_x, pillar.max_x), _floor_y)
	pillar.reset_physics_interpolation()
	_track(pillar)
	return pillar

# --- 6. Falling Chains (phase 2) ----------------------------------------------

func _start_rain() -> void:
	_begin(Attack.RAIN, State.RAIN_TELL, rain_tell_time)
	velocity.x = 0.0
	_face_player()
	_rain_wave = 0
	_show_arms(true)
	_set_pose(Vector2(0.94, 1.1), Vector2.ZERO)
	_set_tint(telegraph_tint)
	_sfx("boss_tell")

func _tick_rain_tell(delta: float) -> void:
	_ground_tick(delta)
	_state_timer -= _state_delta(delta)
	if _state_timer <= 0.0:
		_set_state(State.RAIN_CAST, 0.0)
		_set_tint(Color.WHITE)
		_sfx("boss_chain")

func _tick_rain_cast(delta: float) -> void:
	_ground_tick(delta)
	_state_timer -= _state_delta(delta)
	if _state_timer > 0.0:
		return
	if _rain_wave < rain_waves:
		_spawn_rain_wave(_rain_wave)
		_rain_wave += 1
		_state_timer = rain_wave_gap
	else:
		_show_arms(false)
		_finish_attack(rain_recover_time)

## Columns sit on a fixed grid across the arena; odd waves are shifted by half a
## step so they land in the gaps the previous wave left open.
func _spawn_rain_wave(wave: int) -> Array[GuardianChainDrop]:
	var drops: Array[GuardianChainDrop] = []
	var parent := _vfx_parent()
	if parent == null:
		return drops
	var bounds := _arena_bounds()
	var center := _player.global_position.x if _valid_player() else global_position.x
	var left := maxf(center - rain_span * 0.5, bounds.x + rain_width)
	var right := minf(center + rain_span * 0.5, bounds.y - rain_width)
	var shift := rain_spacing * 0.5 if wave % 2 == 1 else 0.0
	var x := bounds.x + shift + ceilf((left - bounds.x - shift) / rain_spacing) * rain_spacing
	var height := _ceiling_height_at(center)
	var first := true
	while x <= right:
		var drop := GuardianChainDrop.new()
		drop.warn_time = rain_warn_time
		drop.fall_speed = rain_fall_speed
		drop.width = rain_width
		drop.damage = rain_damage
		drop.drop_height = height
		drop.warn_color = Color(warn_color.r, warn_color.g, warn_color.b, 1.0)
		drop.play_sound = first
		first = false
		parent.add_child(drop)
		drop.global_position = Vector2(x, _floor_y)
		drop.reset_physics_interpolation()
		_track(drop)
		drops.append(drop)
		x += rain_spacing
	return drops

func _ceiling_height_at(x: float) -> float:
	var space := get_world_2d().direct_space_state
	if space == null:
		return rain_fallback_height
	var from := Vector2(x, _floor_y - 120.0)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, -2400.0), 1)
	query.exclude = [get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return rain_fallback_height
	var hit_pos: Vector2 = hit["position"]
	return clampf(_floor_y - hit_pos.y, 200.0, 2400.0)

# --- Surge (locked beat) ------------------------------------------------------

func _begin_surge() -> void:
	_surged = true
	_surge_hit_applied = false
	_queue.clear()
	_chain_active = false
	_exhaust_after = false
	_current_attack = Attack.NONE
	_set_state(State.SURGE, surge_snap_time)
	_surge_stage = 0
	_surge_anim = 0.0
	_surge_leap_timer = 0.0
	velocity.x = 0.0
	_cancel_attack()
	_clear_chain()
	# Nothing cast earlier may land after the surge leaves the player at 1 HP.
	_clear_hazards()
	_hide_orb_charges()
	_face_player()
	_face_visual()
	_target_pose_scale = Vector2(0.96, 1.06)
	_target_pose_offset = Vector2.ZERO
	_set_pose(_target_pose_scale, _target_pose_offset)
	_show_arms(true)
	_set_tint(surge_tint)
	if _surge_aura != null:
		_surge_aura.visible = true
		_surge_aura.color = surge_aura_color
	if _pacing != null:
		_pacing.reset()
	VfxHelper.hit_spark(_vfx_parent(), global_position, surge_tint, true)
	AudioManager.play_sfx("boss_surge")
	surge_started.emit()

func _tick_surge(delta: float) -> void:
	_apply_gravity(delta)
	_surge_anim += delta
	if _surge_aura != null:
		var aura_pulse := 0.5 + 0.5 * sin(_surge_anim * 26.0)
		_surge_aura.color = Color(surge_aura_color.r, surge_aura_color.g, surge_aura_color.b, surge_aura_color.a * (0.65 + 0.35 * aura_pulse))
	if _surge_stage == 0:
		velocity.x = 0.0
		move_and_slide()
		_face_player()
		var t := 1.0 - clampf(_state_timer / maxf(surge_snap_time, 0.01), 0.0, 1.0)
		_target_pose_scale = Vector2(0.96, 1.06).lerp(Vector2(0.88, 1.14), smoothstep(0.0, 1.0, t))
		_target_pose_offset = Vector2.ZERO
		_state_timer -= delta
		if _state_timer <= 0.0:
			_surge_stage = 1
			_surge_hit_applied = true
			_activate_darkness()
			_apply_surge_hit()
			_start_surge_leap()
	elif _surge_stage == 1:
		_surge_leap_timer += delta
		move_and_slide()
		_face_player()
		_target_pose_scale = Vector2(0.94, 1.08)
		_target_pose_offset = Vector2.ZERO
		if (_surge_leap_timer > 0.1 and is_on_floor()) or _surge_leap_timer > AIR_WATCHDOG:
			velocity.x = 0.0
			_surge_stage = 2
			_state_timer = surge_wait_time
			_floor_y = global_position.y + BODY_HALF_HEIGHT
			_target_pose_scale = Vector2.ONE
			_target_pose_offset = Vector2.ZERO
			VfxHelper.dust_puff(_vfx_parent(), _feet_pos(), 0.0, 1.5)
	else:
		velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
		move_and_slide()
		_face_player()
		_target_pose_scale = Vector2.ONE
		_target_pose_offset = Vector2.ZERO
		_state_timer -= delta
		if _state_timer <= 0.0:
			_end_surge()

func _end_surge() -> void:
	_cancel_attack()
	velocity.x = 0.0
	_surge_stage = 0
	_surge_hit_applied = false
	_show_arms(false)
	if _surge_aura != null:
		_surge_aura.visible = false
	if _phase < 2:
		_phase = 2
		phase_changed.emit(2)
	if _pacing != null:
		_pacing.reset()
	VfxHelper.hit_spark(_vfx_parent(), global_position, Color(0.85, 0.8, 0.95, 1.0), false)
	_start_recover(surge_recover_time)

func _show_arms(raised: bool) -> void:
	if _arm_left != null:
		_arm_left.visible = raised
	if _arm_right != null:
		_arm_right.visible = raised

func _start_surge_leap() -> void:
	_surge_leap_timer = 0.0
	var target_x := _far_side_x()
	var dx := target_x - global_position.x
	var lift := maxf(surge_leap_lift, 200.0)
	var air_time := maxf(2.0 * lift / maxf(gravity, 1.0), 0.2)
	velocity = Vector2(dx / air_time, -lift)
	VfxHelper.dust_puff(_vfx_parent(), _feet_pos(), signf(dx) if not is_zero_approx(dx) else 1.0, 1.8)
	VfxHelper.hit_spark(_vfx_parent(), global_position, surge_tint, true)

func _arena_bounds() -> Vector2:
	var parent := get_parent()
	if parent != null:
		var left: Variant = parent.get("limit_left")
		var right: Variant = parent.get("limit_right")
		if left != null and right != null and float(right) > float(left):
			return Vector2(float(left), float(right))
	return Vector2(global_position.x - 600.0, global_position.x + 600.0)

func _clamp_to_arena(x: float) -> float:
	var bounds := _arena_bounds()
	var margin := minf(arena_margin, (bounds.y - bounds.x) * 0.25)
	return clampf(x, bounds.x + margin, bounds.y - margin)

func _far_side_x() -> float:
	var bounds := _arena_bounds()
	var margin := minf(surge_arena_margin, (bounds.y - bounds.x) * 0.25)
	var left_x := bounds.x + margin
	var right_x := bounds.y - margin
	var player_x := global_position.x
	if _valid_player():
		player_x = _player.global_position.x
	var mid := (left_x + right_x) * 0.5
	return right_x if player_x <= mid else left_x

func _activate_darkness() -> void:
	_dark_active = true
	if _surge_overlay != null:
		_surge_overlay.visible = true
	if _dark_material != null:
		_dark_material.set_shader_parameter("darkness", surge_darkness)
		_dark_material.set_shader_parameter("light_radius", surge_light_radius)

func _clear_darkness() -> void:
	_dark_active = false
	if _surge_overlay != null:
		_surge_overlay.visible = false
	if _warnings != null:
		_warnings.call("set_boxes", [])

func _update_darkness() -> void:
	if not _dark_active:
		return
	if _surge_overlay != null:
		_surge_overlay.visible = true
	var p := get_tree().get_first_node_in_group("player") as Player
	if p != null and _dark_material != null:
		# Canvas units, so the light stays on the player at any window size.
		var canvas_pos: Vector2 = get_viewport().get_canvas_transform() * p.global_position
		_dark_material.set_shader_parameter("light_center", canvas_pos)
		_dark_material.set_shader_parameter("light_radius", surge_light_radius)
		if _darkness != null:
			_dark_material.set_shader_parameter("rect_size", _darkness.size)
	_update_warning_boxes()

# --- Tells and warnings -------------------------------------------------------

func _box(rect: Rect2, color: Color) -> Dictionary:
	return {"rect": rect.abs(), "color": color}

## A lane starting at the Guardian's front edge and running `length` pixels the way
## it faces, covering bottom..top pixels above the floor.
func _lane_rect(dir: float, length: float, bottom: float, top: float) -> Rect2:
	var x0 := global_position.x + dir * BODY_HALF_WIDTH
	return Rect2(Vector2(x0, _floor_y - top), Vector2(dir * length, top - bottom)).abs()

func _state_tell_boxes() -> Array:
	var boxes: Array = []
	var magic := Color(orb_color.r, orb_color.g, orb_color.b, 0.3)
	match _state:
		State.LUNGE_TELL:
			var half := lunge_chain_thickness * 0.5
			boxes.append(_box(_lane_rect(_lunge_dir, _chain_max, lunge_chain_height - half, lunge_chain_height + half), warn_color))
		State.LUNGE_TAUT:
			var path := (_pull_target_x - global_position.x) * _lunge_dir + lunge_reach + lunge_box_size.x * 0.5 - BODY_HALF_WIDTH
			if path > 8.0:
				boxes.append(_box(_lane_rect(_lunge_dir, path, 0.0, BODY_HALF_HEIGHT + lunge_box_size.y * 0.5 + 8.0), warn_color))
		State.SLAM_TELL, State.SLAM_LEAP:
			boxes.append(_box(Rect2(_slam_target_x - slam_width * 0.5, _floor_y - slam_height, slam_width, slam_height), warn_color))
		State.SWEEP_TELL:
			boxes.append(_box(_lane_rect(_sweep_dir, sweep_reach, 0.0, sweep_low_height), warn_color))
		State.SWEEP_HIGH_TELL:
			boxes.append(_box(_lane_rect(_sweep_dir, sweep_reach, sweep_high_bottom, sweep_high_top), warn_color))
		State.VAULT:
			boxes.append(_box(Rect2(_vault_target_x - BODY_HALF_WIDTH - 16.0, _floor_y - 44.0, BODY_HALF_WIDTH * 2.0 + 32.0, 44.0), Color(warn_color.r, warn_color.g, warn_color.b, warn_color.a * 0.7)))
		State.PILLAR_TELL, State.RAIN_TELL:
			# A ring of power at its feet shows a spell is being cast.
			boxes.append(_box(Rect2(global_position.x - BODY_HALF_WIDTH - 30.0, _floor_y - 14.0, BODY_HALF_WIDTH * 2.0 + 60.0, 14.0), magic if _state == State.PILLAR_TELL else warn_color))
	return boxes

func _update_tells() -> void:
	_own_tells = _state_tell_boxes()
	if _tells != null:
		_tells.set_boxes(_own_tells)

func _update_warning_boxes() -> void:
	if _warnings == null:
		return
	var boxes: Array = _own_tells.duplicate()
	if _attack_visual != null and _attack_visual.visible:
		boxes.append(_world_attack_box())
	for node in get_tree().get_nodes_in_group("boss_hazards"):
		if is_instance_valid(node) and node.has_method("get_warning_boxes"):
			boxes.append_array(node.call("get_warning_boxes"))
	for node in get_tree().get_nodes_in_group("enemy_projectiles"):
		var proj := node as EnemyProjectile
		if proj != null and is_instance_valid(proj):
			boxes.append({"rect": Rect2(proj.global_position - proj.size * 0.5, proj.size), "color": Color(proj.color.r, proj.color.g, proj.color.b, 0.85)})
	# In the dark the Guardian's visor and gathering orbs still glow, so it can be found.
	if _state != State.DEAD and _state != State.DORMANT:
		boxes.append({"rect": Rect2(global_position + Vector2(-30.0, -BODY_HALF_HEIGHT + 9.0), Vector2(60.0, 22.0)), "color": visor_glow_color, "outline": false})
		for charge in _orb_charges:
			if charge.visible:
				var r := orb_size * 0.5 * charge.scale.x
				boxes.append({"rect": Rect2(global_position + charge.position - Vector2(r, r), Vector2(r, r) * 2.0), "color": Color(orb_color.r, orb_color.g, orb_color.b, 0.85), "outline": false})
	_warnings.call("set_boxes", boxes)

func _world_attack_box() -> Dictionary:
	var rect_shape := _attack_shape.shape as RectangleShape2D
	var size := rect_shape.size if rect_shape != null else lunge_box_size
	var center := _attack_hitbox.to_global(_attack_shape.position)
	return {"rect": Rect2(center - size * 0.5, size), "color": Color(1.0, 0.42, 0.2, 0.45)}

# --- Contact damage -----------------------------------------------------------

func _tick_contact_grace(delta: float) -> void:
	if _valid_player() and _player.is_dodge_active():
		_contact_grace = contact_roll_grace
	else:
		_contact_grace = maxf(_contact_grace - delta, 0.0)

func _tick_boss_contact_damage() -> void:
	# Body contact respects roll i-frames (plus a short grace) so a roll can pass through.
	if _dead or contact_damage <= 0 or _contact_hitbox == null or not _contact_hitbox.monitoring:
		return
	if _contact_grace > 0.0:
		return
	for body in _contact_hitbox.get_overlapping_bodies():
		if not body.has_method("take_damage") or not body.has_method("is_alive"):
			continue
		if not body.call("is_alive"):
			continue
		var dir := signf(body.global_position.x - global_position.x)
		if is_zero_approx(dir):
			dir = 1.0
		if body.call("take_damage", contact_damage, Vector2(dir * contact_knockback, contact_lift)):
			break

# --- Phase logic --------------------------------------------------------------

func _update_phase_after_damage() -> void:
	if _dead:
		return
	if _state != State.AWAKENING and _phase < 2 and hp <= phase2_hp:
		_enter_phase_two()
	if _surged or hp > surge_trigger_hp:
		return
	if not _surge_enabled():
		_surged = true
		if _phase < 2:
			_phase = 2
			phase_changed.emit(2)
		return
	if _state == State.AWAKENING:
		_surge_pending = true
		return
	if _state != State.SURGE:
		_begin_surge()

## Phase 2 begins: a visible jolt, and falling chains open it.
func _enter_phase_two() -> void:
	_phase = 2
	_phase2_opener = true
	phase_changed.emit(2)
	_sfx("boss_wake")
	AudioManager.play_music(music_phase2)
	_shake_player(0.3)
	VfxHelper.hit_spark(_vfx_parent(), global_position + Vector2(0.0, -40.0), chain_flash_color, true)

# --- Shared helpers -----------------------------------------------------------

func _slump_scale() -> Vector2:
	return Vector2(1.08, 0.6)

func _surge_enabled() -> bool:
	return _pacing == null or _pacing.surge_enabled

func _is_suppressed() -> bool:
	return _state != State.DORMANT and _state != State.DEAD and _state != State.AWAKENING and _state != State.SURGE

func _is_tell_state() -> bool:
	return _state == State.LUNGE_TELL or _state == State.LUNGE_TAUT or _state == State.SLAM_TELL \
		or _state == State.SWEEP_TELL or _state == State.SWEEP_HIGH_TELL or _state == State.ORB_TELL \
		or _state == State.PILLAR_TELL or _state == State.RAIN_TELL or (_state == State.VAULT and not _vault_launched)

## True while the player is weak enough that the Guardian falters.
func _is_faltering() -> bool:
	return falter_tell_scale < 1.0 and _valid_player() and _player.hp <= falter_player_hp

func _state_delta(delta: float) -> float:
	var suppressed := _is_suppressed()
	var surging := _state == State.SURGE
	var d := delta
	if _pacing != null:
		d = _pacing.state_delta(delta, suppressed, surging)
	elif suppressed and not surging:
		d = delta * 0.55
	if _phase >= 2 and suppressed and not surging:
		d *= phase2_tempo_multiplier
	if _is_tell_state() and _is_faltering():
		d *= falter_tell_scale
	return d

func _set_pose(pose_scale: Vector2, pose_offset: Vector2) -> void:
	_target_pose_scale = pose_scale
	_target_pose_offset = pose_offset
	if _visual != null:
		_visual.set_pose(pose_scale, pose_offset)

func _update_visual_motion(delta: float, suppressed: bool, surging: bool) -> void:
	if _visual == null:
		return
	if _pacing != null and not _pacing.consume_visual_tick(delta, suppressed, surging):
		return
	var pose_scale := _target_pose_scale
	var pose_offset := _target_pose_offset
	if suppressed and not surging:
		_visual_frame += 1
		var step := 1.0 / maxf(_pacing.visual_fps_step if _pacing != null else 6.0, 1.0)
		var flicker := sin(float(_visual_frame) * 2.3) * 0.02
		pose_scale = Vector2(pose_scale.x - flicker, pose_scale.y + flicker * 1.4)
		if _pacing != null:
			var tremor := _pacing.tremor_offset(step, suppressed, surging)
			if _is_tell_state() and _is_faltering():
				tremor *= 1.6
			pose_offset += tremor
	_visual.set_pose(pose_scale, pose_offset)
	_update_chain_visual(_state != State.DORMANT and _state != State.DEAD, surging)

func _update_chain_visual(active: bool, surging: bool) -> void:
	if _chains == null:
		return
	_chains.visible = active
	if not active:
		return
	var flash_on := (int(_surge_anim * 28.0) % 2 == 0) if surging else (_visual_frame % 2 == 0)
	_chains.set_color(chain_flash_color if flash_on else chain_dim_color)

## The bindings wrapped around the body, in the Visual node's local space.
func _binding_strands() -> Array[PackedVector2Array]:
	var strands: Array[PackedVector2Array] = []
	strands.append(PackedVector2Array([Vector2(-96.0, -92.0), Vector2(-30.0, -74.0), Vector2(40.0, -96.0), Vector2(98.0, -78.0)]))
	strands.append(PackedVector2Array([Vector2(-98.0, -20.0), Vector2(-20.0, -40.0), Vector2(50.0, -14.0), Vector2(98.0, -34.0)]))
	strands.append(PackedVector2Array([Vector2(-94.0, 48.0), Vector2(-10.0, 30.0), Vector2(60.0, 54.0), Vector2(96.0, 40.0)]))
	strands.append(PackedVector2Array([Vector2(-70.0, -128.0), Vector2(-44.0, -40.0), Vector2(-72.0, 40.0), Vector2(-50.0, 122.0)]))
	strands.append(PackedVector2Array([Vector2(66.0, -128.0), Vector2(40.0, -46.0), Vector2(70.0, 36.0), Vector2(48.0, 122.0)]))
	return strands

func _apply_surge_hit() -> void:
	if not _valid_player():
		return
	if _player.has_method("apply_surge"):
		_player.call("apply_surge", Vector2(_facing * surge_knockback, surge_lift), surge_invuln_time)

func _valid_player() -> bool:
	return _player != null and is_instance_valid(_player) and _player.is_alive()

func _dir_to_player() -> float:
	if _valid_player():
		var dx := _player.global_position.x - global_position.x
		if absf(dx) >= 1.0:
			return signf(dx)
	return _facing

func _face_player() -> void:
	if not _valid_player():
		return
	_face_point(_player.global_position.x - global_position.x)

func _face_point(dx: float) -> void:
	if absf(dx) < 1.0:
		return
	var new_facing := signf(dx)
	if not is_equal_approx(new_facing, _facing):
		_facing = new_facing
		_face_visual()

func _face_visual() -> void:
	if _visual != null:
		_visual.set_facing(_facing)

func _feet_pos() -> Vector2:
	return global_position + Vector2(0.0, BODY_HALF_HEIGHT)

func _enable_attack(box_size: Vector2, offset: Vector2, color: Color) -> void:
	var rect := _attack_shape.shape as RectangleShape2D
	if rect != null:
		rect.size = box_size
	_attack_shape.position = offset
	_attack_visual.position = offset
	_attack_rect.size = box_size
	_attack_rect.position = -box_size * 0.5
	_attack_rect.color = color
	_attack_visual.visible = true
	_attack_shape.set_deferred("disabled", false)
	_attack_hitbox.set_deferred("monitoring", true)

func _cancel_attack() -> void:
	_hit_bodies.clear()
	if _attack_shape != null:
		_attack_shape.set_deferred("disabled", true)
	if _attack_hitbox != null:
		_attack_hitbox.set_deferred("monitoring", false)
	if _attack_visual != null:
		_attack_visual.visible = false

## dir is the knockback direction; 0 pushes the player away from the Guardian's centre.
## A swing can touch a body once: a roll through it is safe for the whole swing.
func _tick_attack_hit(damage: int, knockback: float, lift: float, dir: float) -> void:
	if _attack_hitbox == null or not _attack_hitbox.monitoring:
		return
	for body in _attack_hitbox.get_overlapping_bodies():
		if body == null or not is_instance_valid(body) or body in _hit_bodies:
			continue
		var node2d := body as Node2D
		if node2d == null or not node2d.is_in_group("player") or not node2d.has_method("take_damage"):
			continue
		_hit_bodies.append(node2d)
		var push := dir
		if is_zero_approx(push):
			push = signf(node2d.global_position.x - global_position.x)
			if is_zero_approx(push):
				push = _facing
		node2d.call("take_damage", damage, Vector2(push * knockback, lift))

func _player_near(world_point: Vector2, radius: float) -> bool:
	if not _valid_player():
		return false
	return _player.global_position.distance_to(world_point) <= radius

func _shake_player(amount: float) -> void:
	var p := get_tree().get_first_node_in_group("player")
	if p == null or not is_instance_valid(p):
		return
	var cam := p.get_node_or_null("Camera2D") as CameraFeedback
	if cam != null:
		cam.add_trauma(amount)

# --- Title and camera ---------------------------------------------------------

func _tick_title(delta: float) -> void:
	if _title_bar == null or not _title_bar.visible or title_hold_time <= 0.0:
		return
	_title_age += delta
	if _title_age <= title_hold_time:
		return
	var fade := clampf((_title_age - title_hold_time) / 1.2, 0.0, 1.0)
	if _title_root != null:
		_title_root.modulate.a = 1.0 - fade
	if fade >= 1.0:
		_title_bar.visible = false

func _fight_active() -> bool:
	return not _dead and _state != State.DORMANT and _state != State.DEAD

func _update_camera_lean(delta: float) -> void:
	if not camera_lean_enabled:
		return
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p == null or not is_instance_valid(p):
		return
	var cam := p.get_node_or_null("Camera2D") as Camera2D
	if cam == null:
		return
	var want := 0.0
	if _fight_active():
		want = clampf((global_position.x - p.global_position.x) * 0.5, -camera_lean_max, camera_lean_max)
	_lean = lerpf(_lean, want, clampf(camera_lean_speed * delta, 0.0, 1.0))
	if is_zero_approx(want) and absf(_lean) < 0.5:
		_lean = 0.0
	cam.position.x = _lean
	_lean_camera = cam

func _unlock_exit_door() -> void:
	if exit_door_path.is_empty():
		return
	var door := get_node_or_null(exit_door_path)
	if door == null or not door.has_method("set_locked"):
		return
	door.call("set_locked", false)
	if door is Node2D:
		VfxHelper.hit_spark(_vfx_parent(), (door as Node2D).global_position, Color(1.0, 0.85, 0.45, 1.0), true)
