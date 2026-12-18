class_name MusicMute
extends Node
## Silences one audio bus (the Music bus) while something is on screen: fades its volume down
## over fade_time, then mutes it; unmute() brings it back at once at its old volume. Only the
## bus is touched at run time, never the layout file or the players on it.

@export var bus: StringName = &"Music"
@export_range(0.0, 2.0, 0.05) var fade_time: float = 0.2
## Volume the fade ends at, right before the bus is muted.
@export var fade_floor_db: float = -40.0

var _index: int = -1
var _saved_db: float = 0.0
var _muted: bool = false
var _tween: Tween


func _ready() -> void:
	_index = AudioServer.get_bus_index(bus)


## A scene change frees the panel while it is open: the bus must not stay silent.
func _exit_tree() -> void:
	unmute()


func is_muted() -> bool:
	return _muted


func mute() -> void:
	if _muted or _index < 0:
		return
	_muted = true
	_saved_db = AudioServer.get_bus_volume_db(_index)
	_kill_tween()
	_tween = create_tween()
	_tween.tween_method(_set_db, _saved_db, fade_floor_db, fade_time)
	_tween.tween_callback(AudioServer.set_bus_mute.bind(_index, true))


func unmute() -> void:
	if not _muted:
		return
	_muted = false
	_kill_tween()
	AudioServer.set_bus_mute(_index, false)
	AudioServer.set_bus_volume_db(_index, _saved_db)


func _set_db(db: float) -> void:
	AudioServer.set_bus_volume_db(_index, db)


func _kill_tween() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
