class_name HelperState
extends State
## Base for the Helper's states: typed access to the Helper, and listen() so a state reacts to
## sensor signals only while it is active. Subclasses that override exit() must call super().

var helper: Helper:
	get:
		return actor as Helper

var _connections: Array[Array] = []


## Connects handler to sig until this state exits.
func listen(sig: Signal, handler: Callable) -> void:
	sig.connect(handler)
	_connections.append([sig, handler])


func exit() -> void:
	for pair in _connections:
		var sig: Signal = pair[0]
		if sig.is_connected(pair[1]):
			sig.disconnect(pair[1])
	_connections.clear()


## Turns the body (yaw only) toward a point, turn_speed per second.
func turn_toward(point: Vector3, turn_speed: float, delta: float) -> void:
	var to := point - helper.global_position
	if Vector2(to.x, to.z).length() < 0.1:
		return
	var yaw := atan2(-to.x, -to.z)
	helper.rotation.y = lerp_angle(helper.rotation.y, yaw, clampf(turn_speed * delta, 0.0, 1.0))
