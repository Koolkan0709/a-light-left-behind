# AI Progress — Vertical Slice (Passes 1–6)

Resume prompt: "Continue A Light Left Behind vertical slice from AI_PROGRESS.md; run next unfinished pass, verify with Godot CLI + godot-ai, update this file."

## Pass 1 — Player survivability & feel foundations — DONE

- Added `scripts/character_visual.gd` (`CharacterVisual`): owns placeholder `ColorRect` color/flash/tint/alpha/facing/crouch/pose. Gameplay code no longer touches `ColorRect` directly.
- Added `scripts/camera_feedback.gd` (`CameraFeedback` on `Player/Camera2D`): trauma shake, real-time decay, reset on exit.
- Reworked `scripts/scene_transition.gd`: fade overlay, `travel_to()`, `request_respawn()`, carried hp/stamina, single hit-stop owner with real-time restore (`Engine.time_scale` -> 1.0 on end/cancel/exit).
- Added `scripts/hud.gd` + `scenes/hud.tscn` (HP bar/label, stamina bar, subtle low-HP pulse on `<=30%`); instanced under Player.
- Updated `scripts/player.gd` + `scenes/player.tscn`:
  - Fix collision layer/mask: Player on layer 2, mask 1 (world only).
  - HP (6), stamina (100; heavy 25, dash 18, roll 18; regen 28/s after 0.55s), hurt i-frames (0.65s), hurt stun, knockback friction, control lock during transitions, death -> respawn request.
  - Attack facing locked at swing start, per-swing hit list, `body_entered` + active polling, safe deferred hitbox shape toggles, cancel on hurt/death/transition.
  - Light/heavy hit-stop + camera trauma; swing visual tween; hurt flash + blink.
- `project.godot`: added layer 5 name `enemy_hitbox`.
- Verified: headless boot clean; live `godot-ai` run shows HUD (`HP 6 / 6`, stamina bar) and Player; eval check: hit 1 applies (hp 4 -> HUD label `HP 4 / 6`), immediate second hit blocked by i-frames, stamina 100 -> 70 then regen -> 88.2 after 1.2s real time.

## Pass 2 — Shared enemy base + durable Dummy + contact damage — DONE

- Added `scripts/enemy_base.gd` (`EnemyBase`): exported `max_hp`, `knockback_multiplier`, `gravity`, `knockback_friction`, `flash_duration`, `contact_damage`, `contact_knockback`, `contact_lift`, `respawn_delay`, `hp_bar_size`, `hp_bar_offset`; signals `hp_changed`/`died`; `take_damage(amount, knockback_x)`, `_tick_flash`, `_tick_contact_damage` (polls `ContactHitbox` overlapping players), `_die`, `_respawn`, deferred contact monitoring toggle, `_draw()` world-space HP bar.
- Rewrote `scripts/dummy_enemy.gd` (`extends EnemyBase`) + `scenes/dummy_enemy.tscn`: pink `Visual` (`CharacterVisual`), `ContactHitbox` (layer 16 / mask 2), `respawn_delay = 1.6`, default `contact_damage = 0`.
- `scenes/castle_gate.tscn`: `DummyEnemy2` exports `contact_damage = 1`; `DummyEnemy` and `DummyEnemy3` stay at `0`.
- Verified live (`godot-ai`): DummyEnemy2 contact hit 6 -> 5 HP with knockback (x 1165 -> 1117) and 0.65 s i-frames; safe dummies deal no damage; light attack (5 -> 4 HP, knockback + flash) and heavy (4 -> 2 HP, 25 stamina) work; 3 hits kill -> hidden + collision off -> respawn at spawn point after 1.6 s with full HP and collision back on; double-hit per swing blocked; hit-stop drops `Engine.time_scale` to 0.05 and restores to 1.0; camera trauma spike 0.1 decays to 0.

## Pass 3 — Patrolling melee enemy (ledge/wall safe) — DONE

