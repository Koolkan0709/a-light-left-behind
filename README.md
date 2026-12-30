# A Light Left Behind

A dark, atmospheric 2D side-view action-platformer (**Mini-Vania**) built in **Godot 4.8**.

A lone human journeys across a mythical world toward a sealed, decaying castle—searching to rescue someone behind a silent, monstrous guardian. Tight traversal and deliberate melee combat are built greybox-first before art and audio.

Spoiler warning: this repository's commit history contains story spoilers.

> **Note:** This repository stays spoiler-free. See `GDD.md` for design specs and roadmap details.

---

## Controls

| Action | Key / Mouse Binding | Notes |
| --- | --- | --- |
| Move Left / Right | `A` / `D` or `Left` / `Right` | Tight acceleration & deceleration |
| Jump | `Space` *(optional: `W` / `Up`)* | Coyote time, jump buffer, variable height; no double jump |
| Crouch | `S` / `Down` | Lowers hitbox; safe under low ceilings |
| Light Attack | `J` / `Left Mouse Button` | Buffered 3-hit combo, free (0 stamina) |
| Heavy Attack | `K` / `Right Mouse Button` | 0.15 s wind-up, heavy knockback, guard break, 25 stamina |
| Dash | `Shift` / `L` | Ground or 1 mid-air burst per airtime, 18 stamina, cancels Roll/Attack |
| Roll | `C` / `Q` | Grounded dodge with brief i-frames + low hitbox, 18 stamina |
| Pause | `Esc` | Resume, Restart Checkpoint, Settings, Controls, Return to Title |

Down-air attack pogo-bounces off enemies and bounces once per swing.

---

## Current Features (Greybox Alpha Slice)

- **Player vitals & feel:** HP (`max_hp = 6`), stamina (`max_stamina = 100`, regen 28/s after 0.55 s delay), hurt i-frames 0.65 s, hurt stun + knockback, roll/dash i-frames, death -> fades -> auto-respawn at room entry, carried HP/stamina across rooms.
- **Combat:** 3-hit light combo (`[1, 1, 2]` damage), heavy windup + lunge, input buffering, per-swing anti-double-hit list, directional air attack + pogo bounce, one air dash per airtime, crouch ceiling safety, attack facing lock.
- **Feedback:** light/heavy hit-stop (single owner `SceneTransition`, real-time restore to `1.0`), trauma screen shake (scaled by Settings), hit flash, knockback/stagger, particle sparks/dust/death bursts, low-HP HUD pulse (`<= 30%`).
- **Diegetic enemy damage style:** enemies have **no HP bars**. Damage reads through hit flash, knockback/stagger, tint wear and cracks below 50% HP, particles, and death bursts. Player HP/stamina bars remain temporary HUD placeholders.
- **HUD:** `CanvasLayer` under `Player` (`scenes/hud.tscn`) with HP bar/label, stamina bar (toggleable in Settings), low-HP overlay; signal-driven.
- **Enemies:** durable `DummyEnemy` (training, exported contact damage), `PatrolEnemy` (FSM with wall/ledge probes, stagger), plus three invented archetypes: `CinderStalker` (agile pouncer), `PallidCantor` (ranged caster with deflectable bolts), `IronPenitent` (armored slammer broken by heavy/rear hits). All pause off-screen via `VisibleOnScreenEnabler2D`; all stats are `@export` knobs.
- **The Guardian (boss prototype, `boss_prototype.tscn`):** slowed local state clock + stutter pose stepping against a smooth surge at ~50% HP, telegraphed lunge/slam, phase-2 combo with floor shockwave, exhaustion punish window, optional bottom title bar, Blessing Break caps a dark-power hit at 1 HP, victory unlocks the arena exit.
- **Breakables & VFX:** `breakable_crate.tscn` with optional heal/stamina pickup orb, reusable `VfxHelper` particle bursts.
- **World kit (`scenes/world/`):** `moving_platform.tscn`, `crumbling_platform.tscn`, `pressure_plate.tscn`, `lever_switch.tscn`, `sliding_gate.tscn` (signal-linked through `GameState` channels, optional persistence), `ability_pickup.tscn` (dash/roll/blessing/story-weapon flags; double jump excluded), `checkpoint_shrine.tscn` (lantern glow, heal, save, "Saved" toast).
- **Saves:** `SaveManager` autoload writes atomic JSON to `user://save_slot_0.json` (versioned schema, corrupt-file quarantine, refuses saves mid-transition/death). Persists scene, checkpoint, abilities, solved gates, max HP and settings.
- **Menus:** pause menu (`Esc`, pauses tree without touching `Engine.time_scale`), settings panel (Master/SFX/Music volume, Screen Shake, Stamina bar), title screen (Continue, New Game, Arena Shortcut, Settings, Quit).
- **Audio hooks:** `AudioManager` autoload exposes named SFX/music hooks (`light_swing`, `hit_light`, `hit_heavy`, `hurt`, `guard_break`, `enemy_die`, `jump`, `dash`, `roll`, `checkpoint`, `gate_open`, `boss_surge`, `blessing_break`, `ui_click`). Missing files are silent no-ops; drop `res://audio/sfx/<name>.wav|ogg|mp3` or `res://audio/music/<track>` in later. Bus volumes follow the Settings sliders.
- **Visual decoupling:** gameplay scripts talk only to `CharacterVisual` (`scripts/character_visual.gd`); swapping `ColorRect` placeholders for the future `Skeleton2D`/`AnimationPlayer` rig only replaces that component.
- **Physics layers:** `1 world`, `2 player`, `3 enemy`, `4 player_attack`, `5 enemy_hitbox`. Player body: layer 2 / mask 1 (world only). Enemy body: layer 4 / mask 1. Player hitbox: mask 4, layer 0. Enemy hitboxes: layer 16 / mask 2. Doorway/Trap: mask 2. World kit gates/platforms: layer 1.

