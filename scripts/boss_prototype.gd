class_name BossPrototype
extends EnemyBase

## The Guardian - mechanics-only boss prototype.
## Slumped and silent until the player approaches. Its local state clock runs
## slowed and stepped at ~6 fps with strong tremor and flashing chains
## (BossPacing; never Engine.time_scale). Phase 2 starts at 30 HP with faster
## combos; at 21 HP it surges once per attempt into an arena-wide, undodgeable
## dark-power strike that leaves the player at 1 HP without killing.

enum State {
	DORMANT,
	AWAKENING,
	IDLE,
	LUNGE_TELEGRAPH,
	LUNGE,
	SLAM_TELEGRAPH,
	SLAM,
	HOP,
	SHOCKWAVE_TELEGRAPH,
	SHOCKWAVE,
	SURGE,
	RECOVER,
	EXHAUSTED,
	DEAD,
}

enum RecoverNext { IDLE, LUNGE_TELEGRAPH, SHOCKWAVE_TELEGRAPH, EXHAUSTED }

const BODY_HALF_HEIGHT := 129.0

@export_group("Arena / Wake")
@export var start_facing := -1.0
@export var wake_range := 520.0
@export var wake_height := 320.0
@export var wake_time := 0.85

@export_group("Phase 1 - Suppressed")
@export var lunge_telegraph_time := 0.55
@export var lunge_active_time := 0.24
@export var lunge_speed := 540.0
@export var lunge_damage := 2
@export var lunge_knockback := 620.0
@export var lunge_lift := -300.0
@export var lunge_reach := 120.0
@export var slam_telegraph_time := 0.7
@export var slam_active_time := 0.2
@export var slam_damage := 2
@export var slam_knockback := 700.0
@export var slam_lift := -360.0
@export var slam_width := 200.0
@export var slam_height := 116.0
@export var slam_reach := 116.0
@export var hop_speed := 330.0
@export var hop_lift := -540.0
@export var attack_cooldown := 0.45
@export var recover_time := 0.75
@export var slam_range := 170.0
@export var lunge_range := 380.0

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
@export var shockwave_telegraph_time := 0.45
@export var shockwave_cast_time := 0.18
@export var shockwave_speed := 420.0
@export var shockwave_damage := 1
@export var shockwave_lifetime := 2.6
@export var shockwave_size := Vector2(36, 40)
@export var shockwave_knockback := 480.0
@export var shockwave_lift := -260.0
@export var shockwave_color := Color(1.0, 0.46, 0.24, 1.0)
@export var combo_followup_time := 0.16
@export var exhaust_time := 1.6
@export var exhausted_damage_bonus := 1

@export_group("Visuals & UI")
@export var show_title_bar := true
@export var exit_door_path: NodePath
@export var dormant_tint := Color(0.55, 0.57, 0.64, 1.0)
@export var telegraph_tint := Color(1.0, 0.44, 0.24, 1.0)
@export var surge_tint := Color(1.0, 0.96, 0.86, 1.0)
@export var exhaust_tint := Color(0.56, 0.72, 0.96, 1.0)
@export var lunge_box_size := Vector2(150, 176)
@export var lunge_box_color := Color(1.0, 0.52, 0.3, 0.65)
@export var slam_box_color := Color(1.0, 0.4, 0.2, 0.65)

signal phase_changed(phase: int)
signal surge_started
signal defeated

@onready var _pacing: BossPacing = get_node_or_null("Pacing") as BossPacing
@onready var _title_bar: CanvasLayer = get_node_or_null("TitleBar") as CanvasLayer
@onready var _attack_hitbox: Area2D = $AttackHitbox
@onready var _attack_shape: CollisionShape2D = $AttackHitbox/CollisionShape2D
@onready var _attack_visual: Node2D = $AttackHitbox/Visual
@onready var _attack_rect: ColorRect = $AttackHitbox/Visual/ColorRect
@onready var _surge_aura: ColorRect = get_node_or_null("SurgeAura") as ColorRect
@onready var _chains: Node2D = get_node_or_null("Visual/Chains") as Node2D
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
var _chain_rects: Array[ColorRect] = []
var _state_timer := 0.0
var _think_timer := 0.0
var _facing := -1.0
var _last_attack := 0
var _hit_bodies: Array[Node2D] = []
var _combo_step := -1
var _recover_next := RecoverNext.IDLE
var _surge_stage := 0
var _surge_anim := 0.0
var _surge_leap_timer := 0.0
var _dark_active := false
var _dark_material: ShaderMaterial
var _wake_t := 0.0
var _visual_frame := 0
var _player: Player

