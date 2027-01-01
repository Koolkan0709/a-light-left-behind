extends Node

## Persistent run state shared by gameplay, SaveManager and menus.
## Unlock defaults are permissive so test rooms (F5) stay fully playable;
## New Game explicitly resets dash/roll to locked until picked up.

signal settings_changed
signal ability_unlocked(ability: String)
signal channel_changed(channel: String, active: bool)

const SAVE_VERSION := 1
const ABILITY_NAMES: Array[String] = ["dash", "roll", "blessing", "brother_weapon_1", "brother_weapon_2", "climbing_gear"]

var has_dash := true
var has_roll := true
var has_blessing := false
# Double jump is cut from this part; the key is intentionally absent from ABILITY_NAMES.
var brother_weapon_1 := false
var brother_weapon_2 := false
## Unlocks wall slide and wall jump (taken from the house armory in the opening).
var has_climbing_gear := true

## Persistent solved puzzle channels (gate ids).
var solved_gates: Dictionary = {}
## Locked fights that were already cleared (keyed by scene path::node path).
var cleared_fights: Dictionary = {}
## Runtime channel states that are not persisted (pressure plates etc.).
var _live_channels: Dictionary = {}

var checkpoint_id := ""
var checkpoint_scene := ""
var checkpoint_position := Vector2.ZERO
var max_hp := 6
## Health the run was left with, kept in the save so Continue cannot heal. -1 = full.
var current_hp := -1

var audio_master := 80.0
var audio_sfx := 80.0
var audio_music := 55.0
var screen_shake := 100.0

func reset_to_new_game() -> void:
	has_dash = false
	has_roll = false
	has_blessing = false
	brother_weapon_1 = false
	brother_weapon_2 = false
	has_climbing_gear = false
	solved_gates.clear()
	cleared_fights.clear()
	_live_channels.clear()
	checkpoint_id = ""
	checkpoint_scene = ""
	checkpoint_position = Vector2.ZERO
	max_hp = 6
	current_hp = -1
	ability_unlocked.emit("reset")

func reset_defaults() -> void:
	has_dash = true
	has_roll = true
	has_blessing = false
	brother_weapon_1 = false
	brother_weapon_2 = false
	has_climbing_gear = true
	solved_gates.clear()
	cleared_fights.clear()
	_live_channels.clear()
	checkpoint_id = ""
	checkpoint_scene = ""
	checkpoint_position = Vector2.ZERO
	max_hp = 6
	current_hp = -1

func mark_fight_cleared(key: String) -> void:
	if key.is_empty():
		return
	cleared_fights[key] = true

func is_fight_cleared(key: String) -> bool:
	if key.is_empty():
		return false
	return bool(cleared_fights.get(key, false))

func unlock_ability(ability: String) -> bool:
	if ability == "double_jump":
		return false
	if not ABILITY_NAMES.has(ability):
		return false
	match ability:
		"dash":
			if has_dash:
				return false
			has_dash = true
		"roll":
			if has_roll:
				return false
			has_roll = true
		"blessing":
			if has_blessing:
				return false
			has_blessing = true
		"brother_weapon_1":
			if brother_weapon_1:
				return false
			brother_weapon_1 = true
		"brother_weapon_2":
			if brother_weapon_2:
				return false
			brother_weapon_2 = true
		"climbing_gear":
			if has_climbing_gear:
				return false
			has_climbing_gear = true
	ability_unlocked.emit(ability)
	return true

func has_ability(ability: String) -> bool:
	match ability:
		"dash":
			return has_dash
		"roll":
			return has_roll
		"blessing":
			return has_blessing
		"brother_weapon_1":
			return brother_weapon_1
		"brother_weapon_2":
			return brother_weapon_2
		"climbing_gear":
			return has_climbing_gear
	return false

func set_channel(channel: String, active: bool, persistent := false) -> void:
	if channel.is_empty():
		return
	_live_channels[channel] = active
	if persistent:
		if active:
			solved_gates[channel] = true
		else:
			solved_gates.erase(channel)
	channel_changed.emit(channel, active)

func is_channel_active(channel: String) -> bool:
	if solved_gates.has(channel):
		return bool(solved_gates[channel])
	return bool(_live_channels.get(channel, false))

func set_setting(key: String, value: Variant) -> void:
	match key:
		"audio_master":
			audio_master = clampf(float(value), 0.0, 100.0)
		"audio_sfx":
			audio_sfx = clampf(float(value), 0.0, 100.0)
		"audio_music":
			audio_music = clampf(float(value), 0.0, 100.0)
		"screen_shake":
			screen_shake = clampf(float(value), 0.0, 100.0)
		_:
			return
	settings_changed.emit()

func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"scene_path": checkpoint_scene,
		"checkpoint_id": checkpoint_id,
		"checkpoint_pos": [checkpoint_position.x, checkpoint_position.y],
		"abilities": {
			"dash": has_dash,
			"roll": has_roll,
			"blessing": has_blessing,
			"brother_weapon_1": brother_weapon_1,
			"brother_weapon_2": brother_weapon_2,
			"climbing_gear": has_climbing_gear,
		},
		"solved_gates": solved_gates.duplicate(),
		"cleared_fights": cleared_fights.duplicate(),
		"max_hp": max_hp,
		"hp": current_hp,
		"audio": {
			"master": audio_master,
			"sfx": audio_sfx,
			"music": audio_music,
			"screen_shake": screen_shake,
		},
	}

func from_dict(data: Dictionary) -> bool:
	if int(data.get("version", -1)) != SAVE_VERSION:
		return false
	var abilities: Variant = data.get("abilities", {})
	if abilities is Dictionary:
		var ab: Dictionary = abilities
		has_dash = bool(ab.get("dash", true))
		has_roll = bool(ab.get("roll", true))
		has_blessing = bool(ab.get("blessing", false))
		brother_weapon_1 = bool(ab.get("brother_weapon_1", false))
		brother_weapon_2 = bool(ab.get("brother_weapon_2", false))
		# Older saves predate climbing gear; keep wall jump available for them.
		has_climbing_gear = bool(ab.get("climbing_gear", true))
	var gates: Variant = data.get("solved_gates", {})
	solved_gates = gates.duplicate() if gates is Dictionary else {}
	var fights: Variant = data.get("cleared_fights", {})
	cleared_fights = fights.duplicate() if fights is Dictionary else {}
	_live_channels.clear()
	checkpoint_id = str(data.get("checkpoint_id", ""))
	checkpoint_scene = str(data.get("scene_path", ""))
	var pos: Variant = data.get("checkpoint_pos", [0.0, 0.0])
	if pos is Array and (pos as Array).size() >= 2:
		checkpoint_position = Vector2(float(pos[0]), float(pos[1]))
	else:
		checkpoint_position = Vector2.ZERO
	max_hp = maxi(1, int(data.get("max_hp", 6)))
	# Older saves have no health stored; they continue at full.
	current_hp = int(data.get("hp", -1))
	var audio: Variant = data.get("audio", {})
	if audio is Dictionary:
		var a: Dictionary = audio
		audio_master = clampf(float(a.get("master", 80.0)), 0.0, 100.0)
		audio_sfx = clampf(float(a.get("sfx", 80.0)), 0.0, 100.0)
		audio_music = clampf(float(a.get("music", 55.0)), 0.0, 100.0)
		screen_shake = clampf(float(a.get("screen_shake", 100.0)), 0.0, 100.0)
	settings_changed.emit()
	return true