---

## Scene Flow

```text
town_start <-> road_to_castle <-> monk_journey <-> monk_sanctum
	<-> scroll_test <-> castle_gate <-> castle_interior_test
	<-> boss_arena_test  (boss exit -> castle_interior_test)
castle_interior_test (VaultDoor, unlocked by boss victory) <-> empty_vault_end
```

- `scenes/castle_gate.tscn` stays the **F5 main scene** for a fast dev loop.
- `scenes/castle_interior_test.tscn` is the multi-tier showcase: checkpoint shrine, moving + crumbling platforms, void-pit teleport traps, plate/lever -> sliding gate alcove puzzle, breakable crates and all four regular enemy types.
- `scenes/world/town_start.tscn`, `road_to_castle.tscn`, `monk_journey.tscn`, `monk_sanctum.tscn`, `empty_vault_end.tscn` are lightweight story-beat stubs (inherited from `scenes/base_room.tscn`).
- `scenes/title_screen.tscn` is opt-in: set it as main scene in Project Settings (`application/run/main_scene`) or run it as the current scene.
- `scenes/test_room.tscn` is an untouched legacy sandbox.

---

## Tech Stack
- **Engine:** Godot 4.8 (GDScript, **Compatibility** renderer, `1920 × 1080` / 3× scale, `canvas_items` stretch)
- **Version Control:** Git + GitHub / GitHub Desktop
- **Art (Phase 4):** Krita + Godot `Skeleton2D` / `Bone2D` / `AnimationPlayer`
- **Audio (Phase 4):** Audacity + Foley/SFX; Waveform Free / LMMS / Bosca Ceoil Blue

---

## Project Structure
```text
.
├── assets/          # Greybox tileset (greybox_tileset.tres, white_48.png)
├── scenes/          # player, hud, enemies, boss, breakables, trap, doorway, rooms
│   └── world/       # parkour/puzzle kit prefabs + Beat 1-4/8 stub rooms
├── scripts/         # player, combat, enemies, boss, game_state, save_manager, audio_manager, UI scripts
├── tests/           # test_vertical_slice.tscn/.gd — headless invariant suite
├── GDD.md           # Spoiler-free Game Design Document & checklist
├── AI_PROGRESS.md   # Phase-by-phase implementation/verification log
├── OVERNIGHT_REPORT.md
└── README.md
```

---

## Tuning Guide (`@export` knobs)

All gameplay values live as `@export` properties in the Inspector:

