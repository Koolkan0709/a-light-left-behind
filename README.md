# A Light Left Behind

A dark, atmospheric 2D side-view action-platformer built in **Godot 4.8**.

A lone human journeys across a mythical world toward a sealed, decaying castle—searching to rescue someone behind a silent, monstrous guardian. Tight traversal and deliberate melee combat are built greybox-first before art and audio.

Spoiler warning: this repository's commit history contains story spoilers.

> **Note:** This repository stays spoiler-free. This README is the current description of the project; the design document is kept outside the repository.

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

Down-air attack pogo-bounces off enemies and bounces once per swing (requires a weapon); pogoing a Gloamwing also resets the air dash. The player starts with fists; weapon pickup 1 unlocks weapon attacks and down-air, and weapon pickup 2 unlocks heavy attack. Dash, Roll and Blessing are also collected from story pickups; the Blessing is a story flag and never saves you from damage. Sandbox test scenes opt into all abilities; `castle_interior_test` and `boss_arena_test` follow normal run unlocks during play and only grant all abilities when run directly with F6 or via the title screen Arena shortcut.

---

## Current Features (Greybox Alpha Slice)

- **Player vitals & feel:** HP (`max_hp = 6`), hurt i-frames 0.65 s, hurt stun + knockback, roll-only dodge i-frames (dash never dodges and enemy contact hurts during both), death -> fades -> auto-respawn at room entry/checkpoint, carried HP across rooms. Health is saved the moment it changes, so Continue resumes with the health you left with (a death counts as full; saves without a stored value start full). New Game and Arena Shortcut begin at full health.
- **Opening (New Game):** starts inside the younger brother's house (`brother_house.tscn`). Read the letter under the front door with `E`, then take the climbing gear from the armory with `E` to unlock Wall Slide + Wall Jump (saved as the `climbing_gear` ability). The front door stays locked until both are done, then opens into `town_start.tscn`; older saves without the flag keep wall jump.
- **Death zones:** visible pit hazards (`death_zone.tscn`: dark void + red spikes) cost exactly 1 HP, bypass i-frames, and return the player to their last stable ledge (moving and crumbling platforms never count as safe, nor does a spot within `safe_ledge_margin` of a pit). At 0 HP the fall is a normal death. A pit death zone and the new flyer are placed in `road_to_castle.tscn`.
- **Path clarity (`monk_journey.tscn`):** solid boundary walls, ceiling and floor close the level edges, plus wall breaks that stop single-wall climbs around the route without blocking shafts, the shortcut, traps or death zones. Small lantern markers (`route_lantern.tscn`) show non-obvious next directions: first shaft bottom, Ledge F exit, mid ledge to H2, U2 drop, Exit Ledge 2, J3 left edge, shaft 6 base and Exit Ledge 3. Other tilemap rooms are already enclosed by their wall tiles.
- **Hidden checkpoints:** invisible `hidden_checkpoint.tscn` areas save the respawn point on touch with no message and no healing. Three are placed in `monk_journey.tscn`, about every three sections: on Exit Ledge 1 after Fight 1 (`MonkHidden1`), on Exit Ledge 2 after Fight 2 (`MonkHidden2`), and on L1 above the shaft 6 climb (`MonkHidden3`). They sit on solid ledges, never inside a locked fight, over a pit, or on moving/crumbling platforms. Locked fights that were cleared stay cleared after death/reload and are saved with the checkpoint; their enemies are simply absent when the room loads (no sparks or death sounds). The boss retry shrine works as before.
- **Locked fights (`locked_fight.gd`):** gates close when the player steps into the trigger and open when every enemy is dead. The triggers sit inside the gate line, so a gate never closes on the player. Failsafe: an enemy that ends up outside the gates (lured out before the fight, or shoved out by a closing gate) is put back at its post after `stray_grace` (`0.6 s`), so a fight can always be finished.
- **Combat:** starts with fists; weapon pickup 1 unlocks light/air/down-air attacks, pickup 2 unlocks heavy; 3-hit light combo (`[1, 1, 2]` damage), 0.30 s heavy windup, input buffering, per-swing anti-double-hit list, directional air attack + pogo bounce, a short recoil on the player when a sideways hit lands (`light_recoil_speed`, `heavy_recoil_speed`), one air dash per airtime, crouch ceiling safety, facing can turn during attack cooldown and the next attack uses the newly held direction. Dash/roll always go in the direction held when triggered (facing only if no direction is held). Horizontal reach: light center `64 / 68 / 77 px` and heavy center `70 px` (front edges `94 / 98 / 107 px` and `106 px`); `PatrolEnemy` normal front attack triggers at `78 px` with a `54 px` front edge, leaving a `40 px` light-1 reach gap. Down-air has its own already-vertical visual and attack visual nodes have physics interpolation disabled (never rotated through an angle).
- **Stagger & knockback:** light attacks stagger/knock back `PatrolEnemy`, and give `CinderStalker` a short stagger (60% of its normal stagger time) with no knockback; heavy staggers only `PatrolEnemy`, `CinderStalker` (unchanged 1.7x stagger time) and `PallidCantor`; `IronPenitent` and the boss never stagger or get knocked back (front heavy still breaks IronPenitent's guard).
- **Enemies:** durable `DummyEnemy` (training), `PatrolEnemy` (FSM with wall/ledge probes; airborne near/above players within `112.5 px` horizontally and `210 px` above trigger a 0.35 s wind-up curved overhead arc swing with `66 px` radius whose hitbox follows the visible arc), plus four invented archetypes: `CinderStalker` (agile pouncer), `PallidCantor` (ranged caster with deflectable bolts, `max_hp = 8`), `IronPenitent` (208 px armored slammer, heavy/rear guard break), and `Gloamwing` (hovering cliff flyer: hovers, telegraphs with compressed tinted pose, then swoops; contact hurts, only heavy hits stagger it, down-air pogo bounces off it and resets air dash, stays dead until a shrine rest or room reload). All pause off-screen via `VisibleOnScreenEnabler2D`; all stats are `@export` knobs.
- **The Guardian (boss, `boss_prototype.tscn`):** `max_hp = 60`, immovable, never staggered or knocked back. It hops, vaults over the player and leaps around the arena, and uses six attacks. Every attack has a visible tell (marked in the world, and drawn above the darkness later in the fight) and a recovery window:
  1. **Chain Lunge** — a chain is thrown along a marked lane (crouch, jump or roll it), sticks, then the Guardian drags itself down the marked path (roll through it or get past the chain's end).
  2. **Leaping Slam** — leaps onto a marked landing zone; two shockwaves run along the floor (jump them).
  3. **Chain Sweep** — a low sweep to jump; in phase 2 a high return sweep follows, which a grounded player is safe from.
  4. **Dark Orbs** — 3 slow homing orbs (4 in phase 2); a timed attack sends one back for `2` damage.
  5. **Shadow Pillars** — a mark follows the player, locks, then a pillar erupts; 3 in a row (5 in phase 2). Keep moving. Pillars grow to reach a player hanging on a wall.
  6. **Falling Chains** — phase 2 only, and always its opening move: two waves of marked columns drop from the ceiling; the second wave falls in the gaps of the first.
  - **Phases:** phase 1 uses one attack at a time. Phase 2 starts at `30 HP`, runs faster and chains two attacks, ending each chain **exhausted** for `1.6 s` (hits deal `+1`). At `21 HP` it surges once per attempt: an arena-wide, undodgeable dark-power strike sets player HP to `1`, never kills, gives `2 s` of immunity and darkens the room to a small circle of light around the player for the rest of the fight. The Guardian leaps to the far side and waits before it attacks again, and everything cast before the surge is cleared, so nothing can land right after it.
  - **Stutter:** only the boss stutters: `~6 fps` stepped poses, strong tremor and flashing chains, with its own clock at half speed (`Engine.time_scale` is never touched). While the player is at `1 HP` its tells run 25% longer (`falter_tell_scale`).
  - **Fairness rules:** body contact hurts for `1`, but its contact core is narrower than the body and roll i-frames last `0.12 s` longer against contact, so a roll passes through. The slam's landing replaces contact damage. With its back to a wall it vaults over the player instead of hopping through them, and it backs off a cornered player. Dash never dodges.
  - **In the dark:** attack tells, marked columns, projectiles and the Guardian's glowing visor are drawn above the darkness. The light circle is measured in canvas units, so it stays on the player at any window size.
  - **Presentation:** the title shows on waking and fades after `4.5 s` (`title_hold_time`, `0` keeps it up). The camera leans toward the Guardian so both stay in view. The exit opens `1.4 s` after victory.
  - **Arena (`boss_arena_test.tscn`):** `2400 x 840` px. Walls sit exactly on the camera limits and the floor is in view.
- **Breakables & VFX:** `breakable_crate.tscn` (no healing drops) and reusable `VfxHelper` particle bursts. Healing happens only at shrines.
- **Traps:** `trap_hazard.tscn` hurts on entry and again each time hurt i-frames run out while the player is still inside it (knockback mode), or fades and moves the player to a marker (teleport mode). `FallingBlock.phase_offset` delays a block's first drop so neighbouring blocks fall out of step.
- **Healing & arena retry:** only `checkpoint_shrine.tscn` restores HP; crates/orbs/other pickups never heal. Healing is disabled inside `boss_arena_test.tscn`; dying in the arena retries from the pre-arena `CastleShrine` at full HP with the Guardian reset to dormant at `60 HP`.
- **Feedback:** light/heavy hit-stop (single owner `SceneTransition`, real-time restore to `1.0`), trauma screen shake (scaled by Settings), hit flash, knockback/stagger, particle sparks/dust/death bursts, low-HP HUD pulse (`<= 30%`).
- **Diegetic enemy damage style:** enemies have **no HP bars**. Damage reads through hit flash, knockback/stagger, tint wear and cracks below 50% HP, particles, and death bursts. Player HP bar remains a temporary HUD placeholder.
- **HUD:** `CanvasLayer` under `Player` (`scenes/hud.tscn`) with HP bar/label, low-HP overlay; signal-driven.
- **World kit (`scenes/world/`):** `moving_platform.tscn`, `crumbling_platform.tscn`, `pressure_plate.tscn`, `lever_switch.tscn`, `sliding_gate.tscn` (signal-linked through `GameState` channels, optional persistence), `ability_pickup.tscn` (tall unskippable trigger; dash/roll/blessing/story-weapon/climbing-gear flags; double jump excluded), `death_zone.tscn` (1 HP pit fall back to last safe ledge), `checkpoint_shrine.tscn` (lantern glow, heal, save, "Saved" toast, rest restores rest-respawning flyers), `hidden_checkpoint.tscn` (invisible silent save point), `route_lantern.tscn` (small direction lantern marker).
- **Saves:** `SaveManager` autoload writes atomic JSON to `user://save_slot_0.json` (versioned schema, corrupt-file quarantine, refuses saves mid-transition/death or during a sandbox shortcut). The Arena Shortcut is a sandbox and never reads or writes the save slot; its shrines and checkpoints are inert, and returning to the title clears the sandbox flag. Persists scene, checkpoint, abilities, solved gates, cleared locked fights and max HP. Settings (volumes, screen shake) are written to their own file, `user://settings.json`, the moment they change and are loaded at startup, so they apply from the title screen and survive quitting without reaching a checkpoint. Saves made before that file existed still restore their volumes.
- **Menus:** pause menu (`Esc`, pauses tree without touching `Engine.time_scale`), settings panel (Master/SFX/Music volume, Screen Shake), title screen (Continue, New Game, Arena Shortcut, Settings, Quit).
- **Audio:** every `AudioManager` hook has an original sound under `res://audio/sfx/<name>.wav` (26 effects: `light_swing`, `hit_light`, `hit_heavy`, `hurt`, `guard_break`, `enemy_die`, `jump`, `dash`, `roll`, `checkpoint`, `gate_open`, `boss_surge`, `blessing_break`, `ui_click`, plus the Guardian's `boss_wake`, `boss_tell`, `boss_leap`, `boss_slam`, `boss_chain`, `boss_sweep`, `boss_orb`, `boss_pillar`, `boss_chain_drop`, `boss_exhaust`, `boss_die` and `deflect`). Five looping music tracks live under `res://audio/music/`: `title` (title screen, the opening house, the sanctum), `exploration` (default for rooms), `climb` (the monk climb), `boss_phase1` and `boss_phase2`. A room picks its track with `music_track` on its root node (`""` = silence; the boss arena is silent until the Guardian wakes, and the vault is silent). A track that is already playing carries on across a doorway. The Guardian starts `boss_phase1` on waking, switches to `boss_phase2` at phase 2 and stops the music when it dies. All audio is synthesised from scratch by `tools/audio/make_audio.py` (no samples); edit that script and run it to change a sound. A missing file is still a silent no-op. Bus volumes follow the Settings sliders.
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

- **F5 opens the title screen** (`scenes/title_screen.tscn` is the main scene). Use F6 to run the open room directly.
- `scenes/castle_interior_test.tscn` is the multi-tier showcase: checkpoint shrine, moving + crumbling platforms, void-pit teleport traps, plate/lever -> sliding gate alcove puzzle, breakable crates and all four regular enemy types.
- `scenes/world/brother_house.tscn` is the playable New Game opening house (letter, armory climbing gear, gated front door). `scenes/world/town_start.tscn`, `road_to_castle.tscn` (with the pit death zone and Gloamwing), `monk_journey.tscn`, `monk_sanctum.tscn`, `empty_vault_end.tscn` remain lightweight story-beat stubs (inherited from `scenes/base_room.tscn`).
- Every room's camera stops below its floor, so the ground under the player is always on screen (`base_room.tscn` sets `limit_bottom = 96`).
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
├── audio/           # sfx/<hook>.wav and music/<track>.ogg (all generated by tools/audio/make_audio.py)
├── scenes/          # player, hud, enemies, boss, breakables, trap, doorway, rooms
│   └── world/       # parkour/puzzle kit prefabs + Beat 1-4/8 stub rooms
├── scripts/         # player, combat, enemies, boss, game_state, save_manager, audio_manager, UI scripts
├── tools/           # audio/make_audio.py: regenerates every sound and music loop (Python + numpy/scipy + ffmpeg)
├── tests/           # test_vertical_slice (invariant suite), test_boss_guardian (boss suite), test_world_flow (doorways, respawns, saves), bots/ (test-only player bot)
├── AGENTS.md        # Rules for AI coding agents working in this repository
├── AI_PROGRESS.md   # Archived log of the first passes (historical, not current)
├── OVERNIGHT_REPORT.md  # Archived report of the first alpha pass (historical, not current)
└── README.md        # Current description of the project
```

---

## Tuning Guide (`@export` knobs)

All gameplay values live as `@export` properties in the Inspector:

| Location | Knobs |
| --- | --- |
| `player.tscn` | jump velocity/gravity, dash/roll speed/duration/cooldown, combo timings/damage/knockback/reach, heavy windup/reach, pogo bounce, i-frames, HP |
| `scenes/base_enemy.tscn` / enemy scenes | `max_hp`, `knockback_multiplier`, `contact_damage`, detection/attack ranges, telegraph timings, projectile fields |
| `boss_prototype.tscn` | `max_hp`, `phase2_hp`, `surge_trigger_hp`; one Inspector group per attack (`1. Chain Lunge` … `6. Falling Chains`) with tell, reach, damage and recovery; `Rhythm`, `Movement`, `Surge`, `Phase 2`, `Fairness`, `Camera`; `ai_seed` (repeatable attack order), `ai_enabled`; `music_phase1` / `music_phase2`; `BossPacing` (`visual_fps_step`, `attack_tempo_scale`, `tremor_amplitude`, `surge_enabled`). Tell and recovery times are in boss-clock seconds: x2 in real time in phase 1, x1.33 in phase 2. |
| `breakable_crate.tscn` | `max_hp`, `break_shake`, `break_hitstop` (`pickup_type` kept only for scene compatibility; never drops healing) |
| `scenes/world/*` | platform travel/speed/timings, crumbling shake/fall/respawn, plate `channel`/`latch`/`persistent`, lever `one_shot`, gate `open_offset`/`open_speed`, shrine `checkpoint_id`, hidden checkpoint `checkpoint_id`/`respawn_offset`, pickup `ability`/`color` |
| `scenes/hud.tscn` | bar widths, `low_hp_threshold` |
| `title_screen.tscn` / `settings_panel.tscn` | button flow, slider defaults come from `GameState` |
| Room root nodes (`room_setup.gd`) | camera limits, `music_track`, arena retry target, `healing_disabled` |

---

## Running & Verification
- Open the project in Godot 4.8 and press **F5** (main scene: the title screen).
- Headless invariant suite:
  ```powershell
  godot --headless --path . res://tests/test_vertical_slice.tscn
  ```
  Expected output: `VERTICAL_SLICE_TESTS_PASS` (exit code 0). Covers player, enemies (including CinderStalker light stagger), boss, world kit, SaveManager (including cleared-fight persistence), menus, doorway graph, vault unlock, AudioManager hooks, hidden checkpoints, monk_journey boundaries/lanterns, and Part 6 Step 1 (house opening, death zones, Gloamwing, ~6 fps boss pacing).
- Guardian boss suite (every attack, the surge, fairness rules, plus six whole fights played by a test bot):
  ```powershell
  godot --headless --fixed-fps 60 --path . res://tests/test_boss_guardian.tscn
  ```
  Expected output: `BOSS_GUARDIAN_TESTS_PASS` (exit code 0). `--fixed-fps 60` only lets it run faster than real time (a few seconds); without it the same checks take several minutes.
- World flow suite (starting from the title, every doorway with real room changes, checkpoint and hidden-checkpoint respawns, locked fights, the boss retry, Arena Shortcut save isolation, pit falls, traps, saved settings, monk climb boundaries):
  ```powershell
  godot --headless --path . res://tests/test_world_flow.tscn
  ```
  Expected output: `WORLD_FLOW_TESTS_PASS` (exit code 0), about half a minute. It uses its own save and settings files and never touches yours.
- On a fresh copy run `godot --headless --path . --import` once before the suites.
- Headless boot smoke:
  ```powershell
  godot --headless --path . --quit-after 120
  ```
  It should show no script errors. It ends with a notice that `title.ogg` was "still in use at exit": the headless audio driver is cut off while the title music plays, which is harmless.
- `--check-only --script res://...` parses a script in isolation, so scripts that reference autoloads (`GameState`, `SceneTransition`, `SaveManager`, `AudioManager`, `PauseMenu`) report "Identifier not found" there even when the project is clean; use the headless boot/test commands above as the real gate.

---

## Known Rough Edges / Assumptions
- **Greybox visuals only:** placeholder `ColorRect` and tilemap blocks; no art yet. `CharacterVisual` is the swap seam for the later bone rig.
- **Audio is a first pass:** every sound and track was generated by script and checked by measurement (levels, clean loop points, no clipping) and by playing it through the game's hooks in tests. It has not yet been judged by ear. Regular enemies have no attack sounds of their own yet (only hit and death sounds), and there are no footsteps or ambience.
- **Progression/healing are designer assumptions:** player starts with fists; weapon pickup 1 unlocks weapon/down-air, pickup 2 unlocks heavy, and story pickups unlock Dash/Roll (the Blessing pickup is story only and has no gameplay effect); healing only happens at shrines (never inside the boss arena); lethal damage auto-respawns at room entry, while arena deaths retry from the pre-arena shrine with the boss reset.
- **Stub rooms are lightweight placeholders** for story beats 1-5 and 8 (labels and pickups only, no dialogue system yet; the opening house uses a simple text panel). Beat 6 showcase and the boss arena are playable.
- **Opening house is a one-way start:** `brother_house.tscn` leads into `town_start.tscn`; there is no return doorway to the house. Letter read state is per-visit (climbing gear is saved).
- **Patroller AI is ground-only** (wall/ledge probes, no jumping or pathfinding); other regular enemies add their own movement patterns.
- **The Guardian is greybox:** its six attacks, phases and surge are in and tested, but it is still drawn with placeholder shapes, and its difficulty has only been judged by a test bot, not yet by a person.
- **Vault door** stays locked until the `boss_defeated` channel is set by defeating the Guardian in the same save/session.
- **Dummy respawns at its spawn point** after 1.6 s; a player standing on it when it returns can take contact damage from `DummyEnemy2`.
- **No enemy HP bars by design** (diegetic damage feedback only); the player HP bar is a temporary placeholder.
- **Pause menu** is an autoload scene toggled with `Esc`; it cancels hit-stop through `SceneTransition` and never writes `Engine.time_scale` directly.

---

## Roadmap
- [x] **Phase 1: Foundation** — Godot 4.8, Git repo, Input Map, Bone Rig & boss stutter approach locked
- [x] **Phase 2: Core Greybox** — 1080p scale, camera, crouch/dash/roll, `TileMapLayer` brush, `trap_hazard`, two-room transition
- [x] **Phase 2B: Combat Pass** — Physics layers, `AttackPivot`, Light/Heavy hitboxes, `dummy_enemy`
- [x] **Vertical Slice Pass (Greybox)** — player vitals/i-frames/feedback, HUD, durable dummy + contact damage, patrolling melee enemy with ledge safety, hazard damage/teleport modes, seamless fade room flow + death/respawn checkpoints
- [x] **Alpha Slice (Overnight Phases A-G, Greybox)** — diegetic enemy damage, combo/pogo/air dash, 3 enemy archetypes, Guardian boss prototype, world kit + checkpoints + SaveManager + pause/settings/title UI, Beat 1-8 room backbone, AudioManager hooks
- [ ] **Phase 3A: World & Progression** — final room layouts, progression gates, dialogue/narrative beats
- [ ] **Phase 3B: Enemies & Boss** — final balance and boss tuning *(Feb 6, 2027)*
- [ ] **Phase 4: Art, Audio & Release** — Castle kit, Krita rigs, audio assets, playtest, itch.io V1 *(Mar 6, 2027)*
