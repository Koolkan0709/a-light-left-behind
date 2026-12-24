# A Light Left Behind

A dark, atmospheric 2D side-view action-platformer (**Mini-Vania**) built in **Godot 4.8**.

A lone human journeys across a mythical world toward a sealed, decaying castle—searching to rescue someone behind a silent, monstrous guardian. Tight, responsive traversal and deliberate melee combat are the core focus, built as a compact, playable-start-to-finish experience.

> **Note:** Story twists and detailed lore notes are kept out of this README to stay spoiler-free. See `GDD.md` for full design documentation and open questions.

---

## Project Goals & Scope

- **Genre:** 2D Side-View Action-Platformer / Mini-Vania
- **Player Mode:** Single-Player
- **Target Scope:** Approach + castle interior (6–8 interconnected areas/rooms), ability-gated progression, and 1 final boss
- **Target Platform:** PC / Laptop (initial release planned on itch.io; Compatibility renderer kept ready for potential web export)
- **Visual Direction:** **Hand-Drawn 2D Cutout / Bone Rig** (`Skeleton2D` + `AnimationPlayer`), currently in **greybox prototype** phase (colored rectangles first)

---

## Controls

All core and unlockable actions are mapped in **Project Settings → Input Map** (`Double Jump` shares the `jump` action):

| Action | Key / Mouse Binding | Availability |
| --- | --- | --- |
| Move Left | `A` / `Left Arrow` | Start |
| Move Right | `D` / `Right Arrow` | Start |
| Jump / Double Jump | `Space` *(optional: `W` / `Up Arrow`)* | Jump at start; Double Jump unlockable |
| Crouch | `S` / `Down Arrow` | Start |
| Light Attack | `J` / `Left Mouse Button` | Start |
| Heavy Attack | `K` / `Right Mouse Button` | Start |
| Dash | `Shift` *(optional: `L`)* | Unlockable (horizontal burst, works mid-air) |
| Roll | `C` *(optional: `Q`)* | Unlockable (grounded dodge with brief i-frames) |

---

## Tech Stack

- **Game Engine:** Godot 4.8 (GDScript, **Compatibility** renderer)
- **Version Control:** Git + GitHub / GitHub Desktop
- **Art Tools (Phase 4):** Krita (layered limb painting) + Godot 4.8 `Skeleton2D` / `Bone2D` / `AnimationPlayer` *(optional: Inkscape for vector linework)*
- **Audio Tools (Phase 4):** Audacity + SFX/Foley packs; Waveform Free / LMMS / Bosca Ceoil Blue

---

## Project Structure

```text
.
├── assets/          # Sprites, rigs, tilesets, fonts, audio (Phase 4)
├── scenes/          # Godot scenes (.tscn) — player, enemies, areas/rooms, UI
├── scripts/         # GDScript files (.gd)
├── GDD.md           # Game Design Document (scope, mechanics, narrative notes)
├── project.godot    # Godot project settings & Input Map
├── .gitattributes   # Consistent line endings across platforms
├── .gitignore       # Ignores local cache (.godot/) and build artifacts
└── README.md
