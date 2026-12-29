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
| Light Attack | `J` / `Left Mouse Button` | Fast strike, light knockback |
| Heavy Attack | `K` / `Right Mouse Button` | Brief wind-up, heavy knockback |
| Dash | `Shift` / `L` | Unlockable; ground or 1 mid-air burst |
| Roll | `C` / `Q` | Unlockable; grounded dodge with brief i-frames |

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
├── scenes/          # player, dummy_enemy, trap_hazard, doorway, scroll_test, castle_gate, test_room
├── scripts/         # player.gd, dummy_enemy.gd, trap_hazard.gd, doorway.gd, room_setup.gd, scene_transition.gd
├── GDD.md           # Spoiler-free Game Design Document & checklist
├── project.godot    # Project settings, physics layers & Input Map
└── README.md
```

---

## Roadmap
- [x] **Phase 1: Foundation** — Godot 4.8, Git repo, Input Map, Bone Rig & boss stutter approach locked
- [x] **Phase 2: Core Greybox** — 1080p scale, camera, crouch/dash/roll, `TileMapLayer` brush, `trap_hazard`, two-room transition
- [x] **Phase 2B: Combat Pass** — Physics layers, `AttackPivot`, Light/Heavy hitboxes, `dummy_enemy`
- [ ] **Phase 3A: World & Progression** — 6–8 room map, ability/item gates
- [ ] **Phase 3B: Enemies & Boss** — 3 enemy types (contact damage & per-enemy knockback), final boss *(Feb 6, 2027)*
- [ ] **Phase 4: Art, Audio & Release** — Castle kit, Krita rigs, audio, playtest, itch.io V1 *(Mar 6, 2027)*