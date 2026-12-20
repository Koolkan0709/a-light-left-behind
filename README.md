# A Light Left Behind

A dark, tragic, atmospheric 2D side-view action-platformer (**Mini-Vania**) built in **Godot 4.8**.

Set inside a sealed, decaying complex, you play as a younger brother searching to rescue his older brother—believing him to be imprisoned behind a silent, monstrous guardian. Tight, responsive movement and deliberate melee combat are the core focus, aiming for a compact 6–8 room experience playable start to finish.

> **Note:** Story twists and detailed design notes are kept out of this README to stay spoiler-free. See `GDD.md` for full design documentation and open questions.

---

## Project Goals & Scope

- **Genre:** 2D Side-View Action-Platformer / Mini-Vania
- **Player Mode:** Single-Player
- **Target Scope:** 6–8 interconnected rooms with ability-gated progression and 1 final boss
- **Target Platform:** PC / Laptop (initial release planned on itch.io; Compatibility renderer kept ready for potential web export)
- **Visual Direction:** Currently in **greybox prototype** phase (colored rectangles first); final art direction (pixel art vs. hand-drawn 2D) to be locked in after core movement and combat feel right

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
- **Art Tools (Phase 2):** Pixelorama / Aseprite *(pixel art)* or Krita / Inkscape *(hand-drawn 2D)*
- **Audio Tools (Phase 2):** Audacity + SFX/Foley packs; Waveform Free / LMMS / Bosca Ceoil Blue

---

## Project Structure

```text
.
├── assets/          # Sprites, tilesets, fonts, audio (added in Phase 2)
├── scenes/          # Godot scenes (.tscn) — player, enemies, rooms, UI
├── scripts/         # GDScript files (.gd)
├── GDD.md           # Game Design Document (scope, mechanics, narrative notes)
├── project.godot    # Godot project settings & Input Map
├── .gitattributes   # Consistent line endings across platforms
├── .gitignore       # Ignores local cache (.godot/) and build artifacts
└── README.md
```

*(Note: Empty folders such as `assets/`, `scenes/`, and `scripts/` will appear on GitHub once they contain at least one committed file. `.import` and `.uid` files stay committed; `.godot/` remains ignored.)*

---

## Running Locally

1. Install **Godot 4.8** (standard edition).
2. Clone this repository (or open it in **GitHub Desktop**).
3. Open Godot's Project Manager, click **Import**, and select `project.godot`.
4. Press **Play (`F5`)** to run the active main scene once the prototype room (`scenes/test_room.tscn`) is added.

---

## Development Roadmap

- [x] Lock core concept and 1-page design document (`GDD.md`)
- [x] Install Godot 4.8 and Git / GitHub Desktop
- [x] Create project, configure rendering & Input Map, initialize and publish Git repo
- [ ] Build **"Moving Box" prototype** (`player.tscn`, `test_room.tscn`, movement, coyote time, variable jump)
- [ ] Add crouch, light/heavy attack hitboxes, and dummy enemy
- [ ] Implement unlockable abilities (Roll, Double Jump, Dash) and 6–8 interconnected room loop
- [ ] Add 3 regular enemy types and final boss encounter
- [ ] Art & audio pass (replace placeholder rectangles)
- [ ] Playtest, polish, and publish initial build on itch.io

---

## Development Rules

- **Greybox first:** Keep using simple colored rectangles until core movement, combat, and the boss room are playable start-to-finish.
- **Keep V1 focused:** Log sequel ideas (*The Arcane Elixir*) and stretch features separately instead of expanding V1 scope.
- **Back up every session:** Commit and push working milestones at the end of each dev session.

---

## Status & License

Work in progress — solo indie project.  
License: Not yet specified (All Rights Reserved by default until a license is chosen).
