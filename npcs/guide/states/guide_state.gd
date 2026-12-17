class_name GuideState
extends State
## Base for the Guide's states: typed access to the Guide and listen(), so a state reacts
## to a signal only while it is active. Subclasses that override exit() call super().

var guide: Guide:
	get:
		return actor as Guide

var _connections: Array[Array] = []


func listen(sig: Signal, handler: Callable) -> void:
	sig.connect(handler)
	_connections.append([sig, handler])


func exit() -> void:
	for pair in _connections:
		var sig: Signal = pair[0]
		if sig.is_connected(pair[1]):
			sig.disconnect(pair[1])
	_connections.clear()
