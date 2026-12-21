## A screen-only carry badge, with separate scan and breach notices.
extends CanvasLayer

const Art := preload("res://world/regions/quarantine/quarantine_art.gd")

@onready var badge: Label = $Badge
@onready var notice: Label = $Notice
@onready var breach: Label = $Breach
@onready var meter: Label = $Meter
var _message: Tween
var _warning: Tween


func _ready() -> void:
	for label: Label in [badge, notice, breach, meter]:
		label.add_theme_font_override("font", Art.FONT)
		label.add_theme_color_override("font_outline_color", Art.INK)
		label.add_theme_constant_override("outline_size", 7)
		label.hide()
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("0b151ef2")
	panel.set_corner_radius_all(5)
	panel.border_color = Art.CYAN
	panel.border_width_left = 3
	badge.add_theme_stylebox_override("normal", panel)


func carry(title: String, scanned: bool, infected: bool) -> void:
	badge.text = "▤  " + title
	badge.modulate = Art.WHITE
	if scanned:
		badge.modulate = Art.RED if infected else Art.MINT
	badge.show()


func alert() -> void:
	if _warning:
		_warning.kill()
	breach.show()
	_warning = create_tween()
	_warning.tween_interval(1.5)
	_warning.tween_callback(breach.hide)


func say(message: String, tint: Color) -> void:
	if _message:
		_message.kill()
	notice.text = message
	notice.modulate = tint
	notice.show()
	_message = create_tween()
	_message.tween_interval(1.8)
	_message.tween_callback(notice.hide)


func scanning(percent: int) -> void:
	meter.visible = percent >= 0
	if meter.visible:
		meter.text = "SCANNING   %3d%%" % percent


func clear() -> void:
	badge.hide()
	notice.hide()
	breach.hide()
	meter.hide()