var _target_pose_scale := Vector2.ONE
var _target_pose_offset := Vector2.ZERO

func _ready() -> void:
	super._ready()
	_facing = signf(start_facing) if not is_zero_approx(start_facing) else -1.0
	if _attack_shape.shape != null:
		_attack_shape.shape = _attack_shape.shape.duplicate()
	if _chains != null:
		for child in _chains.get_children():
			if child is ColorRect:
				_chain_rects.append(child as ColorRect)
	if _darkness != null:
		_dark_material = _darkness.material as ShaderMaterial
	_enter_dormant()

func _physics_process(delta: float) -> void:
	if _dead:
		_tick_respawn(delta)
		return
	_tick_flash(delta)
	_player = get_tree().get_first_node_in_group("player") as Player
	if _state != State.SURGE:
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
		State.LUNGE_TELEGRAPH:
			_tick_lunge_telegraph(delta)
		State.LUNGE:
			_tick_lunge(delta)
		State.SLAM_TELEGRAPH:
			_tick_slam_telegraph(delta)
		State.SLAM:
			_tick_slam(delta)
		State.HOP:
			_tick_hop(delta)
		State.SHOCKWAVE_TELEGRAPH:
			_tick_shockwave_telegraph(delta)
		State.SHOCKWAVE:
			_tick_shockwave(delta)
		State.SURGE:
			_tick_surge(delta)
		State.RECOVER:
			_tick_recover(delta)
		State.EXHAUSTED:
			_tick_exhausted(delta)
		State.DEAD:
			pass
	_update_visual_motion(delta, suppressed, surging)
	_update_darkness()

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
	_combo_step = -1
	_surge_stage = 0
	_cancel_attack()
	_clear_darkness()
	_show_surge_arms(false)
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
	_shake_player(0.8)
	GameState.set_channel("boss_defeated", true, true)
	_unlock_exit_door()
	defeated.emit()

func _respawn() -> void:
	super._respawn()
	_enter_dormant()

# --- State entries ------------------------------------------------------------

func _enter_dormant() -> void:
	_state = State.DORMANT
	_phase = 0
	_surged = false
	_surge_pending = false
	_surge_hit_applied = false
	_surge_stage = 0
	_surge_anim = 0.0
	_combo_step = -1
	_last_attack = 0
	_state_timer = 0.0
	_think_timer = 0.0
	velocity.x = 0.0
	_cancel_attack()
	_clear_darkness()
	_show_surge_arms(false)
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
	if _visual != null:
		_visual.set_tint(dormant_tint)

func _awaken() -> void:
	if _state != State.DORMANT:
		return
	_state = State.AWAKENING
	_wake_t = 0.0
	_state_timer = wake_time
	velocity.x = 0.0
	_phase = 0
	if _title_bar != null:
		_title_bar.visible = show_title_bar
	VfxHelper.dust_puff(_vfx_parent(), _feet_pos(), 0.0, 1.2)

func _enter_idle(cooldown := true) -> void:
	_state = State.IDLE
	_combo_step = -1
	_think_timer = attack_cooldown if cooldown else 0.0
	_recover_next = RecoverNext.IDLE
	_cancel_attack()
	_set_pose(Vector2.ONE, Vector2.ZERO)
	if _visual != null:
		_visual.set_tint(Color.WHITE)

func _start_hop() -> void:
	_state = State.HOP
	_combo_step = -1
	_cancel_attack()
	var dir := 1.0
	if _valid_player():
		var dx := _player.global_position.x - global_position.x
		if not is_zero_approx(dx):
			dir = signf(dx)
	_face_point(dir)
	velocity.x = dir * hop_speed
	velocity.y = hop_lift
	_state_timer = 0.0
	_set_pose(Vector2(0.86, 1.14), Vector2.ZERO)
	VfxHelper.dust_puff(_vfx_parent(), _feet_pos(), dir, 1.0)

