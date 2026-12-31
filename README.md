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
| Light Attack | `J` / `Left Mouse Button` | Buffered 3-hit combo; staggers `PatrolEnemy` and briefly staggers `CinderStalker` (no knockback) |
| Heavy Attack | `K` / `Right Mouse Button` | Unlocked by the second story weapon pickup; 0.30 s wind-up, guard break |
| Dash | `Shift` / `L` | Ground or 1 mid-air burst per airtime; moves in the held direction; never dodges damage |
| Roll | `C` / `Q` | Grounded dodge with brief i-frames + low hitbox; only roll dodges ranged/weapon attacks |
| Interact | `E` | Read the letter / take climbing gear in the opening house |
| Pause | `Esc` | Resume, Restart Checkpoint, Settings, Controls, Return to Title |

Down-air attack pogo-bounces off enemies and bounces once per swing (requires a weapon); pogoing a Gloamwing also resets the air dash. The player starts with fists; weapon pickup 1 unlocks weapon attacks and down-air, and weapon pickup 2 unlocks heavy attack. Dash, Roll and Blessing are also collected from story pickups. Sandbox test scenes opt into all abilities; `castle_interior_test` and `boss_arena_test` follow normal run unlocks during play and only grant all abilities when run directly with F6 or via the title screen Arena shortcut.

---

## Current Features (Greybox Alpha Slice)

