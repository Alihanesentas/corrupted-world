class_name VirusState
extends State
## Base for the Virus boss's states. Typed access to the boss and listen(): a state connects
## to the signals it cares about when it starts and is cut off when it ends, so only the
## active state reacts (same pattern as BugState). Subclasses that override exit() call super().

var boss: VirusBoss:
	get:
		return actor as VirusBoss

var _connections: Array[Array] = []


## Connects handler to sig until this state exits.
func listen(sig: Signal, handler: Callable) -> void:
	sig.connect(handler)
	_connections.append([sig, handler])


func exit() -> void:
	# A wind-up cut short (phase shift, stagger, reset) must not leave its warning up.
	if boss != null:
		boss.end_telegraph()
	for c in _connections:
		var sig: Signal = c[0]
		if sig.is_connected(c[1]):
			sig.disconnect(c[1])
	_connections.clear()
