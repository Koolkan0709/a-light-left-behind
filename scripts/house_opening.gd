extends Node

## Opening beat inside the younger brother's house: read the letter under the
## front door, take the climbing gear from the armory, then the door unlocks.

@export_multiline var letter_text := "Little brother,\nYou will not have expected to see my hand again. We left much unsaid, and what we did say, we said badly.\nThings are not well at home. I have tried everything a sensible man would try. Now I am going to try the other things.\nThere is a place past the old road where, I am told, nothing is refused to those willing to pay. I did not ask the price. I find I do not care to.\nI have packed the way we were taught to, when there may be no walking back.\nI want nothing from you. I only could not leave without one person knowing which way I went.\nYour brother"

var _parent: Node
var _player: Player
var _letter_spot: Area2D
var _armory_spot: Area2D
var _door: Node
var _door_seal: CanvasItem
var _gear_icon: CanvasItem
var _prompt: Label
var _letter_panel: Control
var _letter_label: Label
var _letter_read := false
var _panel_open := false
var _interact_held := false
var _door_was_open := false

func _ready() -> void:
	_parent = get_parent()
	_player = _parent.get_node_or_null("Player") as Player
	_letter_spot = _parent.get_node_or_null("LetterSpot") as Area2D
	_armory_spot = _parent.get_node_or_null("ArmorySpot") as Area2D
	_door = _parent.get_node_or_null("Door")
	_door_seal = _parent.get_node_or_null("DoorSeal") as CanvasItem
	_gear_icon = _parent.get_node_or_null("GearIcon") as CanvasItem
	_prompt = _parent.get_node_or_null("PromptLayer/PromptLabel") as Label
	_letter_panel = _parent.get_node_or_null("TextLayer/Panel") as Control
	_letter_label = _parent.get_node_or_null("TextLayer/Panel/LetterLabel") as Label
	if _letter_panel != null:
		_letter_panel.visible = false
	if _letter_label != null:
		_letter_label.text = letter_text
	if _gear_icon != null:
		_gear_icon.visible = not GameState.has_climbing_gear
	_refresh_door()

func _physics_process(_delta: float) -> void:
	if _player == null or _letter_spot == null or _armory_spot == null:
		return
	var near_letter := _letter_spot.overlaps_body(_player)
	var near_armory := _armory_spot.overlaps_body(_player) and not GameState.has_climbing_gear
	var pressed := Input.is_action_pressed("interact")
	if pressed and not _interact_held:
		if near_armory:
			_take_gear()
		elif near_letter:
			_toggle_letter()
	_interact_held = pressed
	if _panel_open and not near_letter:
		_set_panel_open(false)
	_update_prompt(near_letter, near_armory)

func _take_gear() -> void:
	if not GameState.unlock_ability("climbing_gear"):
		return
	if _player != null:
		_player.refresh_unlocks()
	if _gear_icon != null:
		_gear_icon.visible = false
	Toast.show_toast(_parent, "Climbing Gear — Wall Slide & Wall Jump")
	_refresh_door()

func _toggle_letter() -> void:
	if not _letter_read:
		_letter_read = true
		_set_panel_open(true)
		_refresh_door()
	else:
		_set_panel_open(not _panel_open)

func _set_panel_open(open: bool) -> void:
	_panel_open = open
	if _letter_panel != null:
		_letter_panel.visible = open

func _update_prompt(near_letter: bool, near_armory: bool) -> void:
	if _prompt == null:
		return
	if near_armory:
		_prompt.text = "E — Take climbing gear"
	elif near_letter and _panel_open:
		_prompt.text = "E — Put the letter down"
	elif near_letter and not _letter_read:
		_prompt.text = "E — Read the letter"
	elif near_letter:
		_prompt.text = "E — Read the letter again"
	else:
		_prompt.text = ""

func _refresh_door() -> void:
	var open := _letter_read and GameState.has_climbing_gear
	if _door != null and _door.has_method("set_locked"):
		if bool(_door.get("locked")) != not open:
			_door.call("set_locked", not open)
	if _door_seal != null:
		_door_seal.visible = not open
	if open and not _door_was_open:
		Toast.show_toast(_parent, "The front door is unlocked.")
	_door_was_open = open
