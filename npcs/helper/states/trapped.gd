extends HelperState
## Trapped: where the game starts it (x, 15 Dec): stuck in Memory among Bugs. It stays put,
## calls for help over its head and cannot be used while a living enemy is near. Once the
## area is clear the player can free it with interact; then it joins for good (Follow).

## Seconds between two "is the area clear?" checks.
@export var check_interval: float = 0.3
@export var help_text: String = "[ HELP ]"
@export var turn_speed: float = 4.0

var _check_left: float = 0.0


func enter(_previous: StringName, _data: Dictionary) -> void:
	helper.navigation.stop()
	helper.guide_label.text = help_text
	helper.guide_label.visible = true
	helper.join_interact.enabled = false
	_check_left = 0.0
	listen(helper.join_interact.interacted, _on_interacted)


func physics_update(delta: float) -> void:
	var enemy := helper.threat_sense.nearest_threat()
	if enemy:
		turn_toward(helper.threat_sense.last_seen_position(enemy), turn_speed, delta)
	_check_left -= delta
	if _check_left > 0.0:
		return
	_check_left = check_interval
	var clear := helper.threat_sense.living_nearby_count() == 0
	if helper.join_interact.enabled != clear:
		helper.join_interact.enabled = clear
		helper.guide_label.visible = not clear


func exit() -> void:
	super()
	helper.join_interact.enabled = false
	helper.guide_label.visible = false


func _on_interacted(_actor: Node3D) -> void:
	helper.joined.emit()
	request(&"Follow")
