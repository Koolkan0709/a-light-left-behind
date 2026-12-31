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
	_update_prompt(false, false)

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
	# Door only opens once the letter has been read AND closed.
	var opened := _refresh_door(false)
	var text := "Climbing Gear - Wall Slide & Wall Jump"
	if opened:
		text += ". The front door is unlocked."
	Toast.show_toast(_parent, text)

func _toggle_letter() -> void:
	if not _letter_read:
		_letter_read = true
		_set_panel_open(true)
	else:
		_set_panel_open(not _panel_open)

func _set_panel_open(open: bool) -> void:
	_panel_open = open
	if _letter_panel != null:
		_letter_panel.visible = open
	_refresh_door()

func _update_prompt(near_letter: bool, near_armory: bool) -> void:
	if _prompt == null:
		return
	var text := ""
	if _panel_open or _parent.get_node_or_null("Toast") != null:
		text = ""
	elif near_armory:
		text = "E - Take climbing gear"
	elif near_letter and not _letter_read:
		text = "E - Read the letter"
	elif near_letter:
		text = "E - Read the letter again"
	_prompt.text = text
	_prompt.visible = not text.is_empty()

func _refresh_door(announce := true) -> bool:
	var open := _letter_read and not _panel_open and GameState.has_climbing_gear
	if _door != null and _door.has_method("set_locked"):
		if bool(_door.get("locked")) != not open:
			_door.call("set_locked", not open)
	if _door_seal != null:
		_door_seal.visible = not open
	var opened_now := open and not _door_was_open
	_door_was_open = open
	if opened_now and announce:
		Toast.show_toast(_parent, "The front door is unlocked.")
	return opened_now
