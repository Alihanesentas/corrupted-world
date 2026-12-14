class_name BugState
extends State
## Base for the Bug's states. Gives typed access to the Bug and a listen() helper: a state
## connects to the sensor signals it cares about when it starts and is cut off when it ends,
## so only the active state reacts. Subclasses that override exit() must call super().

var bug: Bug:
	get:
		return actor as Bug

var _connections: Array[Array] = []
var _reach_check_left: float = 0.0


## Connects handler to sig until this state exits.
func listen(sig: Signal, handler: Callable) -> void:
	sig.connect(handler)
	_connections.append([sig, handler])


## The calm states (Patrol, Return) react the same way to what the senses report:
## a noticed target is chased; a sound, or a half-full suspicion meter, is worth a look;
## another enemy's alarm sends it running to where the target was seen (5.3).
func listen_for_trouble() -> void:
	listen_for_target()
	listen(bug.perception.noise_heard, _on_noise)
	listen(bug.perception.suspicion_changed, _on_suspicion)
	listen(bug.alarm.alarm_received, _on_alarm)


## A noticed target is chased from any calm or searching state.
func listen_for_target() -> void:
	listen(bug.perception.target_spotted, _on_spotted)


func _on_spotted(_target: Node3D) -> void:
	request(&"Chase")


## For Patrol and Return, from physics_update: a target that is still noticed and seen but
## was out of reach is chased again once a path leads to it. Checked every
## reach_check_interval, not every frame, so the Bug does not flip between Chase and Return.
func check_reachable_target(delta: float) -> void:
	_reach_check_left -= delta
	if _reach_check_left > 0.0:
		return
	_reach_check_left = bug.reach_check_interval
	var target := bug.target()
	if target != null and bug.perception.is_alerted and bug.perception.can_see_target \
			and bug.can_reach(target.global_position):
		request(&"Chase")


func _on_noise(noise_position: Vector3, _source: Node3D) -> void:
	request(&"Investigate", {"position": noise_position})


func _on_suspicion(value: float) -> void:
	if value >= bug.investigate_suspicion and not bug.perception.is_alerted:
		request(&"Investigate", {"position": bug.perception.last_seen_position})


## Not a chase: the Bug has not seen the target itself, so it runs to the spot and looks
## around (y, 14 Dec). It does not pass the alarm on; it raises its own only if it sees the
## target there and starts a chase. No path or stuck on the way: Investigate gives up (Return).
func _on_alarm(target_position: Vector3, _from: EnemyAlarm) -> void:
	request(&"Investigate", {"position": target_position, "speed": bug.chase_speed()})


func exit() -> void:
	for c in _connections:
		var sig: Signal = c[0]
		if sig.is_connected(c[1]):
			sig.disconnect(c[1])
	_connections.clear()
	# The next visit waits a full interval before its first reach check.
	_reach_check_left = bug.reach_check_interval
