# Game Design Document — A Light Left Behind

*Last Updated: December 29, 2026*

## 1. Project Overview
- **Title:** *A Light Left Behind*
- **Genre:** 2D Side-View Action-Platformer **Mini-Vania**
- **Art Style:** Hand-Drawn 2D Cutout / Bone Rig (`Skeleton2D` + `AnimationPlayer`) *(currently in greybox prototype)*
- **Display Settings:** `1920 × 1080` (3× scale), `Canvas Items`, `Keep`, `Fractional`, `Linear Mipmap`
- **Target Scope:** 6–8 interconnected rooms, ability-gated progression, 3 regular enemy types, 1 final boss
- **Target Platform:** PC / Laptop (itch.io V1)

## 2. Tech Stack
- **Engine:** Godot 4.8 (GDScript, Compatibility renderer)
- **Version Control:** Git + GitHub / GitHub Desktop
- **Art (Phase 4):** Krita (layered limb painting) + Godot `Skeleton2D` / `Bone2D` / `AnimationPlayer`
- **Audio (Phase 4):** Audacity + Foley/SFX packs; Waveform Free / LMMS / Bosca Ceoil Blue

## 3. Controls & Abilities
- `move_left` / `move_right` — `A`/`D` or Arrow Keys
- `jump` — `Space` (optional `W` / `Up`) — coyote time, jump buffer, variable jump height
- `crouch` — `S` / `Down`
- `light_attack` — `J` / `Left Mouse Button` (`1` dmg, fast, light knockback)
- `heavy_attack` — `K` / `Right Mouse Button` (`3` dmg, wind-up, heavy knockback)
- `dash` — `Shift` / `L` (horizontal burst, works mid-air; cancels Roll & Attack)
- `roll` — `C` / `Q` (grounded dodge with brief i-frames; cancels Attack)

## 4. Greybox Structure & Assets
- **Tileset:** `res://assets/white_48.png` + `res://assets/greybox_tileset.tres` (including one-way ledge tile)
- **Reusable Prefabs:** `trap_hazard.tscn`, `doorway.tscn`, `dummy_enemy.tscn`, `SceneTransition` autoload, `room_setup.gd`
- **Current Connected Rooms:** `scroll_test.tscn` ↔ `castle_gate.tscn`

## 5. Combat System & Design Notes
- **Physics Layers:** `1: world`, `2: player`, `3: enemy`, `4: player_attack` (Layer `5: enemy_hitbox` planned for contact damage)
- **Combat Loop:** `AttackPivot` + `Hitbox` (`Area2D`, Mask `3`), Light/Heavy swings, knockback + white hit-flash on `DummyEnemy`
- **Planned Combat Additions:**
  - **Enemy Contact Damage:** `Area2D` hurtbox/hitbox check respecting Roll i-frames, plus brief post-hit invulnerability and knockback.
  - **Per-Enemy Knockback:** `@export var knockback_multiplier := 1.0` per enemy type so light/heavy swings feel distinct across foes.
- **Boss Mechanic:** Deliberate **Slow Motion + Frame Skipping** suppression contrasted against smooth 60 FPS strikes (timer-driven hitboxes).

## 6. Roadmap & Milestones
- [x] **Phase 1: Foundation** — Godot 4.8 + Git, Input Map, art/rig pipeline locked
- [x] **Phase 2: Core Greybox** — 1080p scale, camera, crouch/dash/roll, tileset brush, trap hazard, two-room doorway
- [x] **Phase 2B: Combat Pass** — Physics layers, `AttackPivot`, Light/Heavy attacks, `dummy_enemy.tscn`
- [ ] **Phase 3A: World & Progression** — 6–8 room Excalidraw map, room layouts, progression gates
- [ ] **Phase 3B: Enemies & Boss** — 3 enemy types (contact damage + knockback multipliers), final boss *(Greybox Lock: Feb 6, 2027)*
- [ ] **Phase 4: Art, Audio & Release** — Modular castle kit, Krita rigs, SFX/music, playtests, itch.io V1 *(Target: Mar 6, 2027)*