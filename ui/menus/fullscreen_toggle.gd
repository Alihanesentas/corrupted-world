class_name FullscreenToggle
extends CheckButton
## Fullscreen on/off (8.3 settings, decided 18 Dec 2026). Saved by Settings.


func _ready() -> void:
	set_pressed_no_signal(Settings.is_fullscreen())
	toggled.connect(Settings.set_fullscreen)
	Settings.changed.connect(_on_settings_changed)


## The other menu (pause vs main) may have changed it.
func _on_settings_changed() -> void:
	set_pressed_no_signal(Settings.is_fullscreen())
