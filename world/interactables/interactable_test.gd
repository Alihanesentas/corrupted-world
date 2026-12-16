extends Node3D
## Interactable test scene (3.6, 6.5): the real player and camera in y's greybox map,
## with a terminal, a switch 2 m beside it (closest-one focus) and a one-shot pickup
## near the start. Only shows that the signal arrives: what a terminal or a door
## really does is 7.1. F2 toggles the ASCII view to check the prompt over it.

## Seconds the switch stays off after a pull (shows enabled turning back on).
@export var switch_off_seconds: float = 2.0

@onready var _world: Node3D = $World
@onready var _player: Node3D = $Player
@onready var _items: Node3D = $Items
@onready var _terminal: Interactable = $Items/Terminal/Interactable
@onready var _switch: Interactable = $Items/Switch/Interactable
@onready var _pickup: Interactable = $Items/Pickup/Interactable


func _ready() -> void:
	var start := (_world.get_node("Navigation/Hub/Markers/PlayerStart") as Node3D).global_position
	_player.global_position = start
	_items.global_position = start
	_world.get_node("GreyboxPreview/PlayerReference").visible = false
	_terminal.interacted.connect(_on_terminal_used)
	_switch.interacted.connect(_on_switch_pulled)
	_pickup.interacted.connect(_on_pickup_taken)


func _on_terminal_used(actor: Node3D) -> void:
	print("[interactable_test] terminal used by ", actor.name)


## Off for a moment, then back on: the prompt returns if the player is still in reach.
func _on_switch_pulled(actor: Node3D) -> void:
	print("[interactable_test] switch pulled by ", actor.name, "; off for ", switch_off_seconds, " s")
	_switch.enabled = false
	await get_tree().create_timer(switch_off_seconds).timeout
	_switch.enabled = true


## one_shot already turned it off; hiding the crystal is the demo's part.
func _on_pickup_taken(actor: Node3D) -> void:
	print("[interactable_test] pickup taken by ", actor.name)
	(_pickup.get_parent() as Node3D).visible = false