func _start_lunge() -> void:
	_state = State.LUNGE_TELEGRAPH
	_last_attack = 1
	_state_timer = lunge_telegraph_time
	velocity.x = 0.0
	_cancel_attack()
	_face_player()
	_set_pose(Vector2(0.88, 1.1), Vector2(0.0, -4.0))
	if _visual != null:
		_visual.set_tint(telegraph_tint)

func _start_slam() -> void:
	_state = State.SLAM_TELEGRAPH
	_last_attack = 2
	_state_timer = slam_telegraph_time
	velocity.x = 0.0
	_cancel_attack()
	_face_player()
	_set_pose(Vector2(0.86, 1.15), Vector2(0.0, -8.0))
	if _visual != null:
		_visual.set_tint(telegraph_tint)

func _start_shockwave() -> void:
	_state = State.SHOCKWAVE_TELEGRAPH
	_state_timer = shockwave_telegraph_time
	velocity.x = 0.0
	_cancel_attack()
	_face_player()
	_set_pose(Vector2(0.88, 1.12), Vector2(0.0, -6.0))
	if _visual != null:
		_visual.set_tint(telegraph_tint)

func _start_recover(duration: float, next: RecoverNext) -> void:
	_state = State.RECOVER
	_recover_next = next
	_state_timer = duration
	_cancel_attack()
	_set_pose(Vector2(1.08, 0.88), Vector2(0.0, 8.0))
	if _visual != null:
		_visual.set_tint(Color(0.8, 0.8, 0.86))

func _enter_exhausted() -> void:
	_state = State.EXHAUSTED
	_state_timer = exhaust_time
	_combo_step = -1
	velocity.x = 0.0
	_cancel_attack()
	var slump := _slump_scale()
	_set_pose(slump, Vector2(0.0, BODY_HALF_HEIGHT * (1.0 - slump.y)))
	if _visual != null:
		_visual.set_tint(exhaust_tint)
	VfxHelper.dust_puff(_vfx_parent(), _feet_pos(), 0.0, 1.0)

# --- Per-state ticks ----------------------------------------------------------

func _tick_dormant(delta: float) -> void:
	_apply_gravity(delta)
	velocity.x = 0.0
	move_and_slide()
	if _valid_player():
		var dx := _player.global_position.x - global_position.x
		var dy := _player.global_position.y - global_position.y
		if absf(dx) <= wake_range and absf(dy) <= wake_height:
			_awaken()

func _tick_awakening(delta: float) -> void:
	_apply_gravity(delta)
	velocity.x = 0.0
	move_and_slide()
	_state_timer = maxf(_state_timer - delta, 0.0)
	_wake_t = clampf(1.0 - _state_timer / maxf(wake_time, 0.01), 0.0, 1.0)
	var ease := smoothstep(0.0, 1.0, _wake_t)
	var slump := _slump_scale()
	_target_pose_scale = slump.lerp(Vector2.ONE, ease)
	_target_pose_offset = Vector2(0.0, BODY_HALF_HEIGHT * (1.0 - _target_pose_scale.y))
	if _visual != null:
		_visual.set_tint(dormant_tint.lerp(Color.WHITE, ease))
	if _state_timer <= 0.0:
		if _visual != null:
			_visual.set_tint(Color.WHITE)
		if _phase < 1:
			_phase = 1
			phase_changed.emit(1)
		if _phase < 2 and hp <= phase2_hp:
			_phase = 2
			phase_changed.emit(2)
		if _surge_pending:
			_surge_pending = false
			_begin_surge()
		else:
			_enter_idle()

func _tick_idle(delta: float) -> void:
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	if not _valid_player():
		return
	var dx := _player.global_position.x - global_position.x
	_face_point(dx)
	_think_timer = maxf(_think_timer - _state_delta(delta), 0.0)
	if _think_timer <= 0.0:
		_choose_attack(dx)

func _choose_attack(dx: float) -> void:
	var dist := absf(dx)
	if _phase >= 2:
		if dist <= lunge_range:
			_combo_step = 0
			_start_slam()
		else:
			_start_hop()
		return
	if dist <= slam_range:
		if _last_attack == 2:
			_start_lunge()
		else:
			_start_slam()
	elif dist <= lunge_range:
		_start_lunge()
	else:
		_start_hop()

