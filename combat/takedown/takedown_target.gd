class_name TakedownTarget
extends Node3D
## Lets the player finish this enemy with a takedown (4.14). When a hit drops
## its HP under `threshold`, the enemy staggers for `window` real seconds: its
## AI stops, time slows and the player may press interact. During the takedown
## it stays frozen and bleeds on every blow; the last blow shatters it into
## chunks and kills it. A missed window does not come back until it is healed
## to full (the dummy) or respawns. Put it under the enemy root at chest height:
## the blood comes out here.

signal staggered
## The window ended unused, or the takedown was cut short: the AI runs again.
signal recovered
signal executed

enum Phase { READY, OPEN, LOCKED, SPENT }

@export var health: HealthComponent
## Nodes that run the enemy's AI (StateMachine, AnimationPlayer...): stopped
## while staggered and during the takedown. Never the enemy root itself.
@export var freeze_nodes: Array[Node] = []
## The enemy's model: wobbles while staggered, hidden when it shatters.
@export var visual: Node3D
## HP share at or under which a hit opens the window.
@export_range(0.0, 1.0) var threshold: float = 0.25
## Real seconds the takedown stays possible; normal hits do no damage meanwhile.
@export var window: float = 1.0
## Game speed while staggered.
@export_range(0.05, 1.0) var stagger_slow_scale: float = 0.35
## Metres the model wobbles while staggered.
@export var wobble: float = 0.06

@export_group("Gore")
@export var burst_scene: PackedScene = preload("res://combat/vfx/hit_burst.tscn")
## Seconds the floor stains of a takedown stay (normal hits: 4).
@export var stain_time: float = 10.0
## Size of the body that shatters (its chunks fill this box, centred on the visual).
@export var body_size: Vector3 = Vector3(0.8, 1.8, 0.8)
@export var body_color: Color = Color(0.85, 0.3, 0.35)
@export var shatter_pieces: int = 18

var phase: Phase = Phase.READY

var _slow_id: int = -1
var _window_id: int = 0
var _closes_at_ms: int = 0
var _frozen: Dictionary[Node, ProcessMode] = {}
## Frozen nodes whose movement_enabled was on (EnemyNavigation): switched back on at the end.
var _stopped_movers: Array[Node] = []
var _wobble_tween: Tween
var _visual_home := Vector3.ZERO


func _ready() -> void:
	health.damaged.connect(_on_damaged)
	health.healed.connect(_on_healed)
	if visual:
		_visual_home = visual.position


func is_open() -> bool:
	return phase == Phase.OPEN


## Real seconds left of the open window (0 when closed).
func time_left() -> float:
	if phase != Phase.OPEN:
		return 0.0
	return maxf(_closes_at_ms - Time.get_ticks_msec(), 0) / 1000.0


## Called by PlayerTakedown when interact is pressed. false = the window is gone.
func begin() -> bool:
	if phase != Phase.OPEN:
		return false
	phase = Phase.LOCKED
	_end_stagger()
	Events.takedown_window_closed.emit(self)
	return true


## One blow of the takedown: a blood burst away from `from` and a jolt.
func impact(strength: float, from: Vector3) -> void:
	_bleed(strength, from)
	_jolt(from)
	Events.takedown_impact.emit(global_position, strength, false)


## The HP share under which the window opens: `threshold`, raised by the player's Power
## points and the Kill Switch perk (x 19 Dec 2026, character growth 4a).
func opens_below() -> float:
	return PerkBook.takedown_threshold(threshold, Progression.stats.power if Progression.stats else 0)


## The killing blow: blood, the body breaks into chunks, the HP empties. The AI
## nodes run again first, so the enemy's own death logic (XP, removal) happens.
func finish(strength: float, from: Vector3) -> void:
	if phase != Phase.LOCKED:
		return
	phase = Phase.SPENT
	_bleed(strength, from)
	_shatter(from)
	_freeze(false)
	executed.emit()
	Events.takedown_impact.emit(global_position, strength, true)
	health.kill()


## The takedown stopped before the kill (the player died, fell...): back to the fight.
func release() -> void:
	if phase != Phase.LOCKED:
		return
	phase = Phase.SPENT
	_freeze(false)
	recovered.emit()


func _on_damaged(current_hp: int, max_hp: int) -> void:
	if phase == Phase.OPEN and current_hp <= 0:
		_close()  # killed past the i-frames during the window (health.kill())
		return
	if phase == Phase.READY and current_hp > 0 and current_hp <= max_hp * opens_below():
		_open()


