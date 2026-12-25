# Game Design Document — *A Light Left Behind*

> **Public Repo Note:** Major story twists and endgame reveals are intentionally omitted from this public version.

## 1. Project Overview & Pillars

* **Title:** *A Light Left Behind*
* **Genre:** 2D Side-View Action-Platformer **Mini-Vania**
* **Perspective:** 2D Side-Scroller
* **Art & Animation (Locked):** Hand-Drawn 2D Cutout / Bone Rig (`Skeleton2D` + `Bone2D` + `AnimationPlayer`, painted in Krita) at **`1920 × 1080`** (`Canvas Items`, `Keep`, `Fractional`, `Linear Mipmap`). *(Greybox prototype uses plain rectangles/tiles first.)*
* **Player Mode:** Single-Player
* **Target Platform:** PC / Laptop (initial release on itch.io)
* **Target Scope:** 1–3 months for a tight, playable 6–8 interconnected room experience
* **Core Vibe:** Dark, tragic, atmospheric (*Hollow Knight*–style tight movement & combat feel)

## 2. Tech Stack

* **Engine:** Godot 4.8 (GDScript, Compatibility renderer)
* **Version Control:** Git + GitHub / GitHub Desktop
* **Art (Phase 4):** Krita (bone-rig limb splitting & modular environment pieces)
* **Audio (Phase 4):** Audacity + free Foley/SFX packs; Waveform Free / LMMS / Bosca Ceoil Blue

## 3. Premise & World Flow

* **Hook:** A lone mercenary receives an anonymous call claiming his missing older brother is captured inside a fallen kingdom's castle.
* **High-Level Structure:**
  1. **Town Departure:** Gather gear and head out on the road.
  2. **The Old Sage:** Learn of the dark force guarding the castle and the need to seek **"The Pure One"**, a monk.
  3. **Journey To & From the Monk:** Primary combat section; unlock **Dash** along the path.
  4. **The Pure One:** Earn a protective **Blessing** and complete a minigame to unlock **Roll**.
  5. **The Castle Approach & Interior:** Navigate hazards, parkour, and light puzzles to reach a barricaded grand hall.
  6. **Final Confrontation:** Face the massive guardian inside the hall.

## 4. Level Design & Fast Collision Workflow (Godot 4.8)

* **Macro Planning:** Sketch the 6–8 interconnected rooms and progression gates in **Excalidraw** (`excalidraw.com`) or **draw.io**.
* **Micro Greyboxing (`TileMapLayer` Brush):**
  * One pure-white **`48 × 48` PNG** (`res://assets/greybox_tile.png`) matching the `48 × 84` player hitbox.
  * **Physics Layer 0** (Collision Layer **1** / `world`, empty Mask) saved once as `res://assets/greybox_tileset.tres`.
  * Use **Alternative Tiles** for tinted markers, one-way platforms, and slopes.
  * Paint rooms fast with **Rectangle**, **Line**, **Bucket Fill**, and **Patterns**.
* **Built-In Shortcuts:**
  * `BgGreybox` second `TileMapLayer` (`Collision Enabled = Off`, darker `Modulate`).
  * Auto `Camera2D` limits via `WorldCollision.get_used_rect()`.
  * Reusable prefabs (`trap_hazard.tscn`, `doorway.tscn`).
* **Final Art Transition:** Hide `WorldCollision` (`Modulate` alpha `0`) and layer hand-drawn castle pieces over the tested collision.

## 5. Core Player Actions

* **Base Controls:** `move_left`, `move_right`, `jump` (variable height + `coyote_time` + `jump_buffer_time` + `jump_cut`), `crouch`, `light_attack`, `heavy_attack`
* **Unlockables:**
  * **Dash** (horizontal burst, works mid-air)
  * **Roll** (grounded *i-frame* dodge)

## 6. Current Dev Checklist

* [ ] Fix `scroll_test.tscn` floor alignment and player spawn
* [ ] Set up `48 × 48` `greybox_tileset.tres` `TileMapLayer` brush
* [ ] Add `get_used_rect()` auto-camera limit script
* [ ] Test scrolling & `Camera2D` zoom (`1.0` vs `1.4`–`1.5`)
* [ ] Add reusable `trap_hazard.tscn` and doorway transitions