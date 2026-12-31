extends Node

## Safe audio hook layer. Gameplay calls named SFX/music events; when the
## matching audio file exists under res://audio/sfx/ or res://audio/music/
## (wav/ogg/mp3) it is played, otherwise the call is a silent no-op so the
## greybox build never errors on missing audio. Bus volumes follow the
## Settings menu through GameState.

const SFX_DIR := "res://audio/sfx/"
const MUSIC_DIR := "res://audio/music/"
const POOL_SIZE := 8
const SFX_NAMES: Array[String] = [
	"light_swing", "hit_light", "hit_heavy", "hurt", "guard_break", "enemy_die",
	"jump", "dash", "roll", "checkpoint", "gate_open", "boss_surge", "blessing_break", "ui_click",
	# The Guardian's attacks.
	"boss_wake", "boss_tell", "boss_leap", "boss_slam", "boss_chain", "boss_sweep",
	"boss_orb", "boss_pillar", "boss_chain_drop", "boss_exhaust", "boss_die", "deflect",
]

var _sfx_streams: Dictionary = {}
var _music_streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer
var _music_track := ""
var _next := 0
var _event_counts: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus("Music", "Master")
	_ensure_bus("SFX", "Master")
	for i in POOL_SIZE:
		var player_node := AudioStreamPlayer.new()
		player_node.bus = "SFX"
		add_child(player_node)
		_players.append(player_node)
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Music"
	add_child(_music_player)
	for sfx_name in SFX_NAMES:
		var stream := _try_load(SFX_DIR, sfx_name)
		if stream != null:
			_sfx_streams[sfx_name] = stream
	if not GameState.settings_changed.is_connected(_apply_volumes):
		GameState.settings_changed.connect(_apply_volumes)
	_apply_volumes()

func _exit_tree() -> void:
	if GameState.settings_changed.is_connected(_apply_volumes):
		GameState.settings_changed.disconnect(_apply_volumes)
	# Let go of every stream so nothing is still in use when the game closes.
	if _music_player != null:
		_music_player.stop()
		_music_player.stream = null
	for player_node in _players:
		player_node.stop()
		player_node.stream = null
	_sfx_streams.clear()
	_music_streams.clear()
	_music_track = ""

func _ensure_bus(bus_name: String, send: String) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	var idx := AudioServer.bus_count
	AudioServer.add_bus(idx)
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, send)

func _try_load(dir: String, key: String) -> AudioStream:
	for ext: String in [".wav", ".ogg", ".mp3"]:
		var path: String = dir + key + ext
		if ResourceLoader.exists(path):
			var res: Resource = load(path)
			if res is AudioStream:
				return res as AudioStream
	return null

func has_sfx(sfx_name: String) -> bool:
	return _sfx_streams.has(sfx_name)

func event_count(sfx_name: String) -> int:
	return int(_event_counts.get(sfx_name, 0))

## Returns true when a stream actually played, false for a safe silent no-op.
func play_sfx(sfx_name: String, pitch_variation := 0.0, volume_db := 0.0) -> bool:
	if not SFX_NAMES.has(sfx_name):
		return false
	_event_counts[sfx_name] = int(_event_counts.get(sfx_name, 0)) + 1
	if not _sfx_streams.has(sfx_name):
		return false
	var player_node := _players[_next]
	_next = (_next + 1) % POOL_SIZE
	player_node.stream = _sfx_streams[sfx_name]
	player_node.volume_db = volume_db
	player_node.pitch_scale = 1.0 + (randf_range(-pitch_variation, pitch_variation) if pitch_variation > 0.0 else 0.0)
	player_node.play()
	return true

## Name of the track playing now ("" when silent).
func current_music() -> String:
	return _music_track if _music_player.playing else ""

func play_music(track: String, loop := true) -> bool:
	if track.is_empty():
		stop_music()
		return true
	var stream: AudioStream = _music_streams.get(track, null)
	if stream == null:
		stream = _try_load(MUSIC_DIR, track)
		if stream == null:
			return false
		_music_streams[track] = stream
	if _music_player.stream == stream and _music_player.playing:
		_music_track = track
		return true
	if stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = loop
	_music_player.stream = stream
	_music_player.play()
	_music_track = track
	return true

func stop_music() -> void:
	_music_player.stop()
	_music_player.stream = null
	_music_track = ""

static func _percent_to_db(percent: float) -> float:
	var linear := clampf(percent / 100.0, 0.0, 1.0)
	return linear_to_db(maxf(linear, 0.0001))

func _apply_volumes() -> void:
	AudioServer.set_bus_volume_db(0, _percent_to_db(GameState.audio_master))
	AudioServer.set_bus_mute(0, GameState.audio_master <= 0.0)
	var sfx_idx := AudioServer.get_bus_index("SFX")
	if sfx_idx != -1:
		AudioServer.set_bus_volume_db(sfx_idx, _percent_to_db(GameState.audio_sfx))
		AudioServer.set_bus_mute(sfx_idx, GameState.audio_sfx <= 0.0)
	var music_idx := AudioServer.get_bus_index("Music")
	if music_idx != -1:
		AudioServer.set_bus_volume_db(music_idx, _percent_to_db(GameState.audio_music))
		AudioServer.set_bus_mute(music_idx, GameState.audio_music <= 0.0)
