# A Light Left Behind

A dark, atmospheric 2D side-view action-platformer (**Mini-Vania**) built in **Godot 4.8**.

A lone human journeys across a mythical world toward a sealed, decaying castle—searching to rescue someone behind a silent, monstrous guardian. Tight traversal and deliberate melee combat are built greybox-first before art and audio.

> **Note:** This repository stays spoiler-free. See `GDD.md` for design specs and roadmap details.

---

## Controls

| Action | Key / Mouse Binding | Notes |
| --- | --- | --- |
| Move Left / Right | `A` / `D` or `Left` / `Right` | Tight acceleration & deceleration |
| Jump | `Space` *(optional: `W` / `Up`)* | Coyote time, jump buffer, variable height |
| Crouch | `S` / `Down` | Lowers hitbox |
| Light Attack | `J` / `Left Mouse Button` | Fast strike, light knockback, free (0 stamina) |
| Heavy Attack | `K` / `Right Mouse Button` | 0.15 s wind-up, heavy knockback, 25 stamina |
| Dash | `Shift` / `L` | Ground or 1 mid-air burst, 18 stamina, cancels Roll/Attack |
| Roll | `C` / `Q` | Grounded dodge with brief i-frames + low hitbox, 18 stamina |

---

## Vertical Slice Features (Greybox)