func _tick_hop(delta: float) -> void:
	_apply_gravity(delta)
	_state_timer += delta
	move_and_slide()
	if _state_timer > 0.08 and is_on_floor():
		velocity.x = 0.0
		VfxHelper.dust_puff(_vfx_parent(), _feet_pos(), 0.0, 1.1)
		_enter_idle()

func _tick_lunge_telegraph(delta: float) -> void:
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	_face_player()
	_state_timer -= _state_delta(delta)
	if _state_timer <= 0.0:
		_enter_lunge_active()

func _enter_lunge_active() -> void:
	_state = State.LUNGE
	_state_timer = lunge_active_time
	_hit_bodies.clear()
	velocity.x = _facing * lunge_speed
	_face_visual()
	_set_pose(Vector2(1.26, 0.86), Vector2.ZERO)
	if _visual != null:
		_visual.set_tint(Color.WHITE)
	_enable_attack(lunge_box_size, Vector2(_facing * lunge_reach, -8.0), lunge_box_color)
	VfxHelper.dust_puff(_vfx_parent(), _feet_pos(), _facing, 1.1)

func _tick_lunge(delta: float) -> void:
	_apply_gravity(delta)
	velocity.x = _facing * lunge_speed
	move_and_slide()
	_tick_attack_hit(lunge_damage, lunge_knockback, lunge_lift, false)
	_state_timer -= _state_delta(delta)
	if _state_timer <= 0.0 or is_on_wall():
		_after_lunge()

func _after_lunge() -> void:
	_cancel_attack()
	velocity.x = 0.0
	if _phase >= 2 and _combo_step == 1:
		_combo_step = 2
		_start_recover(combo_followup_time, RecoverNext.SHOCKWAVE_TELEGRAPH)
	else:
		_start_recover(recover_time, RecoverNext.IDLE)

func _tick_slam_telegraph(delta: float) -> void:
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	_face_player()
	_state_timer -= _state_delta(delta)
	if _state_timer <= 0.0:
		_enter_slam_active()

func _enter_slam_active() -> void:
	_state = State.SLAM
	_state_timer = slam_active_time
	_hit_bodies.clear()
	velocity.x = 0.0
	_set_pose(Vector2(1.14, 0.86), Vector2(0.0, 10.0))
	if _visual != null:
		_visual.set_tint(Color.WHITE)
	var offset := Vector2(_facing * slam_reach, BODY_HALF_HEIGHT - slam_height * 0.5)
	_enable_attack(Vector2(slam_width, slam_height), offset, slam_box_color)
	var slam_world := global_position + offset
	_shake_player(0.35 if _player_near(slam_world, 460.0) else 0.12)
	VfxHelper.dust_puff(_vfx_parent(), _feet_pos() + Vector2(_facing * slam_reach, 0.0), 0.0, 1.4)

func _tick_slam(delta: float) -> void:
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	_tick_attack_hit(slam_damage, slam_knockback, slam_lift, false)
	_state_timer -= _state_delta(delta)
	if _state_timer <= 0.0:
		_after_slam()

func _after_slam() -> void:
	_cancel_attack()
	if _phase >= 2 and _combo_step == 0:
		_combo_step = 1
		_start_recover(combo_followup_time, RecoverNext.LUNGE_TELEGRAPH)
	else:
		_start_recover(recover_time, RecoverNext.IDLE)

func _tick_shockwave_telegraph(delta: float) -> void:
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	_face_player()
	_state_timer -= _state_delta(delta)
	if _state_timer <= 0.0:
		_enter_shockwave_cast()

func _enter_shockwave_cast() -> void:
	_state = State.SHOCKWAVE
	_state_timer = shockwave_cast_time
	velocity.x = 0.0
	_set_pose(Vector2(1.1, 0.9), Vector2(0.0, 6.0))
	if _visual != null:
		_visual.set_tint(Color.WHITE)
	_spawn_shockwave()
	_shake_player(0.25)
	VfxHelper.dust_puff(_vfx_parent(), _feet_pos() + Vector2(_facing * 70.0, 0.0), 0.0, 1.3)

func _tick_shockwave(delta: float) -> void:
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	_state_timer -= _state_delta(delta)
	if _state_timer <= 0.0:
		if _combo_step == 2:
			_enter_exhausted()
		else:
			_start_recover(recover_time, RecoverNext.IDLE)

