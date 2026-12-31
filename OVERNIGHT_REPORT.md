> **Archived.** This file is a historical log from an early pass and is out of date. It is kept for reference only. For the current state of the project read `README.md`; do not plan work from this file.

# Overnight Report - "A Light Left Behind"

Status: FINAL - Phases A-G complete on branch `ai/overnight-alpha`. Local commits only (no push). All phases verified with headless tests + live `godot-ai` runs.

## Phase D - The Guardian Boss Prototype (for morning review)

- Scenes: `res://scenes/boss_arena_test.tscn` (playable hall), `res://scenes/boss_prototype.tscn`; scripts: `scripts/boss_prototype.gd`, `scripts/boss_pacing.gd`.
- Arena: 2600x840 px interior greybox grand hall with pillars, ceiling, side walls, camera bounds (0..2400 / -840..0), entry marker `FromCastleInterior`, `SafeRespawn`, placeholder checkpoint lantern, sealed exit back to `castle_interior_test.tscn` (unlocked by victory).
- Boss: 170x258 placeholder (24 HP, knockback multiplier 0.08, zero floating HP bar), optional bottom title bar (`show_title_bar`), starts slumped/dormant and wakes on proximity. Pacing helper slows only the boss's local state/attack clock (`attack_tempo_scale 0.5`) and steps the pose at `visual_fps_step 7` with subtle tremor; `Engine.time_scale` is never touched.
- Attacks / beats:

| Beat | Trigger / State | Telegraph & Cue | Numbers | Counterplay |
|---|---|---|---|---|
| Reposition hop | `HOP` (out of range) | Leaps toward player with dust puff | `hop_speed 330`, `hop_lift -540` (~120 px hop) | Close distance / punish landing |
| Heavy lunge slash | Phase 1 `LUNGE_TELEGRAPH` -> `LUNGE` | 0.55 s orange tint + coiled pose (1.1 s real at 0.5 tempo); stretched lunge, 150x176 layer-5 box | `lunge_speed 540`, `lunge_active_time 0.24`, `lunge_damage 2`, knockback 620 / lift -300, `lunge_range 380` | Jump/roll through or stay out of 380 px |
| Overhead slam | Phase 1 `SLAM_TELEGRAPH` -> `SLAM` | 0.7 s orange tint + raised pose; 200x116 box in front with dust + shake | `slam_damage 2`, knockback 700 / lift -360, `slam_range 170`, `slam_reach 116` | Back off or roll past; long recovery |
| Surge (Locked Signature Beat) | Once at <= 50% HP (`surge_trigger_ratio 0.5`), replaces stutter for one strike | Snaps to white-hot tint and smooth 60 FPS in 0.1 s, no orange telegraph, 160x230 box, 900 px/s for 0.22 s | `surge_damage 99` (dark power), knockback 560 / lift -260, then 0.9 s recover | One instant reaction strike; Blessing Break caps at 1 HP; without Blessing it is lethal |
| Phase 2 combo | Below 50% HP, 1.5x tempo (`phase2_tempo_multiplier`) | Combo: slam telegraph -> slam -> 0.16 s link -> lunge telegraph -> lunge -> 0.16 s link -> shockwave telegraph | Each telegraph shorter in real time at 0.75 effective tempo | Learn the chain, save dash/roll for lunge or shockwave |
| Floor shockwave sweep | Phase 2 combo finisher `SHOCKWAVE_TELEGRAPH` -> `SHOCKWAVE` | 0.45 s orange telegraph, then non-deflectable layer-5 projectile sweeps along the floor (36x40, 420 px/s, 1 dmg, 2.6 s) | `shockwave_knockback 480`, `shockwave_lift -260` | Jump over it; it is not deflectable |
| Exhaustion punish window | After combo finisher (`EXHAUSTED`) | Blue slumped tint + cracks; 1.6 s | Incoming hits deal +1 (`exhausted_damage_bonus`) | Burst damage window |
| Victory | HP 0 | Death burst, sparks, dust, camera shake; title bar hides; exit seal disappears | Unlocks `ExitDoor` (`set_locked(false)`) | Walk through the opened doorway (leads to `castle_interior_test.tscn` once Phase F adds it) |

- Blessing Break rule: the Surge hit is dark power (`Player.take_damage(..., dark_power = true)`). If the player has Blessing, it is consumed, the player is knocked back with 1.0 s i-frames and capped at 1 HP. Without Blessing, HP drops to 0 and the room reloads cleanly to the entry marker with the Guardian reset to dormant/full HP.