- Added `scripts/patrol_enemy.gd` (`PatrolEnemy extends EnemyBase`): state machine `IDLE, PATROL, CHASE, TELEGRAPH, ATTACK, RECOVER, STAGGER, DEAD`; exported patrol radius/speed/idle, chase speed/detection/lose range/height, attack range, telegraph/active/recover timers, attack damage/knockback/lift, lunge, stagger time, telegraph tint.
- Wall + ledge ray probes (`PhysicsRayQueryParameters2D`, mask 1, self excluded) keep the patroller on ledges and out of walls; wall probe moved to `global_position + Vector2(0, 4)` so a floating one-way platform overhead is not treated as a wall.
- `AttackHitbox` (layer 16 / mask 2) enabled only during the active window with per-swing hit list; telegraph tint + crouch pose; `STAGGER` on damage cancels telegraph/attack; dead patrol stays down (`respawn_delay = 0`).
- `scenes/patrol_enemy.tscn`: 4 HP, knockback multiplier `0.7`, 2 damage, amber visual, body 48x84.
- `scenes/castle_gate.tscn`: `PatrolEnemy` at `(2300, -42)`, radius 320. `scenes/scroll_test.tscn`: `PatrolEnemy` at `(3900, -42)` radius 320 and `PatrolEnemy2` on the raised slab top at `(1272, -282)` radius 200, `start_facing = -1` (moved from the earlier slab spot where the height gap made the wall probe read the slab edge as a wall).
- Verified live: patrol ping-pongs within radius on floor and on the raised slab (min/max x 1185.8–1356.3 at y -282, never falls; 38.2 stop near left wall in castle_gate); detection -> chase -> telegraph -> attack in ~1.3 s deals 2 damage with knockback; rolling through active swing avoids damage (HP stayed 6, roll i-frames active); hit during telegraph -> `STAGGER`, attack window off, then re-engages; 10 damage kills -> DEAD, hidden, `AttackHitbox` monitoring off, stays dead.

## Pass 4 — Hazards, doorways, death/respawn, seamless room flow — DONE

- `scripts/trap_hazard.gd` + `scenes/trap_hazard.tscn`: `enum Mode { DAMAGE_KNOCKBACK, DAMAGE_TELEPORT }`, exports `mode`, `damage = 2`, `knockback = 520`, `knockback_lift = -420`, optional `respawn_marker`; deferred trigger with busy/dead guards; knockback away from trap center (or opposite facing if centered); teleport mode fades and moves the player to `respawn_marker`.
- `scripts/doorway.gd` + `scenes/doorway.tscn`: awaits `SceneTransition.travel_to(...)`, ignores busy/dead players, resets `_triggered` if travel fails.
- `scripts/room_setup.gd`: spawn marker lookup with `SafeRespawn` fallback, publishes `SceneTransition.entry_spawn_id`, camera limits/shake reset.
- `scripts/scene_transition.gd`: added `teleport_player(body, target)` (busy guard, 0.10 s fade out, move/zero velocity, camera shake/smoothing reset, 0.14 s fade in).
- Fixed Player `Visual` accessor (gameplay/visual code uses `player.visual`, not `_visual`); teleport and respawn both restore clean state.
- Verified live: doorway castle_gate -> scroll_test places player at `FromCastle` (5570, -42), carries HP 4 and stamina, `entry_spawn_id = FromCastle`; trap default mode deals 2 damage + knockback + i-frames; trap `mode = 1` teleport fades (`busy` true mid-fade), costs 2 HP once, lands on `SafeRespawn` (546, -42); lethal hit -> busy, red tint/fade, respawns at room entry marker (`FromApproach` -> (176,-42) in castle_gate; initial boot `SafeRespawn`) with full 6 HP / 100 stamina, alive, `Engine.time_scale == 1.0`; damage blocked during transition fade; death + doorway overlap does not double-trigger; hit-stop cancelled on death and restored to 1.0 after respawn; stale hitboxes off after respawn (`Player` attack shape disabled, patrol `AttackHitbox` monitoring false).
- Screenshots captured (via `godot-ai`): HUD + Player in castle_gate, patrol telegraph tint, low-HP overlay pulse, scroll_test patroller on slab.

