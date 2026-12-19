extends Node
## Player settings (8.3): bus volumes, fullscreen and screen shake, kept in a small
## config file so they survive a restart. Decided 18 Dec 2026 (x): save volume +
## fullscreen; 19 Dec 2026 (x): a screen shake slider (0-100 %), because the shake
## moves the ASCII glyphs and some players may want less of it.
## Applied once at startup; menus change them through set_volume / set_fullscreen.
## Only values the player changed are written, so the bus layout's defaults
## (the quieter Music bus) stay in charge until then.

signal changed

const SECTION_AUDIO := "audio"
const SECTION_VIDEO := "video"

## Tests point this at a throwaway file so they never touch the player's settings.
var path: String = "user://settings.cfg"

var _config := ConfigFile.new()


func _ready() -> void:
	load_settings()


## Reads the file (if any) and applies every value in it.
func load_settings() -> void:
	_config = ConfigFile.new()
	if _config.load(path) != OK:
		return
	var buses: PackedStringArray = []
	if _config.has_section(SECTION_AUDIO):
		buses = _config.get_section_keys(SECTION_AUDIO)
	for bus_name in buses:
		_apply_volume(StringName(bus_name), float(_config.get_value(SECTION_AUDIO, bus_name, 1.0)))
	if _config.has_section_key(SECTION_VIDEO, "fullscreen"):
		_apply_fullscreen(bool(_config.get_value(SECTION_VIDEO, "fullscreen", false)))


## Linear volume 0..1 of a bus (what the menu slider shows).
func get_volume(bus_name: StringName) -> float:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus < 0:
		return 1.0
	if AudioServer.is_bus_mute(bus):
		return 0.0
	return db_to_linear(AudioServer.get_bus_volume_db(bus))


func set_volume(bus_name: StringName, linear: float) -> void:
	_apply_volume(bus_name, linear)
	_config.set_value(SECTION_AUDIO, String(bus_name), clampf(linear, 0.0, 1.0))
	_save()


## What the player chose (saved), else the window's mode now. Not read back from the
## window after a change: macOS animates into fullscreen and reports "windowed" meanwhile.
func is_fullscreen() -> bool:
	if _config.has_section_key(SECTION_VIDEO, "fullscreen"):
		return bool(_config.get_value(SECTION_VIDEO, "fullscreen"))
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


## Screen shake strength 0..1 (CameraRig scales its shake by this). 1 = full.
func get_shake() -> float:
	return clampf(float(_config.get_value(SECTION_VIDEO, "shake", 1.0)), 0.0, 1.0)


func set_shake(strength: float) -> void:
	_config.set_value(SECTION_VIDEO, "shake", clampf(strength, 0.0, 1.0))
	_save()


func set_fullscreen(on: bool) -> void:
	_apply_fullscreen(on)
	_config.set_value(SECTION_VIDEO, "fullscreen", on)
	_save()


## The saved value, or null if the player never changed it (used by tests).
func saved_value(section: String, key: String) -> Variant:
	return _config.get_value(section, key, null)


func _apply_volume(bus_name: StringName, linear: float) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus < 0:
		return
	AudioServer.set_bus_mute(bus, linear <= 0.0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(linear, 0.0001)))


func _apply_fullscreen(on: bool) -> void:
	# The headless test runner has no window to change.
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)


func _save() -> void:
	if _config.save(path) != OK:
		push_warning("Settings: could not write %s" % path)
	changed.emit()
