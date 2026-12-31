class_name LockedFight
extends Node2D

## Arena lock: when the player steps into the trigger, both gates close
## instantly (collision on, bars visible) and only reopen once every enemy
## under enemies_root is dead. Scene reload on death resets the whole lock.

signal fight_started
signal fight_cleared

@export var enemies_root: NodePath
@export var trigger: NodePath
@export var gate_left: NodePath
@export var gate_right: NodePath

var _enemies: Array[EnemyBase] = []
var _active := false
var _cleared := false
var _fight_key := ""

func _ready() -> void:
	add_to_group("locked_fights")
	var trig := get_node_or_null(trigger) as Area2D
	if trig != null:
		trig.body_entered.connect(_on_body_entered)
	var root := get_node_or_null(enemies_root)
	if root != null:
		for n in root.find_children("*", "", true, false):
			if n is EnemyBase:
				_enemies.append(n as EnemyBase)
	_fight_key = _persist_key()
	if GameState.is_fight_cleared(_fight_key):
		_cleared = true
		for e in _enemies:
			if is_instance_valid(e) and not e.is_dead():
				e.take_damage(9999, 0.0, true)
	_set_gates(false)

## Stable save key: scene file plus node path, so a cleared fight stays cleared.
func _persist_key() -> String:
	var scene_root: Node = self
	while scene_root != null and scene_root.scene_file_path.is_empty():
		scene_root = scene_root.get_parent()
	if scene_root == null:
		return ""
	return scene_root.scene_file_path + "::" + str(scene_root.get_path_to(self))

func is_active() -> bool:
	return _active

func is_cleared() -> bool:
	return _cleared

func enemies_alive() -> int:
	var count := 0
	for e in _enemies:
		if is_instance_valid(e) and not e.is_dead():
			count += 1
	return count

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player") or _active or _cleared:
		return
	_start_fight()

func _start_fight() -> void:
	if enemies_alive() <= 0:
		_clear_fight()
		return
	_active = true
	_set_gates(true)
	fight_started.emit()

func _physics_process(_delta: float) -> void:
	if _active and enemies_alive() <= 0:
		_clear_fight()

func _clear_fight() -> void:
	_active = false
	_cleared = true
	GameState.mark_fight_cleared(_fight_key)
	_set_gates(false)
	fight_cleared.emit()

## Test/retry helper: reopen gates without touching enemy state.
func reset_lock() -> void:
	_active = false
	_cleared = false
	_set_gates(false)

func _set_gates(closed: bool) -> void:
	for path in [gate_left, gate_right]:
		var gate := get_node_or_null(path) as StaticBody2D
		if gate == null:
			continue
		var col := gate.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if col != null:
			col.set_deferred("disabled", not closed)
		var vis := gate.get_node_or_null("ColorRect") as ColorRect
		if vis != null:
			vis.visible = closed
