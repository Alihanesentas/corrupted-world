## Keep the room's patrols and swarm dormant until the first document pickup.
extends RefCounted

var _group: Node3D
var _guards: Array[CharacterBody3D] = []


func hold(group: Node3D) -> void:
	_group = group
	_group.hide()
	_group.process_mode = Node.PROCESS_MODE_DISABLED
	for body in group.find_children("*", "CharacterBody3D", true, false):
		if body is Bug or body is Worm:
			_guards.append(body)
			_set_active(body, false)


func reveal() -> void:
	if _group:
		_group.show()


## Release once per run. A restored key skips the ambush and keeps ordinary patrols.
func release(actor: Node3D = null) -> void:
	if not _group:
		return
	_group.show()
	for guard in _guards:
		_set_active(guard, true)
	_group.process_mode = Node.PROCESS_MODE_INHERIT
	if actor:
		for guard in _guards:
			var eyes := guard.get_node(^"Perception") as Perception
			# Use the normal chase, swarm and lost-target transitions after the pickup.
			eyes.target = actor
			eyes.last_seen_position = actor.global_position
			eyes.is_alerted = true
			eyes.suspicion = 1.0
			eyes.target_spotted.emit(actor)
	_guards.clear()
	_group = null


func _set_active(guard: CharacterBody3D, active: bool) -> void:
	# Navigation callbacks and global noise/alarm signals can bypass process_mode.
	var navigation := guard.get_node(^"EnemyNavigation") as EnemyNavigation
	var alarm := guard.get_node(^"EnemyAlarm") as EnemyAlarm
	var eyes := guard.get_node(^"Perception") as Perception
	navigation.movement_enabled = active
	alarm.enabled = active
	if active:
		Events.noise_emitted.connect(eyes._on_noise_emitted)
	else:
		Events.noise_emitted.disconnect(eyes._on_noise_emitted)
	var hurtbox := guard.get_node(^"Hurtbox") as Hurtbox
	hurtbox.monitoring = active
	for shape in guard.find_children("*", "CollisionShape3D", true, false):
		(shape as CollisionShape3D).disabled = not active