## Full HP again (the dummy stands up, an enemy respawns): ready for a new takedown.
func _on_healed(current_hp: int, max_hp: int) -> void:
	if current_hp < max_hp:
		return
	if phase == Phase.SPENT:
		phase = Phase.READY
	if visual:
		visual.visible = true
		visual.position = _visual_home


func _open() -> void:
	phase = Phase.OPEN
	_window_id += 1
	_closes_at_ms = Time.get_ticks_msec() + int(window * 1000.0)
	_freeze(true)
	# Normal hits (a combo still running) cannot kill it before E is pressed.
	health.make_invulnerable(window)
	_slow_id = GameTime.request(stagger_slow_scale, window)
	_start_wobble()
	staggered.emit()
	Events.takedown_window_opened.emit(self, window)
	var id := _window_id
	get_tree().create_timer(window, false, false, true).timeout.connect(func() -> void:
		if phase == Phase.OPEN and id == _window_id:
			_close())


## The window ran out (or the enemy died another way): the AI runs again.
func _close() -> void:
	phase = Phase.SPENT
	_end_stagger()
	_freeze(false)
	recovered.emit()
	Events.takedown_window_closed.emit(self)


func _end_stagger() -> void:
	if _slow_id != -1:
		GameTime.cancel(_slow_id)
		_slow_id = -1
	if _wobble_tween:
		_wobble_tween.kill()
		_wobble_tween = null
	if visual:
		visual.position = _visual_home


## Stops (or restarts) the AI nodes and switches the enemy's attack boxes off,
## so a frozen enemy cannot keep hitting.
func _freeze(on: bool) -> void:
	if on:
		for node in freeze_nodes:
			if is_instance_valid(node) and not _frozen.has(node):
				_frozen[node] = node.process_mode
				node.process_mode = Node.PROCESS_MODE_DISABLED
				_stop_mover(node)
		var root := owner if owner else get_parent()
		for box in root.find_children("*", "Hitbox", true, false):
			(box as Hitbox).set_active(false)
		var body := root as CharacterBody3D
		if body:
			body.velocity = Vector3.ZERO
	else:
		for node in _frozen:
			if is_instance_valid(node):
				node.process_mode = _frozen[node]
		_frozen.clear()
		for node in _stopped_movers:
			if is_instance_valid(node):
				node.set(&"movement_enabled", true)
		_stopped_movers.clear()


## A disabled node can still be called from outside: the navigation agent's avoidance
## answer (velocity_computed) kept sliding a frozen enemy away from the player. Nodes
## with movement_enabled (EnemyNavigation) are told to stop moving the body too.
func _stop_mover(node: Node) -> void:
	if node.get(&"movement_enabled") == true:
		node.set(&"movement_enabled", false)
		_stopped_movers.append(node)


## Staggering: the model shakes on the spot in small random steps.
func _start_wobble() -> void:
	if visual == null or wobble <= 0.0:
		return
	_wobble_tween = create_tween().set_loops()
	for i in 4:
		var offset := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)) * wobble
		_wobble_tween.tween_property(visual, "position", _visual_home + offset, 0.05)


## The model is knocked back a little and springs back.
func _jolt(from: Vector3) -> void:
	if visual == null:
		return
	var away := global_position - from
	away.y = 0.0
	var push := away.normalized() * 0.15
	var parent := visual.get_parent_node_3d()
	if parent:  # position is in the parent's space
		push = parent.global_basis.inverse() * push
	var tween := create_tween()
	tween.tween_property(visual, "position", _visual_home + push, 0.04)
	tween.tween_property(visual, "position", _visual_home, 0.12)


func _bleed(strength: float, from: Vector3) -> void:
	var burst := burst_scene.instantiate() as HitBurst
	burst.setup(global_position, global_position - from, strength)
	burst.stain_time = stain_time
	burst.palette = BloodPalette.for_body(self)
	_world_parent().add_child(burst)


func _shatter(from: Vector3) -> void:
	var centre := visual.global_position if visual else global_position
	var shatter := GlyphShatter.new()
	shatter.setup(centre, body_size, global_position - from, shatter_pieces, body_color)
	shatter.blood_color = BloodPalette.for_body(self).chunk_color
	_world_parent().add_child(shatter)
	if visual:
		visual.visible = false


## Effects live in the level, so they stay when the enemy is removed.
func _world_parent() -> Node:
	var scene := get_tree().current_scene
	return scene if scene else get_tree().root
