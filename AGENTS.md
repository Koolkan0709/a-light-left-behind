For any game-development task, load the `router` skill first and follow the skill it points to.

# A Light Left Behind: Agent Rules
- Engine: Godot 4.8 (GDScript only, never Godot 3 syntax). Use Context7 (`/godotengine/godot-docs`) before writing unfamiliar API calls.
- Source of truth: read `GDD.md` and `README.md` before planning any milestone.
- Existing scenes (`res://scenes/`): `player.tscn`, `test_room.tscn`, `scroll_test.tscn`, `castle_gate.tscn`, `doorway.tscn`, `trap_hazard.tscn`, `dummy_enemy.tscn`.
- Existing scripts (`res://scripts/`): `player.gd`, `doorway.gd`, `scene_transition.gd`, `room_setup.gd`, `dummy_enemy.gd`.
- Collision setup: `Player` has `AttackPivot/Hitbox` (`Area2D`, mask layer 3); `DummyEnemy` uses layer 3, mask 1.
- Scope and safety:
  - Only modify files inside this Godot project folder.
  - Never run `git push` or touch Google Drive backups; leave both to the user.
  - Keep edits minimal and avoid rewriting existing scenes blindly.
- Verification gate before handing back work:
  - Check scripts with `godot --headless --check-only` or run playtests through `godot-ai`.
  - Capture screenshots and inspect console logs for runtime errors.
  - Update `README.md` with completed features, controls, and known rough edges.