## 3. New Invented Enemy Types (Phase C)

All three extend `EnemyBase` through scene inheritance of `scenes/base_enemy.tscn`, live on collision layer 3 (value 4) with world mask 1, have zero floating HP bars (diegetic hit flash, knockback, body darkening + crack rects below 50% HP, hit/death particles), pause off-screen via `VisibleOnScreenEnabler2D` (320x320 rect), and expose every number below as an `@export` knob for tuning or reskinning. Shared scene defaults: contact/attack hitboxes sit on layer 5 (value 16) with player mask 2.

| Name / Scene | Archetype | Silhouette & Colors | Behavior Loop | Telegraph Cues | Key Stats (defaults) | Weaknesses / Counters |
|---|---|---|---|---|---|---|
| **CinderStalker** - `res://scenes/cinder_stalker.tscn` (`scripts/cinder_stalker.gd`) | Agile skirmisher / pouncer | Slim 36x72 plum-magenta body with a low trailing tail block; bright pink tint while winding up | Idle -> Stalk (holds ~230 px, backs off below ~126 px, wall/ledge aware) -> Telegraph -> Pounce (leaps 640 px/s forward with a slight lift, contact hitbox active only during pounce) -> Recover (0.55 s) -> Stalk/Idle | 0.32 s root-in-place coil: tint `Color(1.0, 0.45, 0.75)` + squashed crouch pose; then stretched leap | `max_hp 3`, `contact_damage 1`, `contact_knockback 460`, `contact_lift -280`, `knockback_multiplier 1.35`, `move_speed 240`, `preferred_range 230`, `attack_trigger_range 340`, `detection_range 560`, `lose_range 780`, `detection_height 200`, `telegraph_time 0.32`, `pounce_speed 640`, `pounce_time 0.24`, `pounce_lift -230`, `recover_time 0.55`, `stagger_time 0.24` | Glass cannon: any hit staggers and cancels telegraph/pounce (heavy 1.7x stagger); high 1.35 knockback multiplier sends it flying; deals no passive contact damage; overshoots into a 0.55 s recovery |
| **PallidCantor** - `res://scenes/pallid_cantor.tscn` (`scripts/pallid_cantor.gd`, bolt: `scripts/enemy_projectile.gd`) | Ranged zone controller / caster | 42x90 pale cyan-blue robed body with a lighter hood block; cyan glow while casting | Idle -> Reposition (holds ~430 px, retreats at 220 px/s inside 200 px unless wall/ledge cornered) -> Telegraph -> Cast (2-bolt volley 0.16 s apart, each aimed at the player's position at fire time) -> Recover (0.5 s) | 0.50 s stationary wind-up: tint `Color(0.55, 0.9, 1.0)` + stretched raised pose; cast pose thrusts toward the target | `max_hp 3`, `contact_damage 0`, `knockback_multiplier 1.1`, `move_speed 140`, `retreat_speed 220`, `preferred_range 430`, `retreat_range 200`, `attack_trigger_range 600`, `detection_range 700`, `lose_range 860`, `detection_height 220`, `telegraph_time 0.5`, `volley_count 2`, `volley_interval 0.16`, `recover_time 0.5`, `stagger_time 0.3`; bolt: `speed 340`, `damage 1`, `lifetime 3.0`, `size 20x20` | No contact damage and no melee; roots itself for 0.5 s telegraph + cast; any hit staggers and cancels the rest of a volley; bolts are slow, lifetime-limited, and can be deflected back as a heavy (2 dmg, 1.35x speed) hit on enemies/world; only 3 HP |
| **IronPenitent** - `res://scenes/iron_penitent.tscn` (`scripts/iron_penitent.gd`) | Armored slammer / guard-break puzzle | Broad 64x104 slate-blue armored body with a lighter guard plate block on its facing side (plate hides while guard is broken); warm orange wind-up | Idle -> Advance (95 px/s) -> Telegraph -> Slam (0.18 s lunge 120 px, 96x76 layer-5 hitbox 78 px ahead, 2 dmg, 720 knockback / -340 lift, dust) -> Recover (0.8 s exhausted) -> Advance/Idle | 0.60 s root-in-place wind-up: tint `Color(1.0, 0.6, 0.3)` + raised pose; guard plate visible at front; grey-blue exhausted pose during recovery | `max_hp 10`, `contact_damage 0`, `knockback_multiplier 0.25`, `move_speed 95`, `detection_range 520`, `lose_range 680`, `detection_height 170`, `attack_range 138`, `guard_chip_damage 1`, `guard_break_duration 2.2`, `stagger_time 0.3`, `telegraph_time 0.6`, `slam_active_time 0.18`, `recover_time 0.8`, `slam_damage 2`, `slam_knockback 720`, `slam_lift -340`, `slam_lunge 120`, `slam_reach 78`, `slam_size 96x76` | Slow (95 px/s) with long 0.6 s telegraph + 0.8 s recovery windows; front light hits are chipped to 1 dmg, but a **heavy front hit breaks guard for 2.2 s** (plate hides, full damage taken, no chip); **rear hits always deal full damage and stagger**; 0.25 knockback resistance means it barely moves, easy to circle or outrun |


---

# FINAL OVERNIGHT SUMMARY (Phases A-G)

## 1. Executive Summary (completed vs skipped/deferred)

| Phase | Scope | Status |
|---|---|---|
| A | Baseline hygiene, enemy HP bar removal, doc rules | DONE (`b03e489`) |
| B | Player combat feel: combo, heavy windup, pogo, air dash, buffering, crouch safety, unlock state | DONE (`cdd58ce`) |
| C | VFX helper, breakable crate + orb, base enemy, 3 invented enemy archetypes | DONE (`f6662c2`) |
| D | Guardian boss prototype, pacing helper, arena test scene | DONE (`c549f36`) |
| E | World kit prefabs, SaveManager autoload, pause/settings/title UI, checkpoint shrine | DONE (`5ed18b6`) |
| F | `base_room.tscn`, multi-tier `castle_interior_test.tscn`, Beat 1-8 stub rooms, bidirectional doors | DONE (`afbd810`) |
| G | AudioManager hooks + buses, full test expansion, multi-resolution QA, final docs | DONE (this commit) |

- **Skipped/deferred:** final art (Krita rigs), real audio assets (hooks are silent no-ops until files are added), final boss/enemy balance passes, dialogue system, sealed-castle final aesthetic. `test_room.tscn` left untouched (legacy sandbox). Double jump stays cut (`has_double_jump := false` everywhere).
- **Design rules kept:** zero floating enemy HP bars (verified by test source scan), single `Engine.time_scale` owner (`SceneTransition`), greybox visuals only, `run/main_scene` stays `castle_gate.tscn`, no private design docs committed.

## 2. Local Git Commits on `ai/overnight-alpha` (no push)

| Phase | Commit | Message |
|---|---|---|
| A | `b03e489` | Phase A: remove enemy HP bars, baseline hygiene and doc rules |
| B | `cdd58ce` | Phase B: player combat feel, unlock state, combo, pogo and air dash |
| C | `f6662c2` | Phase C: VFX helper, breakable crate, base enemy and 3 new enemy archetypes |
| D | `c549f36` | Phase D: The Guardian boss prototype, pacing helper, arena test scene |
| E | `5ed18b6` | Phase E: world kit prefabs, SaveManager, pause/settings/title UI |
| F | `afbd810` | Phase F: base room, castle interior showcase, Beats 1-8 room backbone |
| G | (this commit) | Phase G: AudioManager, QA sweep, final docs and overnight report |

Review/merge commands (local only): `git log --oneline --graph ai/overnight-alpha -n 12`, `git diff 1001f49..ai/overnight-alpha --stat`, `git checkout main && git merge --no-ff ai/overnight-alpha` (when ready to merge yourself), then push yourself if desired.

## 3. Controls & Test Shortcuts

- Move `A`/`D` or arrows; Jump `Space` (also `W`/`Up`); Crouch `S`/`Down`; Light `J`/LMB; Heavy `K`/RMB; Dash `Shift`/`L`; Roll `C`/`Q`; Pause `Esc`.
- Pause menu: Resume, Restart Checkpoint, Settings (Master/SFX/Music sliders, Screen Shake, Stamina bar toggle), Controls, Return to Title.
- Title screen: Continue (when a save exists), New Game, Arena Shortcut (`boss_arena_test.tscn`), Settings, Quit.
- Fast checks: run `res://scenes/castle_gate.tscn` (F5 main), `res://scenes/castle_interior_test.tscn` (full showcase), `res://scenes/boss_arena_test.tscn` (boss), `res://tests/test_vertical_slice.tscn` (headless suite).
- Switch main scene to the title screen: Project Settings -> Application -> Run -> Main Scene = `res://scenes/title_screen.tscn` (or run it as current scene). `project.godot` intentionally stays on `castle_gate.tscn`.

## 4. Tuning Knobs (Inspector `@export` locations)

| Scene / Script | Key exported knobs |
|---|---|
| `scenes/player.tscn` (`scripts/player.gd`) | `max_hp 6`, `max_stamina 100`, `jump_velocity -1020`, `gravity 2940`, `dash_speed 1350`, `roll_speed 720`, stamina costs heavy 25 / dash 18 / roll 18, regen 28/s after 0.55 s, i-frames 0.65 s, combo timings/damage/knockback arrays, heavy windup, `pogo_bounce_velocity -780`, dash cooldown, air-dash count |
| `scenes/base_enemy.tscn` + enemy scenes | `max_hp`, `knockback_multiplier`, `gravity`, `flash_duration`, `contact_damage`, `contact_knockback`, `contact_lift`, `respawn_delay`; per-type detection/attack ranges and telegraph timings (see Phase C table above) |
| `scenes/boss_prototype.tscn` | `show_title_bar`, `max_hp 24`, `knockback_multiplier 0.08`, phase thresholds, surge/slam/lunge/shockwave timings + damage, `exhaust_time`, `exhausted_damage_bonus`, `exit_door_path` |
| `scenes/boss_prototype.tscn` child `BossPacing` | `visual_fps_step 7`, `attack_tempo_scale 0.5`, `surge_enabled true`, tremor amplitude/frequency |
| `scenes/breakable_crate.tscn` | `max_hp 2`, `pickup_type` (`none`/`heal`/`stamina`), `pickup_amount`, `break_shake`, `break_hitstop`, `debris_color` |
| `scenes/world/moving_platform.tscn` | `travel_offset`, `travel_time`, `pause_time`, `start_progress`, `autostart` |
| `scenes/world/crumbling_platform.tscn` | `shake_time 0.55`, `fall_time 0.6`, `respawn_time 2.0`, `fade_in_time 0.3`, shake amplitude/frequency |
| `scenes/world/pressure_plate.tscn` | `channel`, `persistent`, `latch`, colors, `press_offset` |
| `scenes/world/lever_switch.tscn` | `channel`, `persistent`, `one_shot`, colors, `handle_travel`, `retrigger_delay` |
| `scenes/world/sliding_gate.tscn` | `channel`, `open_offset`, `open_speed`, `start_open` |
| `scenes/world/ability_pickup.tscn` | `ability` (dash/roll/blessing/brother_weapon_1/brother_weapon_2; double_jump rejected), `color`, bob height/speed |
| `scenes/world/checkpoint_shrine.tscn` | `checkpoint_id`, `respawn_offset`, halo/lit/dim colors |
| `scenes/trap_hazard.tscn` | `mode` (0 knockback / 1 teleport), `damage`, `knockback`, `knockback_lift`, `respawn_marker` |
| `scenes/doorway.tscn` | `target_scene`, `target_spawn_id`, `locked`, `locked_visual`, `unlock_channel` |
| Rooms (`scenes/*.tscn`, `scenes/world/*.tscn`) | camera limit exports on root (`limit_left/top/right/bottom`), `auto_limits_from_tilemap`, spawns |
| `scenes/hud.tscn` | `low_hp_threshold 0.3`, `hp_bar_width`, `stamina_bar_width` |
| `scripts/game_state.gd` | default settings `audio_master 80`, `audio_sfx 80`, `audio_music 55`, `screen_shake 100`, `show_stamina true`, `max_hp 6` |

## 5. Collision Layer / Mask Map

| Layer | Name | Value | Used by / Mask |
|---|---|---|---|
| 1 | world | 1 | Floors/walls/greybox tiles, world-kit platforms/gates (layer 1, mask 0); Player and enemies mask 1 |
| 2 | player | 2 | Player body (mask 1); enemy hitboxes/projectiles, triggers and pickups mask 2 |
| 3 | enemy | 4 | All enemies/boss (mask 1); Player attack hitbox masks 4 |
| 4 | player_attack | 0 | `AttackPivot/Hitbox` Area2D mask 4 |
| 5 | enemy_hitbox | 16 | Enemy contact/attack hitboxes, enemy projectiles (layer 16, mask 2 player; boss shockwave mask 3) |
| - | triggers | 0 | Doorway, TrapHazard, AbilityPickup, CheckpointShrine, pressure plate, lever (mask 2) |
| - | breakable | 5 | BreakableCrate layer 5 = world (1) + enemy (3), so it is solid and attackable |

## 6. Test Results

- Headless suite: `godot --headless --path . res://tests/test_vertical_slice.tscn` -> `VERTICAL_SLICE_TESTS_PASS`, exit 0. Covers Passes 1-6 contracts and Phase B-G checks (combo, pogo, air dash, crouch safety, VFX, crate/orb, 3 enemy archetypes, boss phases/surge/blessing, save round-trip + corrupt quarantine, world kit platforms/plate/lever/gate/shrine/pickups, doorway graph + all spawn markers, interior contents, vault unlock channel, AudioManager hooks/buses, double-jump cut, no enemy HP bars, main scene).
- Static: `--headless --check-only --script` across all `scripts/*.gd` and `tests/*.gd` -> no parse errors (only expected isolated-script autoload "Identifier not found" lines; autoloads resolve when the project runs). Headless boot of main `castle_gate.tscn`, `scroll_test.tscn`, `castle_interior_test.tscn`, `boss_arena_test.tscn`, all stub rooms, `base_room.tscn`, and title/pause assets -> no errors.
- Live `godot-ai`:
  - Phase E: title screen booted clean (Continue disabled with no save, New Game focused), PauseMenu opens (paused true, `Engine.time_scale == 1.0`), settings/controls toggle, close unpauses.
  - Phase F: `castle_interior_test.tscn` booted at `FromCastle` on the floor (camera limits [0,-768,5280,0], gate closed, vault locked, all nodes present); live doorway travel interior -> `castle_gate` landed on `FromCastleInterior` (5640,-42) and back -> interior `FromCastle` (180,-42); `Engine.time_scale == 1.0`.
  - Phase G multi-resolution sweep at 1280x720, 1920x1080, 2560x1080: HUD HP bar/label (`HP 6 / 6`) fits, pause panel fits/pauses, title panel + settings panel fit, boss title bar visible/fits, `AudioManager` buses `Master, Music, SFX`, PauseMenu stays hidden and `open_pause()` is a no-op on `title_screen.tscn`.
  - Log audit: project game logs clean (only eval-probe typos were ever recorded; zero project-script errors/warnings). Screenshots captured via `godot-ai` during phases B-G (HUD, boss, interior, menus).

## 7. Screenshot Checklist

- [x] HUD + player in `castle_gate.tscn`
- [x] Enemy telegraphs / stagger / damage wear (Phases B-C)
- [x] Combat showcase: crates + Stalker/Cantor/Penitent
- [x] Boss: dormant hall, awakened + title bar, surge, exhaustion, death burst, unlocked exit
- [x] Title screen (1920x1080)
- [x] `castle_interior_test.tscn` overview
- [ ] Optional morning review: pause/settings open, shrine "Saved" toast, gate puzzle before/after

## 8. Known Bugs / Rough Edges & Top 5 Morning Priorities

Known rough edges:
- Visuals are placeholder `ColorRect`/tile blocks; no audio files (AudioManager hooks are silent no-ops).
- Beat 1-5 and 8 rooms are lightweight stubs with text labels and pickups; Beat 6 showcase and boss arena are playable.
- Stub rooms and the interior use `Label` placeholders instead of a dialogue system.
- `VaultDoor` relies on the `boss_defeated` channel set on Guardian victory (same save/session).
- Patroller is ground-only; other enemies have simple local movement without pathfinding.
- Enemy/boss balance is prototype-level (tuned by greybox checks only).
- `--check-only --script` reports autoload identifiers as missing when run on an isolated script; use headless boot + test suite instead.

Top 5 morning priorities:
1. Play the full loop `town_start -> ... -> empty_vault_end` and tune difficulty/checkpoint pacing in `castle_interior_test.tscn` (platform gaps, enemy spacing, void traps).
2. Tune the Guardian boss fight (surge window, phase-2 combo tempo, exhaustion length, Blessing Break feel).
3. Replace stub labels with real narrative beat content (dialogue system / story pickups) and choose whether `title_screen.tscn` becomes the main scene.
4. Add first-pass audio files under `res://audio/` so existing AudioManager hooks start playing, then mix buses.
5. Start Phase 4 art pass: greybox -> Krita cutout rigs via `CharacterVisual` swap seam; keep zero enemy HP bars.

## 9. Confirmations

- `project.godot` `application/run/main_scene` remains `castle_gate.tscn` (`uid://xsik3baw2tkg`). To boot to the title screen instead, set Main Scene to `res://scenes/title_screen.tscn` or run that scene directly.
- `game_plan.md` and private design notes were never committed; README, code comments and commit messages contain no story spoilers. No `git push` was run; Google Drive backups were not touched.
