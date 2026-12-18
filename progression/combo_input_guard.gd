class_name ComboInputGuard
extends Node
## As a child of PlayerCombat, see unhandled presses before its attack buffer.

var combat: PlayerCombat


func _unhandled_input(event: InputEvent) -> void:
	var tracker := combat.tracker as LevelComboTracker
	if tracker == null or tracker.step != 3:
		return
	var slot: int
	if event.is_action_pressed(&"attack_light"):
		slot = 0
	elif event.is_action_pressed(&"attack_heavy"):
		slot = 1
	else:
		return
	# Let combat reset an expired window, including one extended by a dodge.
	if combat.current == null:
		combat.next_attack_for(slot)
	if tracker.is_locked(combat.weapon_in(slot)):
		# During a swing the last press must replace any earlier queued choice.
		# LevelComboTracker rejects it when the swing ends. Between hits, consume
		# it now so it cannot start a fresh chain when the combo window expires.
		if combat.current == null:
			get_viewport().set_input_as_handled()
		tracker.finisher_blocked.emit()
