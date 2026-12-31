For any game-development task, load the `router` skill first and follow the skill it points to.

# A Light Left Behind: Agent Rules

## Read first
- `README.md` is the current description of the project. Read it before planning anything.
- The design document is kept outside this repository. If the README does not answer a design question, ask the owner; do not guess.
- `AI_PROGRESS.md` and `OVERNIGHT_REPORT.md` are archived logs of early passes. They are out of date. Do not plan from them.

## This repository is public
- Keep story text out of it: no plot details in code, comments, node or file names, docs, commit messages or in-game text beyond what the game already shows the player.
- The letter in the opening house is the one approved piece of story text.

## Engine and style
- Godot 4.8, GDScript only (never Godot 3 syntax), tabs for indentation, Compatibility renderer.
- Window 1920x1080, camera zoom 1.5 (1280x720 of the world is visible).
- Every gameplay value is an `@export` property so it can be tuned in the Inspector.
- Gameplay scripts talk to visuals only through `CharacterVisual`. Art changes never change hitboxes or timings.

## Rules that must not break
- Only `SceneTransition` may touch `Engine.time_scale` (hit-stop). It always restores `1.0`.
- No HP bars on enemies or the boss. Enemy scripts must not contain a `_draw` function or `hp_bar_size`; drawing belongs in a separate visual script. The test suite checks this by reading the files.
- No double jump. Ability pickups must not offer it.
- Dash never dodges damage. Only the roll has i-frames.
- Healing happens only at checkpoint shrines, and never inside the boss arena.
- Only the boss stutters. Its slow clock is local to the boss.
- Do not change difficulty, level layout or the approved dash and roll timings unless the owner asks.

## Layout
- `scenes/` rooms, player, enemies, boss, prefabs; `scenes/world/` world-kit prefabs and story rooms.
- `scripts/` gameplay code. Autoloads: `GameState`, `SceneTransition`, `SaveManager`, `AudioManager`, `PauseMenu`.
- `tests/` headless suites; `tests/bots/` test-only bots that drive the real player.
- Physics layers: 1 world, 2 player, 3 enemy, 4 player_attack, 5 enemy_hitbox.
- F5 opens the title screen (the main scene). F6 runs the open room.

## Before handing work back
Run all of these from the project folder. On a fresh copy run `godot --headless --path . --import` once first.

```powershell
godot --headless --path . res://tests/test_vertical_slice.tscn
godot --headless --fixed-fps 60 --path . res://tests/test_boss_guardian.tscn
godot --headless --path . res://tests/test_world_flow.tscn
godot --headless --path . --quit-after 120
```

Expected: `VERTICAL_SLICE_TESTS_PASS`, `BOSS_GUARDIAN_TESTS_PASS`, `WORLD_FLOW_TESTS_PASS`, and a boot with no script errors. The headless boot ends with a notice that `title.ogg` was "still in use at exit": that is the headless audio driver being cut off mid-song, not a fault.

- Never report something as done unless it was run or tested. Say plainly what was not tested.
- Add tests for what you add. Keep existing behaviour working.
- Update `README.md` with what you change.
- `--check-only --script` parses a script alone, so scripts that use autoloads report "Identifier not found" there even when the project is fine. Use the commands above instead.

## Scope and safety
- Only modify files inside this project folder.
- Work on the branch the owner names. Never run `git push`, never merge into `main`, and never touch backups; leave those to the owner.
- Keep edits minimal. Do not rewrite existing scenes blindly; prefer the `godot-ai` live editor tools over rewriting open `.tscn` files on disk when practical.