- **Player vitals & feel:** HP (`max_hp = 6`), hurt i-frames 0.65 s, hurt stun + knockback, roll-only dodge i-frames (dash never dodges and enemy contact hurts during both), death -> fades -> auto-respawn at room entry/checkpoint, carried HP across rooms.
- **Opening (New Game):** starts inside the younger brother's house (`brother_house.tscn`). Read the letter under the front door with `E`, then take the climbing gear from the armory with `E` to unlock Wall Slide + Wall Jump (saved as the `climbing_gear` ability). The front door stays locked until both are done, then opens into `town_start.tscn`; older saves without the flag keep wall jump.
- **Death zones:** visible pit hazards (`death_zone.tscn`: dark void + red spikes) cost exactly 1 HP, bypass i-frames/Blessing, and return the player to their last stable ledge (moving and crumbling platforms never count as safe). At 0 HP the fall is a normal death. A pit death zone and the new flyer are placed in `road_to_castle.tscn`.
- **Path clarity (`monk_journey.tscn`):** solid boundary walls, ceiling and floor close the level edges, plus wall breaks that stop single-wall climbs around the route without blocking shafts, the shortcut, traps or death zones. Small lantern markers (`route_lantern.tscn`) show non-obvious next directions: first shaft bottom, Ledge F exit, mid ledge to H2, U2 drop, Exit Ledge 2, J3 left edge, shaft 6 base and Exit Ledge 3. Other tilemap rooms are already enclosed by their wall tiles.
- **Hidden checkpoints:** invisible `hidden_checkpoint.tscn` areas save the respawn point on touch with no message and no healing. Three are placed in `monk_journey.tscn`, about every three sections: on Exit Ledge 1 after Fight 1 (`MonkHidden1`), on Exit Ledge 2 after Fight 2 (`MonkHidden2`), and on L1 above the shaft 6 climb (`MonkHidden3`). They sit on solid ledges, never inside a locked fight, over a pit, or on moving/crumbling platforms. Locked fights that were cleared stay cleared after death/reload and are saved with the checkpoint. The boss retry shrine works as before.
- **Combat:** starts with fists; weapon pickup 1 unlocks light/air/down-air attacks, pickup 2 unlocks heavy; 3-hit light combo (`[1, 1, 2]` damage), 0.30 s heavy windup, input buffering, per-swing anti-double-hit list, directional air attack + pogo bounce, one air dash per airtime, crouch ceiling safety, facing can turn during attack cooldown and the next attack uses the newly held direction. Dash/roll always go in the direction held when triggered (facing only if no direction is held). Horizontal reach: light center `64 / 68 / 77 px` and heavy center `70 px` (front edges `94 / 98 / 107 px` and `106 px`); `PatrolEnemy` normal front attack triggers at `78 px` with a `54 px` front edge, leaving a `40 px` light-1 reach gap. Down-air has its own already-vertical visual and attack visual nodes have physics interpolation disabled (never rotated through an angle).
- **Stagger & knockback:** light attacks stagger/knock back `PatrolEnemy`, and give `CinderStalker` a short stagger (60% of its normal stagger time) with no knockback; heavy staggers only `PatrolEnemy`, `CinderStalker` (unchanged 1.7x stagger time) and `PallidCantor`; `IronPenitent` and the boss never stagger or get knocked back (front heavy still breaks IronPenitent's guard).
- **Enemies:** durable `DummyEnemy` (training), `PatrolEnemy` (FSM with wall/ledge probes; airborne near/above players within `112.5 px` horizontally and `210 px` above trigger a 0.35 s wind-up curved overhead arc swing with `66 px` radius whose hitbox follows the visible arc), plus four invented archetypes: `CinderStalker` (agile pouncer), `PallidCantor` (ranged caster with deflectable bolts, `max_hp = 8`), `IronPenitent` (208 px armored slammer, heavy/rear guard break), and `Gloamwing` (hovering cliff flyer: hovers, telegraphs with compressed tinted pose, then swoops; contact hurts, only heavy hits stagger it, down-air pogo bounces off it and resets air dash, stays dead until a shrine rest or room reload). All pause off-screen via `VisibleOnScreenEnabler2D`; all stats are `@export` knobs.
- **The Guardian (boss prototype, `boss_prototype.tscn`):** `max_hp = 60`, immovable, never staggered/knocked back; Phase 2 starts at `30 HP` with faster combos; at `21 HP` it surges once per attempt into an arena-wide, undodgeable dark-power strike that visibly takes control (dark aura + flashing chains), sets player HP to `1` and never kills (spends current-life Blessing if held). Only the boss stutters: obvious `~6 fps` stepped poses, strong tremor and flashing chains while hitboxes/timing stay fair and the player/world remain smooth (`Engine.time_scale` never touched). Telegraphed lunge/slam, phase-2 combo with floor shockwave, exhaustion punish window, optional bottom title bar, victory unlocks the arena exit.
- **Breakables & VFX:** `breakable_crate.tscn` (no healing drops) and reusable `VfxHelper` particle bursts. Healing happens only at shrines.
- **Healing & arena retry:** only `checkpoint_shrine.tscn` restores HP; crates/orbs/other pickups never heal. Healing is disabled inside `boss_arena_test.tscn`; dying in the arena retries from the pre-arena `CastleShrine` at full HP with the Guardian reset to dormant at `60 HP`.
- **Feedback:** light/heavy hit-stop (single owner `SceneTransition`, real-time restore to `1.0`), trauma screen shake (scaled by Settings), hit flash, knockback/stagger, particle sparks/dust/death bursts, low-HP HUD pulse (`<= 30%`).
- **Diegetic enemy damage style:** enemies have **no HP bars**. Damage reads through hit flash, knockback/stagger, tint wear and cracks below 50% HP, particles, and death bursts. Player HP bar remains a temporary HUD placeholder.
- **HUD:** `CanvasLayer` under `Player` (`scenes/hud.tscn`) with HP bar/label, low-HP overlay; signal-driven.
- **World kit (`scenes/world/`):** `moving_platform.tscn`, `crumbling_platform.tscn`, `pressure_plate.tscn`, `lever_switch.tscn`, `sliding_gate.tscn` (signal-linked through `GameState` channels, optional persistence), `ability_pickup.tscn` (tall unskippable trigger; dash/roll/blessing/story-weapon/climbing-gear flags; double jump excluded), `death_zone.tscn` (1 HP pit fall back to last safe ledge), `checkpoint_shrine.tscn` (lantern glow, heal, save, "Saved" toast, rest restores rest-respawning flyers), `hidden_checkpoint.tscn` (invisible silent save point), `route_lantern.tscn` (small direction lantern marker).
- **Saves:** `SaveManager` autoload writes atomic JSON to `user://save_slot_0.json` (versioned schema, corrupt-file quarantine, refuses saves mid-transition/death). Persists scene, checkpoint, abilities, solved gates, cleared locked fights, max HP and settings.
- **Menus:** pause menu (`Esc`, pauses tree without touching `Engine.time_scale`), settings panel (Master/SFX/Music volume, Screen Shake, Stamina bar), title screen (Continue, New Game, Arena Shortcut, Settings, Quit).
- **Audio hooks:** `AudioManager` autoload exposes named SFX/music hooks (`light_swing`, `hit_light`, `hit_heavy`, `hurt`, `guard_break`, `enemy_die`, `jump`, `dash`, `roll`, `checkpoint`, `gate_open`, `boss_surge`, `blessing_break`, `ui_click`). Missing files are silent no-ops; drop `res://audio/sfx/<name>.wav|ogg|mp3` or `res://audio/music/<track>` in later. Bus volumes follow the Settings sliders.
- **Visual decoupling:** gameplay scripts talk only to `CharacterVisual` (`scripts/character_visual.gd`); swapping `ColorRect` placeholders for the future `Skeleton2D`/`AnimationPlayer` rig only replaces that component.
- **Physics layers:** `1 world`, `2 player`, `3 enemy`, `4 player_attack`, `5 enemy_hitbox`. Player body: layer 2 / mask 1 (world only). Enemy body: layer 4 / mask 1. Player hitbox: mask 4, layer 0. Enemy hitboxes: layer 16 / mask 2. Doorway/Trap: mask 2. World kit gates/platforms: layer 1.

---

## Scene Flow

```text
brother_house -> town_start <-> road_to_castle <-> monk_journey <-> monk_sanctum
	<-> scroll_test <-> castle_gate <-> castle_interior_test
	<-> boss_arena_test  (boss exit -> castle_interior_test)
castle_interior_test (VaultDoor, unlocked by boss victory) <-> empty_vault_end
```

- `scenes/castle_gate.tscn` stays the **F5 main scene** for a fast dev loop.
- `scenes/castle_interior_test.tscn` is the multi-tier showcase: checkpoint shrine, moving + crumbling platforms, void-pit teleport traps, plate/lever -> sliding gate alcove puzzle, breakable crates and all four regular enemy types.
- `scenes/world/brother_house.tscn` is the playable New Game opening house (letter, armory climbing gear, gated front door). `scenes/world/town_start.tscn`, `road_to_castle.tscn` (with the pit death zone and Gloamwing), `monk_journey.tscn`, `monk_sanctum.tscn`, `empty_vault_end.tscn` remain lightweight story-beat stubs (inherited from `scenes/base_room.tscn`).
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
| `player.tscn` | jump velocity/gravity, dash/roll speed/duration/cooldown, combo timings/damage/knockback/reach, heavy windup/reach, pogo bounce, i-frames, HP |
| `scenes/base_enemy.tscn` / enemy scenes | `max_hp`, `knockback_multiplier`, `contact_damage`, detection/attack ranges, telegraph timings, projectile fields |
| `boss_prototype.tscn` | `max_hp`, `phase2_hp`, `surge_trigger_hp`, phase thresholds, surge/telegraph timings, `BossPacing` (`visual_fps_step`, `attack_tempo_scale`, `tremor_amplitude`, `surge_enabled`) |
| `breakable_crate.tscn` | `max_hp`, `break_shake`, `break_hitstop` (`pickup_type` kept only for scene compatibility; never drops healing) |
| `scenes/world/*` | platform travel/speed/timings, crumbling shake/fall/respawn, plate `channel`/`latch`/`persistent`, lever `one_shot`, gate `open_offset`/`open_speed`, shrine `checkpoint_id`, hidden checkpoint `checkpoint_id`/`respawn_offset`, pickup `ability`/`color` |
| `scenes/hud.tscn` | bar widths, `low_hp_threshold` |
| `title_screen.tscn` / `settings_panel.tscn` | button flow, slider defaults come from `GameState` |

---

## Running & Verification
- Open the project in Godot 4.8 and press **F5** (main scene `castle_gate.tscn`).
- Headless invariant suite:
  ```powershell
  godot --headless --path . res://tests/test_vertical_slice.tscn
  ```
  Expected output: `VERTICAL_SLICE_TESTS_PASS` (exit code 0). Covers player, enemies (including CinderStalker light stagger), boss, world kit, SaveManager (including cleared-fight persistence), menus, doorway graph, vault unlock, AudioManager hooks, hidden checkpoints, monk_journey boundaries/lanterns, and Part 6 Step 1 (house opening, death zones, Gloamwing, ~6 fps boss pacing).
- Headless boot smoke:
  ```powershell
  godot --headless --path . --quit-after 120
  ```
- `--check-only --script res://...` parses a script in isolation, so scripts that reference autoloads (`GameState`, `SceneTransition`, `SaveManager`, `AudioManager`, `PauseMenu`) report "Identifier not found" there even when the project is clean; use the headless boot/test commands above as the real gate.

---

## Known Rough Edges / Assumptions
- **Greybox visuals only:** placeholder `ColorRect` and tilemap blocks; no art or audio files yet. `CharacterVisual` is the swap seam for the later bone rig; `AudioManager` hooks are silent no-ops until audio is added.
- **No audio assets yet:** the hook layer records events but plays nothing until files are placed under `res://audio/`.
- **Progression/healing are designer assumptions:** player starts with fists; weapon pickup 1 unlocks weapon/down-air, pickup 2 unlocks heavy, and story pickups unlock Dash/Roll/Blessing; healing only happens at shrines (never inside the boss arena); lethal damage auto-respawns at room entry, while arena deaths retry from the pre-arena shrine with the boss reset.
- **Stub rooms are lightweight placeholders** for story beats 1-5 and 8 (labels and pickups only, no dialogue system yet; the opening house uses a simple text panel). Beat 6 showcase and the boss arena are playable.
- **Opening house is a one-way start:** `brother_house.tscn` leads into `town_start.tscn`; there is no return doorway to the house. Letter read state is per-visit (climbing gear is saved).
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
