class_name Interactable
extends Area3D
## Something the player can use with the interact action (3.6): a terminal, a
## switch, a door, a box, later an NPC. Put it under the object as a child Area3D
## with its own CollisionShape3D: the shape is the reach. When the player is in
## reach of several, only the closest one is "focused"; the focused one shows the
## prompt (6.5) and takes the interact key, then emits interacted. What using it
## does is up to the owner: connect interacted.
##
## No autoload and no player code: every Interactable hears the player's body on
## its own area, and the ones in reach share a static list. Takedowns win: while
## Events.takedown_prompt is showing a target, nothing here is focused.
## Layer: interactable (8). Mask: player (2).

## The player pressed interact on this object (or interact() was called).
signal interacted(actor: Node3D)
## This object got or lost the focus (its prompt shows or hides). For highlights.
signal focus_changed(focused: bool)

## Off = no prompt and the key does nothing. Turning it back on while the player is
## still in reach brings the prompt back.
@export var enabled: bool = true:
	set(value):
		enabled = value
		if is_inside_tree():
			Interactable._refresh()
## Turns itself off after the first use (pickups).
@export var one_shot: bool = false
## The verb in the prompt: "[E] Use", "[E] Open", "[E] Talk".
@export var action_text: String = "Use"
## The prompt's look. Empty: a child InteractPrompt is used, or a default one is
## made at prompt_height the first time this gets the focus.
@export var prompt: InteractPrompt
## Height of the default prompt's point above this area's origin, in metres.
@export var prompt_height: float = 1.6

## Interactables in the tree; the last one leaving resets the static state below.
static var _count: int = 0
## Interactables whose area the player's body is in.
static var _near: Array[Interactable] = []
## The one showing the prompt and taking the key, or null.
static var _focused: Interactable = null
## The player's body, remembered from the last body_entered.
static var _player: Node3D = null
## A takedown prompt is up (Events.takedown_prompt): it gets the key, not us.
static var _takedown_open: bool = false


func _init() -> void:
	collision_layer = 1 << 7  # interactable (8)
	collision_mask = 1 << 1  # player (2)


func _enter_tree() -> void:
	Interactable._count += 1


func _ready() -> void:
	monitorable = false
	set_process(false)
	set_process_unhandled_input(false)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	Events.takedown_prompt.connect(_on_takedown_prompt)


func _exit_tree() -> void:
	Interactable._count -= 1
	Interactable._near.erase(self)
	if Interactable._count <= 0:
		Interactable._reset()
	elif Interactable._focused == self:
		Interactable._refresh()


## Uses the object from code, as the key does. false = it is off.
func interact(actor: Node3D) -> bool:
	if not enabled or not is_inside_tree():
		return false
	interacted.emit(actor)
	if one_shot:
		enabled = false
	return true


func is_focused() -> bool:
	return Interactable._focused == self


## The Interactable showing the prompt now, or null.
static func focused() -> Interactable:
	return _focused


## Static state for the tests.
static func _debug_state() -> Dictionary:
	return {
		"count": _count,
		"near": _near.size(),
		"focused": _focused,
		"player": _player,
		"takedown_open": _takedown_open,
	}


## Picks the focus again: the closest enabled one in reach, none while a takedown
## prompt is up. Runs on enter/exit, enabled and takedown changes; per frame only
## while two or more are in reach (the focused one's _process).
static func _refresh() -> void:
	var best: Interactable = null
	if not _takedown_open and is_instance_valid(_player):
		var best_distance := INF
		for item in _near:
			if not is_instance_valid(item) or not item.enabled or not item.is_inside_tree():
				continue
			var offset := item.global_position - _player.global_position
			offset.y = 0.0
			var distance := offset.length_squared()
			if distance < best_distance:
				best = item
				best_distance = distance
	if best == _focused:
		return
	var old := _focused
	_focused = best
	if is_instance_valid(old):
		old._set_focus(false)
	if best != null:
		best._set_focus(true)


## No Interactable is left (scene change, back to menu, restart): nothing of the
## old scene may stay in the static state.
static func _reset() -> void:
	_count = 0
	_near.clear()
	_focused = null
	_player = null
	_takedown_open = false


func _set_focus(on: bool) -> void:
	set_process(on)
	set_process_unhandled_input(on)
	if on:
		_get_prompt().show_prompt(action_text)
	elif prompt != null:
		prompt.hide_prompt()
	focus_changed.emit(on)


func _get_prompt() -> InteractPrompt:
	if prompt == null:
		for child in get_children():
			if child is InteractPrompt:
				prompt = child
				break
	if prompt == null:
		prompt = InteractPrompt.new()
		prompt.name = "InteractPrompt"
		prompt.position = Vector3.UP * prompt_height
		add_child(prompt)
	return prompt


## Only while focused. With two or more in reach the closest may change as the
## player walks.
func _process(_delta: float) -> void:
	if Interactable._near.size() > 1:
		Interactable._refresh()


## Only while focused. A takedown in reach already took the key (it marks it
## handled), and while its prompt is up this one is not focused anyway.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact") and not event.is_echo() and interact(Interactable._player):
		get_viewport().set_input_as_handled()


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group(&"player"):
		return
	Interactable._player = body
	if not Interactable._near.has(self):
		Interactable._near.append(self)
	Interactable._refresh()


func _on_body_exited(body: Node3D) -> void:
	if not body.is_in_group(&"player"):
		return
	Interactable._near.erase(self)
	Interactable._refresh()


func _on_takedown_prompt(target: TakedownTarget, real_seconds_left: float) -> void:
	var open := target != null and real_seconds_left > 0.0
	if open == Interactable._takedown_open:
		return  # every Interactable hears it; the first one did the work.
	Interactable._takedown_open = open
	Interactable._refresh()