## Pass 5 — Edge cases, tuning, self-check test — DONE

- Edge cases exercised live: negative/overflow HP clamps to `[0, max_hp]` (0 and 6); negative/excess stamina clamps to `[0, 100]`; stamina regen pauses while spending and resumes after delay (70 at 0.4 s -> still 60 after extra spend -> 66.07 after 0.45 s); all input actions verified live (move, jump, dash 1350 px/s + 18 stamina + alpha 0.7, roll i-frames block damage + low hitbox 48x42 + 18 stamina, crouch body 48x42); double-damage guard during i-frames and roll invulnerability; hit-stop cancel restores time scale; respawn clears `Engine.time_scale`; camera shake decays to 0; patrol wall stop and slab edge safety; room-loop transition both ways.
- Added assert-style headless contract test `tests/test_vertical_slice.tscn` + `tests/test_vertical_slice.gd`: builds a floor, loads player/dummy/patrol/trap, checks layers/masks, hitbox defaults, hurt i-frames, invulnerability, hit-stop real-time restore, UID path resolution, dummy contact export default, knockback multiplier, death/respawn, patrol stagger/die, trap defaults, and prints `VERTICAL_SLICE_TESTS_PASS` (exit 0 on pass, 1 on fail).
- Tuning: kept all values as exported knobs; no feel regressions observed in greybox playtests (hit-stop 0.05–0.08 s, trauma 0.1–0.2, stamina costs 25/18/18, regen 28/s).

## Pass 6 — Final QA & handoff — DONE

- Headless boot clean for `res://scenes/castle_gate.tscn`, `res://scenes/scroll_test.tscn`, and untouched legacy `res://scenes/test_room.tscn` (no script errors/warnings).
- `tests/test_vertical_slice.tscn` headless: `VERTICAL_SLICE_TESTS_PASS`, exit 0.
- Final live boot (`godot-ai project_run main`): castle_gate.tscn live, Player at `SafeRespawn` (entry `SafeRespawn`), HP 6 / stamina 100, `PatrolEnemy` present, `DummyEnemy2.contact_damage = 1`, `busy = false`, `time_scale = 1`, game log only contains the helper registration line (no runtime errors).
- Updated `README.md`: controls (including stamina costs), vertical-slice feature list, physics layer map, tuning notes, project structure, run/self-check commands, known rough edges/assumptions, roadmap checkboxes.
- Known rough edges (documented in README): greybox visuals/audio only; stamina/hazard/death rules are exported designer assumptions; `test_room.tscn` unchanged legacy sandbox; patroller is ground-only with no pathfinding/off-screen sleep; dummy respawns at spawn point so standing on it can take contact damage on `DummyEnemy2`; enemy HP bars always drawn in `_draw()`; timing tuned only by greybox playtests.
- Nothing committed or pushed; no files touched outside project; `addons/`, `opencode.json`, `.agents/`, `.claude/`, existing scenes preserved.

---

# Overnight Alpha Sprint (branch `ai/overnight-alpha`)

## Phase A — Baseline hygiene, enemy HP bar removal, doc rules — DONE

- Branch `ai/overnight-alpha` created from clean `ai/sandbox` baseline (`1001f49`). `tests/test_vertical_slice.tscn` passes headless (`VERTICAL_SLICE_TESTS_PASS`, exit 0).
- `.godot/` gitignored; `.import`/`.uid` tracked. No stray `scenes/dummy_enemy.gd` exists (actual script is `scripts/dummy_enemy.gd`, referenced by `scenes/dummy_enemy.tscn`).
- Verified baseline features intact: `DummyEnemy` `contact_damage` 0/1/0 in `castle_gate.tscn`; `TrapHazard` `Mode.DAMAGE_TELEPORT` + optional `respawn_marker`; `SafeRespawn` fallback in `room_setup.gd`.
- Removed `_draw()` world-space HP bar, `hp_bar_size`, `hp_bar_offset` from `scripts/enemy_base.gd`; dropped the now-dead `hp_bar_offset` overrides from `dummy_enemy.tscn` / `patrol_enemy.tscn`. No enemy HP bar drawing remains anywhere.
- Docs: `AGENTS.md` adds zero-floating-HP-bars, cut double jump, live-editor preference and single hit-stop owner rules; `GDD.md` combat notes document diegetic enemy damage + temporary player bars; `README.md` spoiler-free and updated to diegetic damage style.