func _spawn_shockwave() -> EnemyProjectile:
	var parent := _vfx_parent()
	if parent == null:
		return null
	var wave := EnemyProjectile.new()
	wave.speed = shockwave_speed
	wave.damage = shockwave_damage
	wave.lifetime = shockwave_lifetime
	wave.direction = Vector2(_facing, 0.0)
	wave.color = shockwave_color
	wave.size = shockwave_size
	wave.deflectable = false
	wave.knockback = shockwave_knockback
	wave.knockback_lift = shockwave_lift
	parent.add_child(wave)
	wave.global_position = global_position + Vector2(_facing * 70.0, BODY_HALF_HEIGHT - shockwave_size.y * 0.5 - 2.0)
	wave.reset_physics_interpolation()
	return wave

func _tick_recover(delta: float) -> void:
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	_state_timer -= _state_delta(delta)
	if _state_timer > 0.0:
		return
	match _recover_next:
		RecoverNext.LUNGE_TELEGRAPH:
			_start_lunge()
		RecoverNext.SHOCKWAVE_TELEGRAPH:
			_start_shockwave()
		RecoverNext.EXHAUSTED:
			_enter_exhausted()
		_:
			_enter_idle()

func _tick_exhausted(delta: float) -> void:
	_apply_gravity(delta)
	velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
	move_and_slide()
	_state_timer -= delta
	if _state_timer <= 0.0:
		_enter_idle()

func _begin_surge() -> void:
	_surged = true
	_surge_hit_applied = false
	_combo_step = -1
	_state = State.SURGE
	_surge_stage = 0
	_surge_anim = 0.0
	_surge_leap_timer = 0.0
	_state_timer = surge_snap_time
	velocity.x = 0.0
	_cancel_attack()
	_face_player()
	_face_visual()
	_target_pose_scale = Vector2(0.96, 1.06)
	_target_pose_offset = Vector2.ZERO
	_set_pose(_target_pose_scale, _target_pose_offset)
	_show_surge_arms(true)
	if _visual != null:
		_visual.set_tint(surge_tint)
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
		if _surge_leap_timer > 0.1 and is_on_floor():
			velocity.x = 0.0
			_surge_stage = 2
			_state_timer = surge_wait_time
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
	_show_surge_arms(false)
	if _surge_aura != null:
		_surge_aura.visible = false
	if _phase < 2:
		_phase = 2
		phase_changed.emit(2)
	if _pacing != null:
		_pacing.reset()
	VfxHelper.hit_spark(_vfx_parent(), global_position, Color(0.85, 0.8, 0.95, 1.0), false)
	_start_recover(surge_recover_time, RecoverNext.IDLE)

func _show_surge_arms(raised: bool) -> void:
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
		var left = parent.get("limit_left")
		var right = parent.get("limit_right")
		if left != null and right != null and float(right) > float(left):
			return Vector2(float(left), float(right))
	return Vector2(global_position.x - 600.0, global_position.x + 600.0)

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
		var screen_pos: Vector2 = get_viewport().get_canvas_transform() * p.global_position
		_dark_material.set_shader_parameter("light_center", screen_pos)
		_dark_material.set_shader_parameter("light_radius", surge_light_radius)
	_update_warning_boxes()

