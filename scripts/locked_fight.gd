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

const STRAY_MARGIN_Y := 420.0

## Seconds an enemy may spend outside the gates before it is put back at its post.
## Without this an enemy shoved out by a closing gate would lock the player in for good.
@export var stray_grace := 0.6

var _enemies: Array[EnemyBase] = []
var _active := false
var _cleared := false
var _fight_key := ""
var _stray_time: Dictionary = {}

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
		# Already won: the enemies are simply not there. No sparks or death sounds
		# on entering the room.
		for e in _enemies:
			if is_instance_valid(e) and not e.is_dead():
				e.remove_quietly()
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
	_stray_time.clear()
	_set_gates(true)
	# Anyone who wandered out through the open gates is pulled back in at once.
	_recall_strays(stray_grace)
	fight_started.emit()

func _physics_process(delta: float) -> void:
	if not _active:
		return
	_recall_strays(delta)
	if enemies_alive() <= 0:
		_clear_fight()

## The space between the two gates. It reaches well above and below the trigger
## so a flyer's swoop never counts as leaving.
func arena_rect() -> Rect2:
	var left := get_node_or_null(gate_left) as Node2D
	var right := get_node_or_null(gate_right) as Node2D
	var trig := get_node_or_null(trigger) as Area2D
	if left == null or right == null or trig == null:
		return Rect2()
	var x0 := minf(left.global_position.x, right.global_position.x)
	var x1 := maxf(left.global_position.x, right.global_position.x)
	var y0 := trig.global_position.y - STRAY_MARGIN_Y
	var y1 := trig.global_position.y + STRAY_MARGIN_Y
	var shape_node := trig.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node != null and shape_node.shape is RectangleShape2D:
		var half := (shape_node.shape as RectangleShape2D).size.y * 0.5
		var cy := shape_node.global_position.y
		y0 = cy - half - STRAY_MARGIN_Y
		y1 = cy + half + STRAY_MARGIN_Y
	return Rect2(x0, y0, x1 - x0, y1 - y0)

func _recall_strays(delta: float) -> void:
	var rect := arena_rect()
	if rect.size.x <= 1.0:
		return
	for e in _enemies:
		if not is_instance_valid(e) or e.is_dead():
			continue
		var id := e.get_instance_id()
		if rect.has_point(e.global_position):
			_stray_time.erase(id)
			continue
		var out_for := float(_stray_time.get(id, 0.0)) + delta
		if out_for < stray_grace:
			_stray_time[id] = out_for
			continue
		_stray_time.erase(id)
		var home: Vector2 = e._spawn_position
		if not rect.has_point(home):
			home = rect.get_center()
		e.global_position = home
		e.velocity = Vector2.ZERO
		e.reset_physics_interpolation()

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
