extends Node
## Slows Engine.time_scale for a while. Hitstop (4.7) and slow motion (kill cam,
## 4.13) ask for a scale for some real seconds; the slowest running request wins
## and the speed found before the first request comes back when all have ended.
## Scales are relative to that speed, and if something else changes
## Engine.time_scale meanwhile, its value is kept.

## Time scale during a hitstop (0 would also stop _process timers that read delta).
@export_range(0.0, 1.0) var hit_stop_scale: float = 0.05
## Hitstop length multiplier for the hit that kills.
@export var kill_stop_multiplier: float = 1.8
## Hitstop length multiplier when the player is the one being hit.
@export var player_hurt_multiplier: float = 1.5
## Longest single hitstop in real seconds, so stacked finisher hits never feel stuck.
@export var max_hit_stop: float = 0.15

## Running requests by id: the scale asked for and the real msec it ends at.
var _requests: Dictionary[int, float] = {}
var _ends: Dictionary[int, int] = {}
var _next_id: int = 0
## Speed to return to, and the last scale this node wrote.
var _base_scale: float = 1.0
var _applied: float = 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Events.hit_landed.connect(_on_hit_landed)


## Runs the game at `scale` for `real_seconds` of wall-clock time. Returns an id
## that cancel() accepts.
func request(scale: float, real_seconds: float) -> int:
	if _requests.is_empty():
		_base_scale = Engine.time_scale
	_next_id += 1
	_requests[_next_id] = clampf(scale, 0.0, 1.0)
	_ends[_next_id] = Time.get_ticks_msec() + int(real_seconds * 1000.0)
	_apply()
	return _next_id


func cancel(id: int) -> void:
	_requests.erase(id)
	_ends.erase(id)
	_apply()


## Drops every request (scene change, respawn).
func clear() -> void:
	_requests.clear()
	_ends.clear()
	_apply()


func is_slowed() -> bool:
	return not _requests.is_empty()


func _process(_delta: float) -> void:
	if _requests.is_empty():
		return
	var now := Time.get_ticks_msec()
	var ended: Array[int] = []
	for id: int in _ends:
		if now >= _ends[id]:
			ended.append(id)
	if ended.is_empty():
		return
	for id in ended:
		_requests.erase(id)
		_ends.erase(id)
	_apply()


func _apply() -> void:
	if not is_equal_approx(Engine.time_scale, _applied):
		_base_scale = Engine.time_scale  # someone else set a speed: keep it
	var scale := 1.0
	for s: float in _requests.values():
		scale = minf(scale, s)
	_applied = _base_scale * scale
	Engine.time_scale = _applied


## Hitstop length comes from the hitbox (AttackData.hit_stop for the player's attacks).
func _on_hit_landed(hitbox: Hitbox, hurtbox: Hurtbox, killed: bool) -> void:
	var seconds := hitbox.hit_stop
	if killed:
		seconds *= kill_stop_multiplier
	if hurtbox.owner and hurtbox.owner.is_in_group(&"player"):
		seconds *= player_hurt_multiplier
	if seconds > 0.0:
		request(hit_stop_scale, minf(seconds, max_hit_stop))
