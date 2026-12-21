## Isolate the four existing swarm members until their individual doors open.
extends Node3D

const Cell := preload("res://world/regions/quarantine/containment_cell.gd")

@onready var cells: Array[Cell] = [$Cell1, $Cell2, $Cell3, $Cell4]
@onready var worms: Array[Worm] = [
	$WormSwarm/QuarantineWorm1, $WormSwarm/QuarantineWorm2,
	$WormSwarm/QuarantineWorm3, $WormSwarm/QuarantineWorm4
]
var released: int = 0


func _enter_tree() -> void:
	# Wander subscribes to swarm alarms even while physics is paused. Start in a
	# passive state instead, before each child's state machine initializes.
	for node in $WormSwarm.get_children():
		if node is Worm:
			var machine := node.get_node(^"StateMachine") as StateMachine
			var sealed := State.new()
			sealed.name = "Contained"
			machine.add_child(sealed)
			machine.initial_state = sealed


func _ready() -> void:
	for worm in worms:
		worm.process_mode = Node.PROCESS_MODE_DISABLED
		worm.navigation.movement_enabled = false
		worm.alarm.enabled = false
		worm.hurtbox.monitoring = false
		Events.noise_emitted.disconnect(worm.perception._on_noise_emitted)
		worm.remove_from_group(&"enemy")
		worm.swarm.leave(worm)


func breach(actor: Node3D) -> bool:
	if released >= cells.size():
		return false
	var cell := cells[released]
	var worm := worms[released]
	released += 1
	cell.opened.connect(_activate.bind(worm, actor), CONNECT_ONE_SHOT)
	cell.breach()
	Sfx.play(&"ui/gen/glitch", cell.global_position)
	return true


func _activate(worm: Worm, actor: Node3D) -> void:
	worm.process_mode = Node.PROCESS_MODE_INHERIT
	worm.add_to_group(&"enemy")
	worm.swarm.join(worm)
	worm.navigation.movement_enabled = true
	worm.alarm.enabled = true
	worm.hurtbox.monitoring = true
	var eyes := worm.perception
	Events.noise_emitted.connect(eyes._on_noise_emitted)
	if not is_instance_valid(actor):
		worm.state_machine.transition_to(&"Wander")
		return
	eyes.target = actor
	eyes.last_seen_position = actor.global_position
	eyes.is_alerted = true
	eyes.suspicion = 1.0
	worm.face(actor.global_position, 1.0)
	worm.state_machine.transition_to(&"Alerted")


func restore_empty(count: int) -> void:
	# Completed work does not respawn its guards or grant kill XP.
	released = mini(count, cells.size())
	for i in released:
		cells[i].unseal()
		worms[i].hide()
		worms[i].queue_free()
