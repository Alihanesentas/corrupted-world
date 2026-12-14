class_name WormState
extends State
## Base for the Worm's states. Typed access to the Worm and its swarm, and listen(): a state
## connects to the signals it cares about when it starts and is cut off when it ends, so only
## the active state reacts. Same idea as BugState (kept as a copy, y 14 Dec: a shared enemy
## base is a later task). Subclasses that override exit() must call super().

var worm: Worm:
	get:
		return actor as Worm

var swarm: WormSwarm:
	get:
		return worm.swarm

var _connections: Array[Array] = []


## Connects handler to sig until this state exits.
func listen(sig: Signal, handler: Callable) -> void:
	sig.connect(handler)
	_connections.append([sig, handler])


func exit() -> void:
	for c in _connections:
		var sig: Signal = c[0]
		if sig.is_connected(c[1]):
			sig.disconnect(c[1])
	_connections.clear()
