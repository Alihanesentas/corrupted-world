class_name Ambience
extends Node
## Region ambience (10.3), a helper of the Sfx autoload: a quiet drone bed for the region
## the player is in, cross-faded when they move to another. When the player enters the
## tree, the region centres are read once from the world (each region node under
## World/Navigation: the middle of its Markers, else its own position); a timer then
## picks the nearest one. No per-frame work, no scene edited.

## Region node name -> drone sound (audio/sfx/amb_*.ogg). Regions not listed are skipped.
@export var beds: Dictionary = {
	"Hub": "amb_hub", "Memory": "amb_memory", "Network": "amb_network", "Storage": "amb_storage",
	"Core": "amb_core", "Quarantine": "amb_quarantine", "DeadLink": "amb_network",
	"RecycleBin": "amb_storage",
}
@export var volume_db: float = -20.0
## Seconds between "where is the player?" checks, and the cross-fade length.
@export var check_interval: float = 0.5
@export var fade_seconds: float = 2.0

## Region name -> centre (world space).
var centres: Dictionary = {}
var current: String = ""
var player: Node3D
var _sfx: Node
var _timer: Timer
var _players: Array[AudioStreamPlayer] = []
var _front: int = 0


func _ready() -> void:
	_sfx = get_parent()
	for i in 2:  # two players: the current bed and the one fading out
		var p := AudioStreamPlayer.new()
		p.bus = _sfx.bus
		p.volume_db = -80.0
		add_child(p)
		_players.append(p)
	_timer = Timer.new()
	_timer.wait_time = check_interval
	_timer.timeout.connect(_check)
	add_child(_timer)
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node.is_in_group(&"player") and node is Node3D:
		player = node
		node.tree_exiting.connect(_stop, CONNECT_ONE_SHOT)
		_find_regions.call_deferred()  # the rest of the level is still entering the tree


## Reads the region centres from the running level (once per level).
func _find_regions() -> void:
	centres.clear()
	var scene := get_tree().current_scene
	var navigation := scene.find_child("Navigation", true, false) if scene else null
	if navigation == null:
		return
	for region in navigation.get_children():
		if region is Node3D and beds.has(String(region.name)):
			centres[String(region.name)] = _centre(region)
	_timer.start()
	_check()


func _centre(region: Node3D) -> Vector3:
	var markers := region.get_node_or_null(^"Markers")
	var points: Array[Vector3] = []
	if markers:
		for marker in markers.get_children():
			if marker is Node3D:
				points.append(marker.global_position)
	if points.is_empty():
		return region.global_position
	var sum := Vector3.ZERO
	for p in points:
		sum += p
	return sum / points.size()


## The region whose centre is nearest to `point` ("" when none are known).
func nearest(point: Vector3) -> String:
	var best := ""
	var best_distance := INF
	for region: String in centres:
		var d: float = point.distance_squared_to(centres[region])
		if d < best_distance:
			best_distance = d
			best = region
	return best


func _check() -> void:
	if player == null or not is_instance_valid(player):
		return
	var region := nearest(player.global_position)
	if region == "" or region == current:
		return
	current = region
	_cross_fade(StringName(beds[region]))


func _cross_fade(sound: StringName) -> void:
	var list: Array = _sfx.variants(sound)
	if list.is_empty():
		return
	var old := _players[_front]
	_front = 1 - _front
	var new := _players[_front]
	new.stream = list[0]
	if new.stream is AudioStreamOggVorbis:
		new.stream.loop = true
	_sfx.played.emit(sound, null)
	if DisplayServer.get_name() == "headless":
		return  # no playback without a sound card
	new.play(randf() * new.stream.get_length())
	var tween := create_tween().set_parallel()
	tween.tween_property(new, "volume_db", volume_db, fade_seconds).from(-40.0)
	tween.tween_property(old, "volume_db", -60.0, fade_seconds)
	tween.chain().tween_callback(old.stop)


func _stop() -> void:
	player = null
	current = ""
	_timer.stop()
	for p in _players:
		p.stop()
