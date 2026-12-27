# Godot 4 Built-In Shortcuts & Session Checklist
*Project: A Light Left Behind (Godot 4.8, GDScript, Compatibility Renderer, 1920 × 1080)*

This is a spoiler-free workflow reference you can drop straight into your project root alongside `GDD.md` and `README.md` (or fold into the workflow section of `GDD.md`).

---

## 1. Completed Today (Dec 27, 2026)
- [x] Finished and tested `res://scenes/scroll_test.tscn` (5760 px wide scrolling strip + background landmarks).
- [x] Set up the reusable 1-PNG **`TileMapLayer` greybox collision brush** (`res://assets/white_48.png` + `res://assets/greybox_tileset.tres`).
- [x] Added the **One-Way** Alternative Tile inside `greybox_tileset.tres` for jump-through ledges.
- [x] Built and tested reusable **`res://scenes/trap_hazard.tscn`** + **`res://scripts/trap_hazard.gd`** (`Area2D` root, `SafeRespawn` marker working).

---

## 2. Built-In Godot 4 Shortcuts (High-Leverage Time Savers)

### Level Layout & Environment
| Feature | What It Saves You From | How / When to Use |
| :--- | :--- | :--- |
| **`TileMap` Draw Tools** (Rectangle, Line, Bucket) | Building `StaticBody2D` walls by hand | Paint floors, walls, ceilings, and chasms in seconds on `WorldCollision` |
| **Alternative Tiles** | Extra PNGs for colors, slopes, or one-way ledges | Right-click your 1 white `48 × 48` tile → *Create an Alternative Tile* |
| **`TileMap` Patterns Tab** | Rebuilding repeated pillars, stairs, or doorways | Highlight a chunk in *Select* mode → drag to *Patterns* → stamp in 1 click |
| **Terrains (Auto-Tiling)** | Manually picking corner/edge bricks | Final tileset pass — brush one line and Godot caps the edges |
| **Auto Camera Limits** (`get_used_rect()`) | Typing `limit_left/right/top/bottom` per room | Built into `room_setup.gd` for rooms painted fully on `WorldCollision` |
| **Scene Inheritance** (*New Inherited Scene*) | Manually updating duplicated rooms or enemies | Make `base_room.tscn` / `base_enemy.tscn`; edits cascade to children |
| **`VisibleOnScreenEnabler2D`** | Writing distance-check code for off-screen AI | Drop under enemies/torches to auto-pause them while off-screen |

### Art, Lighting & Rigging (Zero Extra PNGs)
| Feature | What It Saves You From | How / When to Use |
| :--- | :--- | :--- |
| **`CanvasGroup` (`self_modulate.a`)** | Ugly dark overlapping limb joints when fading | Wrap your future `Skeleton2D` rig so Dash/Roll/ghost fades stay seamless |
| **`CanvasModulate` + `PointLight2D`** | Hand-painting dark rooms or glow PNGs | Tint the room dark once, then add `PointLight2D` with `New GradientTexture2D` (Radial) |
| **`NoiseTexture2D`** | Painting mist, shadow textures, or ash in Krita | Generate swirling fog/texture directly in the Inspector |
| **`Parallax2D`** (`Repeat Size` + `Autoscroll`) | Duplicating background strips or scrolling code | Draw 1 castle silhouette/mist strip and let Godot loop and drift it |
| **`CPUParticles2D`** | Hand-drawing dust motes, embers, or sparks | Lightweight VFX that runs cleanly on Compatibility renderer |
| **`RemoteTransform2D`** | Manual math to stick hitboxes/lights to bones | Attach to a hand/weapon bone to automatically move sword hitbox or torch light |

### Combat, Cutscenes, Code & Audio
| Feature | What It Saves You From | How / When to Use |
| :--- | :--- | :--- |
| **Named 2D Physics Layers** | Memorizing layer numbers `1`–`6` | *Project Settings → Layer Names → 2D Physics* (`world`, `player`, `enemy`, `player_hitbox`, `enemy_hitbox`, `traps`) |
| **`AnimationPlayer` Director** | Messy countdown timers in GDScript | Keyframe `CollisionShape2D.disabled`, `Camera2D.zoom`, flashes, SFX, and *Call Method* tracks |
| **Scene Unique Nodes (`%Name`)** | Breaking `$Path/To/Node` when reorganizing rigs | Right-click key nodes (e.g. `Camera2D`, `AttackPivot`) → *Access as Unique Name* |
| **Custom `Resource` (`.tres`) Cards** | Hardcoding stats and dialogue inside scripts | Use `extends Resource` + `@export` for enemy stats, dialogue, and pickup cards |
| **Live Tuning** | Stopping & pressing F6 repeatedly | *Debug → Synchronize Scene Changes* + *Synchronize Script Changes* (edit on `Local` tab) |
| **`AudioStreamRandomizer`** | Repetitive footsteps/slashes or randomizer code | Put 1–3 SFX takes inside it and turn up *Random Pitch* / *Random Volume Offset* |

---

## 3. Next Session Checklist (Dec 28, 2026)
- [ ] **Two-Room Doorway Transition (~15 min):**
  - Add `res://scripts/scene_transition.gd` as Autoload `SceneTransition`.
  - Build `res://scenes/doorway.tscn` (`Area2D`) + `res://scripts/doorway.gd`.
  - Add `res://scripts/room_setup.gd` (with built-in `get_used_rect()` auto camera limits).
  - Duplicate `scroll_test.tscn` → `castle_gate.tscn` and connect doorways with `FromApproach` / `FromCastle` markers.
- [ ] **Optional Boss Stutter Preview (~5 min):** Drop the 4 FPS slow-mo + tremor vs. 60+ FPS surge box into `castle_gate.tscn`.
- [ ] **Quick Quality-of-Life Setup (~2 min):** Turn on **Named 2D Physics Layers**, **`%Camera2D`** unique name, and **`Debug → Synchronize Scene/Script Changes`** before combat week.
- [ ] **Park for Later:** Dial out the camera "sponge" feel (drag margin / smoothing speed).