## Phase B - Player combat and movement feel - DONE

- Added `GameState` autoload (`scripts/game_state.gd`, registered in `project.godot`): persistent run state for unlock flags (`has_dash`, `has_roll`, `has_blessing`, `brother_weapon_1/2`, no double jump key), solved gate channels, checkpoint, max HP, audio/display settings, and versioned `to_dict()` / `from_dict()`. Unlock defaults are permissive so test rooms stay fully playable; `reset_to_new_game()` locks dash/roll; `unlock_ability("double_jump")` always returns false.
- `scripts/character_visual.gd`: dash cooldown rim (`DashRim` Panel + StyleBoxFlat, subtle cooldown pulse, short ready pulse on cooldown end), `set_damage_wear()` darkens the body and shows three crack rects below 50% HP, multi-part color support with pose/facing/crouch layout kept intact.
- `scripts/player.gd`: refresh unlock flags from `GameState` (`has_double_jump` stays permanently false); 3-hit light combo (`[1,1,2]` damage, `[450,520,760]` knockback, distinct reach/windup/cooldown/lunge/hitstop/shake, 0.30 s reset window, buffered chain); heavy attack with 0.15 s windup anticipation pose, lunge, 25 stamina and stronger stagger break; input buffers for light/heavy/dash/roll; one air dash per airtime (reset on landing/pogo, buffered air dash executes on landing); crouch ceiling safety via shape query on world mask 1; directional air attack and downward pogo slash (`pogo_bounce_velocity = -780`, resets air dash, optional `on_pogo()` hook); per-swing hit list, locked facing, safe deferred hitbox; blessing break caps at 1 HP with extended i-frames; dash-ready pulse; hit-stop always delegated to `SceneTransition`.
- `scripts/enemy_base.gd` + `scripts/patrol_enemy.gd`: `take_damage(amount, knockback_x, is_heavy := false)` (heavy adds 1.25x knockback; patrol stagger 1.8x), backward-compatible with existing 2-arg callers; heavy breaks patrol telegraph/attack cleanly.
- `tests/test_vertical_slice.gd`: added Phase B contract checks: double jump cut and unlock denied, default unlock flags, buffered 3-hit combo damage `[1,1,2]`, heavy windup before active + stamina cost, down-air pogo bounce + single hit, one air dash per airtime, crouch under a low ceiling blocks standing until clear. Headless run prints `VERTICAL_SLICE_TESTS_PASS` (exit 0).
- Verified live via `godot-ai` (`castle_gate.tscn`): boot clean; live light attack enters combo step 0 and hits cooldown; heavy starts in windup (state 1, stamina 100 -> 75) then active (state 2); crouch lowers hitbox; game log has no runtime errors; screenshot captured (HUD + castle gate).
- Known notes: heavy stagger break currently tuned on `PatrolEnemy`; `DummyEnemy` inherits the base signature and knockback bonus. README features/controls refresh remains scheduled for the final Phase G sweep.

## Phase C - Diegetic polish, breakable crate and 3 invented enemies - DONE

