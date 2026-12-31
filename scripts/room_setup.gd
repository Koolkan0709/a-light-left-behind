extends Node2D

@export_group("Camera Limits (World Pixels)")
@export var auto_limits_from_tilemap := false
@export var use_tilemap_top_limit := false
@export var limit_left := 0
@export var limit_top := -1200
@export var limit_right := 5760
@export var limit_bottom := 200
## Real-game rooms that are also used as standalone boss/test scenes.
@export var standalone_unlock_all := false
## Boss arena retries from the shrine before the arena instead of in place.
@export var retry_at_checkpoint := false
@export var retry_target_scene := ""
@export var retry_target_spawn_id := ""
@export var healing_disabled := false
## Music for this room: a track name under res://audio/music/ ("" = silence).
## A track that is already playing carries on across the doorway.
@export var music_track := "exploration"

func _ready() -> void:
	AudioManager.play_music(music_track)
	var player := get_node_or_null("Player") as CharacterBody2D
	if player == null:
		return

	if standalone_unlock_all and (not SceneTransition.scene_entered_via_transition or SceneTransition.shortcut_unlock_all):
		# A direct F6 run stays unlock-all for scenes reached from it this session.
		SceneTransition.shortcut_unlock_all = true
		player.set("unlock_all_for_test", true)
		if player.has_method("refresh_unlocks"):
			player.call("refresh_unlocks")
	if healing_disabled and player is Player:
		(player as Player).healing_disabled = true

	var spawn_id := SceneTransition.next_spawn_id
	SceneTransition.next_spawn_id = ""
	var marker: Marker2D = null
	if not spawn_id.is_empty():
		marker = find_child(spawn_id, true, false) as Marker2D
	var placed := marker != null
	if marker != null:
		player.global_position = marker.global_position
	elif not spawn_id.is_empty() and spawn_id == GameState.checkpoint_id and GameState.checkpoint_position != Vector2.ZERO and (GameState.checkpoint_scene == scene_file_path or GameState.checkpoint_scene.is_empty()):
		player.global_position = GameState.checkpoint_position
		placed = true
	elif not spawn_id.is_empty():
		for child in find_children("*", "", true, false):
			if child is CheckpointShrine and (child as CheckpointShrine).checkpoint_id == spawn_id:
				var shrine := child as CheckpointShrine
				player.global_position = shrine.global_position + shrine.respawn_offset
				placed = true
				break
	if not placed:
		marker = find_child("SafeRespawn", true, false) as Marker2D
		spawn_id = "SafeRespawn" if marker != null else ""
		if marker != null:
			player.global_position = marker.global_position
	player.velocity = Vector2.ZERO
	player.reset_physics_interpolation()
	# Remember the room-entry point (or SafeRespawn fallback) for death respawns.
	SceneTransition.entry_spawn_id = spawn_id

	var cam := player.get_node_or_null("Camera2D") as Camera2D
	if cam == null:
		return

	var final_left := limit_left
	var final_top := limit_top
	var final_right := limit_right
	var final_bottom := limit_bottom

	if auto_limits_from_tilemap:
		var tile_map := get_node_or_null("WorldCollision") as TileMapLayer
		if tile_map != null and tile_map.tile_set != null:
			var used := tile_map.get_used_rect()
			if used.has_area():
				var tile_size := tile_map.tile_set.tile_size
				var top_left := tile_map.to_global(Vector2(used.position * tile_size))
				var bottom_right := tile_map.to_global(Vector2(used.end * tile_size))
				final_left = int(round(top_left.x))
				final_right = int(round(bottom_right.x))
				final_bottom = int(round(bottom_right.y))
				if use_tilemap_top_limit:
					final_top = int(round(top_left.y))

	cam.limit_left = final_left
	cam.limit_top = final_top
	cam.limit_right = final_right
	cam.limit_bottom = final_bottom
	if cam.has_method("reset_shake"):
		cam.call("reset_shake")
	cam.reset_smoothing()
	cam.reset_physics_interpolation()