- **Player vitals & feel:** HP (`max_hp = 6`), stamina (`max_stamina = 100`, regen 28/s after 0.55 s delay), hurt i-frames 0.65 s, hurt stun + knockback, roll/dash i-frames, death -> brief delay -> fade -> auto-respawn.
- **Combat feedback:** attack facing locked per swing, per-swing anti-double-hit list, light/heavy hit-stop (single owner, real-time restore to `1.0`), trauma-based micro screen shake, white hit flash, hurt blink/flash, low-HP HUD pulse (`<= 30%`).
- **Diegetic enemy damage style:** enemies have **no HP bars**. Damage reads through hit flash, knockback/stagger, tint wear and cracks below 50% HP, particles, and death bursts. Player HP/stamina bars remain temporary HUD placeholders.
- **HUD:** `CanvasLayer` under `Player` (`scenes/hud.tscn`) with HP bar/label, stamina bar, subtle low-HP overlay; signal-driven (no polling when idle).
- **Durable Dummy (`dummy_enemy.tscn`):** 5 HP, knockback multiplier `1.0`, exported `contact_damage` (0 by default; `DummyEnemy2` in `castle_gate.tscn` has `1`, the other two are safe training targets), hides on death and respawns at spawn point after 1.6 s.
- **Patrolling melee enemy (`patrol_enemy.tscn`):** `IDLE -> PATROL -> CHASE -> TELEGRAPH -> ATTACK -> RECOVER`, plus `STAGGER` (hit interrupts telegraph/attack) and `DEAD`. 4 HP, knockback multiplier `0.7`, 2 damage, wall + ledge ray probes (will not walk into walls, off ledges, or treat floating one-way platforms overhead as walls). One in `castle_gate.tscn`; two in `scroll_test.tscn` (one on flat floor, one on the raised pillar to exercise ledge turns).
- **Hazard (`trap_hazard.tscn`):** exported `mode` — `DAMAGE_KNOCKBACK` (default: 2 damage + directional knockback + i-frames) or `DAMAGE_TELEPORT` (same damage + brief fade/teleport to optional `respawn_marker`). `scroll_test.tscn` trap keeps `respawn_marker = ../SafeRespawn` wired for the teleport mode.
- **Room flow (`SceneTransition` autoload):** fades both ways, busy guard, uid->path resolution, carried HP/stamina across rooms, HP/stamina restored on death, `entry_spawn_id` checkpoint. `room_setup.gd` consumes the spawn marker and falls back to `SafeRespawn` when present (initial `castle_gate.tscn` boot + death respawn use `SafeRespawn`; entering through a doorway respawns at that room's entry marker). `doorway.gd` ignores busy/dead players.
- **Visual decoupling:** gameplay scripts talk only to `CharacterVisual` (`scripts/character_visual.gd`); swapping `ColorRect` placeholders for the future `Skeleton2D`/`AnimationPlayer` rig only replaces that component.
- **Physics layers:** `1 world`, `2 player`, `3 enemy`, `4 player_attack`, `5 enemy_hitbox`. Player body: layer 2 / mask 1 (world only). Enemy body: layer 4 / mask 1. Player hitbox: mask 4, layer 0. Enemy hitboxes (Dummy `ContactHitbox`, Patrol `AttackHitbox`): layer 16 / mask 2. Doorway/Trap: mask 2.
- **Tuning:** all numbers above are `@export` values in the inspector on `player.tscn`, `dummy_enemy.tscn`, `patrol_enemy.tscn`, `trap_hazard.tscn`.

---

## Tech Stack
- **Engine:** Godot 4.8 (GDScript, **Compatibility** renderer, `1920 × 1080` / 3× scale)
- **Version Control:** Git + GitHub / GitHub Desktop
- **Art (Phase 4):** Krita + Godot `Skeleton2D` / `Bone2D` / `AnimationPlayer`
- **Audio (Phase 4):** Audacity + Foley/SFX; Waveform Free / LMMS / Bosca Ceoil Blue

---

## Project Structure
```text
.
├── assets/          # Greybox tile assets (white_48.png, greybox_tileset.tres); final art in Phase 4
├── scenes/          # player (+hud), dummy_enemy, patrol_enemy, trap_hazard, doorway, scroll_test, castle_gate, test_room
├── scripts/         # player, character_visual, camera_feedback, enemy_base, dummy_enemy, patrol_enemy, hud,
│                    # doorway, room_setup, scene_transition, trap_hazard
├── tests/           # test_vertical_slice.tscn/.gd — headless contract smoke check
├── GDD.md           # Spoiler-free Game Design Document & checklist
├── project.godot    # Project settings, physics layers & Input Map
├── AI_PROGRESS.md   # Pass-by-pass implementation/verification log
└── README.md
```

---

## Running & Verification
- Open the project in Godot 4.8; main scene is `castle_gate.tscn` (`scroll_test.tscn` ↔ `castle_gate.tscn` loop via doorways).
- Headless self-check:
  ```powershell
  godot --headless --path . res://tests/test_vertical_slice.tscn
  ```
  Expected output: `VERTICAL_SLICE_TESTS_PASS` (exit code 0).

---

## Known Rough Edges / Assumptions (GDD was silent on these)
- **Stamina & hazard/death rules are designer assumptions:** GDD has no resource; defaults are light 0 / heavy 25 / dash 18 / roll 18, regen 28/s after 0.55 s. Trap defaults to damage + knockback (not old teleport-only); lethal trap uses normal death/respawn. Death auto-respawns at room entry after 0.9 s + fades (no death menu, no mid-room checkpoints). All values are exported for tuning.
- **Greybox visuals only:** no art/audio yet; placeholder `ColorRect`s only. `CharacterVisual` is the swap seam for the later bone rig.
- **`test_room.tscn`** remains a standalone legacy sandbox (no `room_setup.gd`/doorway); the connected GDD loop is `scroll_test.tscn` ↔ `castle_gate.tscn`.
- **Patroller AI is ground-only:** ray probes stop at walls/ledges and it cannot jump or path around geometry; if blocked during chase it waits/stops rather than pathfinding. No off-screen sleep/deactivation yet (fine for two small rooms).
- **Dummy respawn is at spawn point after 1.6 s**; a player standing on the spawn point when it returns can be contact-damaged by `DummyEnemy2` (i-frames still apply).
- **No enemy HP bars by design** (diegetic damage feedback only); player HP/stamina bars are temporary placeholders.
- **No audio yet** (Phase 4) and timing feel (hit-stop/shake values) is tuned only by greybox playtests.

---

## Roadmap
- [x] **Phase 1: Foundation** — Godot 4.8, Git repo, Input Map, Bone Rig & boss stutter approach locked
- [x] **Phase 2: Core Greybox** — 1080p scale, camera, crouch/dash/roll, `TileMapLayer` brush, `trap_hazard`, two-room transition
- [x] **Phase 2B: Combat Pass** — Physics layers, `AttackPivot`, Light/Heavy hitboxes, `dummy_enemy`
- [x] **Vertical Slice Pass (Greybox)** — player vitals/stamina/i-frames/feedback, HUD, durable dummy + contact damage, patrolling melee enemy with ledge safety, hazard damage/teleport modes, seamless fade room flow + death/respawn checkpoints
- [ ] **Phase 3A: World & Progression** — 6–8 room map, ability/item gates
- [ ] **Phase 3B: Enemies & Boss** — 3 enemy types (contact damage & per-enemy knockback), final boss *(Feb 6, 2027)*
- [ ] **Phase 4: Art, Audio & Release** — Castle kit, Krita rigs, audio, playtest, itch.io V1 *(Mar 6, 2027)*