- Added `VfxHelper` (`scripts/vfx_helper.gd`, static): one-shot `CPUParticles2D` bursts (Compatibility-safe, `local_coords = false`, parented to `get_tree().current_scene`, self-freed on `finished`). `hit_spark` (7 warm particles light / 16 heavy, colored from the target), `dust_puff` (strength-scaled), `death_burst` (18 tumbling particles with gravity).
- Wired VFX: player jump/land/dash/roll dust, footstep dust while running, hurt spark, blessing-break burst, death burst; `EnemyBase` hit spark, diegetic wear (`CharacterVisual.set_damage_wear`) on every hit/respawn, death burst.
- Added reusable `scenes/base_enemy.tscn` (root `EnemyBase`, `Visual` CharacterVisual, collision 48x84, `ContactHitbox` layer 16 / mask 2, `VisibleOnScreenEnabler2D` 320x320 rect targeting `..`). Verified live: off-screen enemy `process_mode = DISABLED (4)` and re-enables (`0`) when it scrolls back on screen.
- Added `scripts/breakable_prop.gd` (`BreakableProp extends StaticBody2D`) + `scenes/breakable_crate.tscn`: collision layer value 5 (world 1 + enemy 3) so it is solid and targetable by `player_attack`; default 2 HP; wear cracks below 50%; hit spark + flash; break bursts debris particles, micro hit-stop (delegated to `SceneTransition`), camera trauma 0.22, frees itself; optional `heal` / `stamina` orb via `PickupOrb` (`scripts/pickup_orb.gd`) that is consumed only when missing HP/stamina (clamps to max).
- Added 3 unique enemy types (all `extends EnemyBase`, scene-inherit `base_enemy.tscn`, zero HP bars, exported tuning knobs, death burst, layer 4 / world mask 1):
  - `CinderStalker` (`scripts/cinder_stalker.gd`, `scenes/cinder_stalker.tscn`): agile 3 HP skirmisher; keeps mid range, 0.32 s pink telegraph, 0.24 s pounce with active contact hitbox, 0.55 s recovery; any hit staggers and cancels.
  - `PallidCantor` (`scripts/pallid_cantor.gd`, `scenes/pallid_cantor.tscn`): 3 HP ranged zone controller; keeps ~430 px, 0.5 s cyan telegraph, fires 2 dodgeable layer-5 bolts (`scripts/enemy_projectile.gd`, 340 px/s, 3 s lifetime) at 0.16 s spacing, 0.5 s recovery; bolts can be deflected by an active player attack (becomes friendly heavy hit on enemies/world).
  - `IronPenitent` (`scripts/iron_penitent.gd`, `scenes/iron_penitent.tscn`): 10 HP armored slammer (0.25 knockback multiplier); front hits chip to 1 damage without stagger; front heavy hit deals full damage and breaks guard for 2.2 s (guard plate hides, full damage taken); rear hits deal full damage and stagger; 0.6 s orange telegraph -> 0.18 s lunge slam (96x76 layer-5 hitbox, 2 dmg) -> 0.8 s exhausted recovery.
- Added `scenes/combat_showcase_test.tscn` (flat greybox room with 3 crate variants + all 3 new enemies) for live verification.
- `tests/test_vertical_slice.gd`: added Phase C checks (VFX spawn/self-free, crate break/pickup rules incl. full-HP orb not wasted + stamina orb, stalker telegraph/pounce/stagger/knockback, cantor projectile layers/deflect/cleanup, penitent chip/guard-break/rear/knockback resistance). Headless run prints `VERTICAL_SLICE_TESTS_PASS` (exit 0).
- Live verification via `godot-ai` on `combat_showcase_test.tscn`: clean boot, zero runtime errors; crate broke in two light hits, dropped heal orb and restored HP 4 -> 6; stalker/ cantor/penitent state machines ran (pounce, volley of 2 bolts, guard-break/rear hits verified); reloading the room left 0 projectiles, 0 orbs, 0 lingering particles; screenshot captured (crates, player, all 3 enemies, bolt in flight).
- Known notes: enemy table lives in `OVERNIGHT_REPORT.md`; two game-log errors during the session came from ad-hoc `game_eval` probe typos (invalid property names), not project scripts. README refresh remains in Phase G.