func _update_warning_boxes() -> void:
	if _warnings == null:
		return
	var boxes: Array = []
	var warn_color := Color(1.0, 0.58, 0.28, 0.30)
	match _state:
		State.LUNGE_TELEGRAPH:
			var sweep := lunge_speed * lunge_active_time * 2.0
			var box_size := Vector2(lunge_box_size.x + sweep, lunge_box_size.y)
			var near_x := global_position.x + _facing * (lunge_reach - lunge_box_size.x * 0.5)
			var center_x := near_x + _facing * box_size.x * 0.5
			var center := Vector2(center_x, global_position.y - 8.0)
			boxes.append({"rect": Rect2(center - box_size * 0.5, box_size), "color": warn_color})
		State.LUNGE:
			if _attack_visual != null and _attack_visual.visible:
				boxes.append(_world_attack_box())
		State.SLAM_TELEGRAPH:
			var offset := Vector2(_facing * slam_reach, BODY_HALF_HEIGHT - slam_height * 0.5)
			var center := global_position + offset
			boxes.append({"rect": Rect2(center - Vector2(slam_width, slam_height) * 0.5, Vector2(slam_width, slam_height)), "color": warn_color})
		State.SLAM:
			if _attack_visual != null and _attack_visual.visible:
				boxes.append(_world_attack_box())
		State.SHOCKWAVE_TELEGRAPH, State.SHOCKWAVE:
			var bounds := _arena_bounds()
			var start_x := global_position.x + _facing * 70.0
			var end_x := bounds.y if _facing > 0.0 else bounds.x
			var lane := Rect2(Vector2(minf(start_x, end_x), _feet_pos().y - 52.0), Vector2(absf(end_x - start_x), 52.0))
			boxes.append({"rect": lane, "color": warn_color})
	for node in get_tree().get_nodes_in_group("enemy_projectiles"):
		var proj := node as EnemyProjectile
		if proj != null and is_instance_valid(proj):
			boxes.append({"rect": Rect2(proj.global_position - proj.size * 0.5, proj.size), "color": Color(1.0, 0.46, 0.24, 0.85)})
	_warnings.call("set_boxes", boxes)

func _world_attack_box() -> Dictionary:
	var rect_shape := _attack_shape.shape as RectangleShape2D
	var size := rect_shape.size if rect_shape != null else lunge_box_size
	var center := _attack_hitbox.to_global(_attack_shape.position)
	return {"rect": Rect2(center - size * 0.5, size), "color": Color(1.0, 0.42, 0.2, 0.45)}

func _tick_boss_contact_damage() -> void:
	# Boss contact respects roll i-frames so it stays avoidable near a wall.
	if _dead or contact_damage <= 0 or _contact_hitbox == null or not _contact_hitbox.monitoring:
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
		_phase = 2
		phase_changed.emit(2)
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

# --- Shared helpers -----------------------------------------------------------

func _slump_scale() -> Vector2:
	return Vector2(1.08, 0.6)

func _surge_enabled() -> bool:
	return _pacing == null or _pacing.surge_enabled

func _is_suppressed() -> bool:
	return _state != State.DORMANT and _state != State.DEAD and _state != State.AWAKENING and _state != State.SURGE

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
			pose_offset += _pacing.tremor_offset(step, suppressed, surging)
	_visual.set_pose(pose_scale, pose_offset)
	_update_chain_visual(_state != State.DORMANT and _state != State.DEAD, surging)

func _update_chain_visual(active: bool, surging: bool) -> void:
	if _chains == null:
		return
	_chains.visible = active
	if not active:
		return
	var flash_on := (int(_surge_anim * 28.0) % 2 == 0) if surging else (_visual_frame % 2 == 0)
	var chain_color := chain_flash_color if flash_on else chain_dim_color
	for rect in _chain_rects:
		if is_instance_valid(rect):
			rect.color = chain_color

func _apply_surge_hit() -> void:
	if not _valid_player():
		return
	if _player.has_method("apply_surge"):
		_player.call("apply_surge", Vector2(_facing * surge_knockback, surge_lift), surge_invuln_time)

func _valid_player() -> bool:
	return _player != null and is_instance_valid(_player) and _player.is_alive()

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

func _tick_attack_hit(damage: int, knockback: float, lift: float, dark_power: bool) -> void:
	if _attack_hitbox == null or not _attack_hitbox.monitoring:
		return
	for body in _attack_hitbox.get_overlapping_bodies():
		if body == null or not is_instance_valid(body) or body in _hit_bodies:
			continue
		var node2d := body as Node2D
		if node2d == null or not node2d.is_in_group("player") or not node2d.has_method("take_damage"):
			continue
		_hit_bodies.append(node2d)
		if dark_power:
			node2d.call("take_damage", damage, Vector2(_facing * knockback, lift), true)
		else:
			node2d.call("take_damage", damage, Vector2(_facing * knockback, lift))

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

func _unlock_exit_door() -> void:
	if exit_door_path.is_empty():
		return
	var door := get_node_or_null(exit_door_path)
	if door == null or not door.has_method("set_locked"):
		return
	door.call("set_locked", false)
	if door is Node2D:
		VfxHelper.hit_spark(_vfx_parent(), (door as Node2D).global_position, Color(1.0, 0.85, 0.45, 1.0), true)