| Location | Knobs |
| --- | --- |
| `player.tscn` | jump velocity/gravity, dash/roll speed & stamina costs, combo timings/damage/knockback, heavy windup, pogo bounce, i-frames, HP/stamina |
| `scenes/base_enemy.tscn` / enemy scenes | `max_hp`, `knockback_multiplier`, `contact_damage`, detection/attack ranges, telegraph timings, projectile fields |
| `boss_prototype.tscn` | `show_title_bar`, phase thresholds, surge/telegraph timings, `BossPacing` (`visual_fps_step`, `attack_tempo_scale`, `surge_enabled`) |
| `breakable_crate.tscn` | `max_hp`, `pickup_type` (`none`/`heal`/`stamina`), `pickup_amount`, break shake/hit-stop |
| `scenes/world/*` | platform travel/speed/timings, crumbling shake/fall/respawn, plate `channel`/`latch`/`persistent`, lever `one_shot`, gate `open_offset`/`open_speed`, shrine `checkpoint_id`, pickup `ability`/`color` |
| `scenes/hud.tscn` | bar widths, `low_hp_threshold` |
| `title_screen.tscn` / `settings_panel.tscn` | button flow, slider defaults come from `GameState` |

---

## Running & Verification
- Open the project in Godot 4.8 and press **F5** (main scene `castle_gate.tscn`).
- Headless invariant suite:
  ```powershell
  godot --headless --path . res://tests/test_vertical_slice.tscn
  ```
  Expected output: `VERTICAL_SLICE_TESTS_PASS` (exit code 0). Covers player, enemies, boss, world kit, SaveManager, menus, doorway graph, vault unlock and AudioManager hooks.
- Headless boot smoke:
  ```powershell
  godot --headless --path . --quit-after 120
  ```
- `--check-only --script res://...` parses a script in isolation, so scripts that reference autoloads (`GameState`, `SceneTransition`, `SaveManager`, `AudioManager`, `PauseMenu`) report "Identifier not found" there even when the project is clean; use the headless boot/test commands above as the real gate.

---

## Known Rough Edges / Assumptions
- **Greybox visuals only:** placeholder `ColorRect` and tilemap blocks; no art or audio files yet. `CharacterVisual` is the swap seam for the later bone rig; `AudioManager` hooks are silent no-ops until audio is added.
- **No audio assets yet:** the hook layer records events but plays nothing until files are placed under `res://audio/`.
- **Stamina/hazard/death rules are designer assumptions:** light 0 / heavy 25 / dash 18 / roll 18 stamina, regen 28/s after 0.55 s; lethal damage auto-respawns at room entry; checkpoints save through shrines.
- **Stub rooms are lightweight placeholders** for story beats 1-5 and 8 (labels and pickups only, no dialogue system yet). Beat 6 showcase and the boss arena are playable.
- **Patroller AI is ground-only** (wall/ledge probes, no jumping or pathfinding); other regular enemies add their own movement patterns.
- **Boss is a mechanic prototype** ("The Guardian"): tuning passes and visual polish remain.
- **Vault door** stays locked until the `boss_defeated` channel is set by defeating the Guardian in the same save/session.
- **Dummy respawns at its spawn point** after 1.6 s; a player standing on it when it returns can take contact damage from `DummyEnemy2`.
- **No enemy HP bars by design** (diegetic damage feedback only); player HP/stamina bars are temporary placeholders.
- **Pause menu** is an autoload scene toggled with `Esc`; it cancels hit-stop through `SceneTransition` and never writes `Engine.time_scale` directly.

---

## Roadmap
- [x] **Phase 1: Foundation** — Godot 4.8, Git repo, Input Map, Bone Rig & boss stutter approach locked
- [x] **Phase 2: Core Greybox** — 1080p scale, camera, crouch/dash/roll, `TileMapLayer` brush, `trap_hazard`, two-room transition
- [x] **Phase 2B: Combat Pass** — Physics layers, `AttackPivot`, Light/Heavy hitboxes, `dummy_enemy`
- [x] **Vertical Slice Pass (Greybox)** — player vitals/stamina/i-frames/feedback, HUD, durable dummy + contact damage, patrolling melee enemy with ledge safety, hazard damage/teleport modes, seamless fade room flow + death/respawn checkpoints
- [x] **Alpha Slice (Overnight Phases A-G, Greybox)** — diegetic enemy damage, combo/pogo/air dash, 3 enemy archetypes, Guardian boss prototype, world kit + checkpoints + SaveManager + pause/settings/title UI, Beat 1-8 room backbone, AudioManager hooks
- [ ] **Phase 3A: World & Progression** — final room layouts, progression gates, dialogue/narrative beats
- [ ] **Phase 3B: Enemies & Boss** — final balance and boss tuning *(Feb 6, 2027)*
- [ ] **Phase 4: Art, Audio & Release** — Castle kit, Krita rigs, audio assets, playtest, itch.io V1 *(Mar 6, 2027)*
