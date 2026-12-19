class_name SkillFlash
extends CanvasLayer
## A full-screen colour flash above the ASCII pass (x, 18 Dec 2026, SkillFx): big skills hit
## the whole screen for a moment. Real time, so a slow motion does not stretch it.
## Canvas layer 13 (see .claude/architecture.md). Frees itself.

const LAYER := 13


## Flashes `color` (alpha = strength) over the screen and fades it out over `seconds`.
static func play(parent: Node, color: Color, seconds: float) -> SkillFlash:
	var flash := SkillFlash.new()
	flash.layer = LAYER
	var rect := ColorRect.new()
	rect.name = "Rect"
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.add_child(rect)
	parent.add_child(flash)
	var tween := flash.create_tween().set_ignore_time_scale()
	tween.tween_property(rect, "color:a", 0.0, seconds).from(color.a) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(flash.queue_free)
	return flash
