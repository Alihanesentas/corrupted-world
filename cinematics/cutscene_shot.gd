class_name CutsceneShot
extends Resource
## One shot of a Cutscene (x 19 Dec 2026, cinematics decision 5a: data, not code). The camera
## glides from cam_from to cam_to while looking from look_from to look_to; terminal lines are
## typed into the corner log; a title can sit in the middle. New cinematics are new .tres files.

## Seconds the shot lasts (scaled by nothing: cutscenes run in real time).
@export var duration: float = 5.0
@export var cam_from: Vector3 = Vector3(0, 20, 30)
@export var cam_to: Vector3 = Vector3(0, 20, 30)
@export var look_from: Vector3 = Vector3.ZERO
@export var look_to: Vector3 = Vector3.ZERO
@export_range(20.0, 90.0) var fov: float = 40.0
## Lines typed into the terminal log, one after another.
@export var lines: PackedStringArray = []
## Characters per second while typing.
@export var type_speed: float = 45.0
## Big centred text (title cards). Empty: none.
@export var title: String = ""
## Covers the world in black for this shot (boot screens, the learned list).
@export var black: bool = false
## 0..1: how hard the screen glitches (scrambled glyph rows, flicker).
@export_range(0.0, 1.0) var glitch: float = 0.0
## A white flash when the shot starts.
@export var flash: bool = false
## A light swells and fades at look_to (a region coming back online).
@export var light_pulse: bool = false
@export var light_color: Color = Color(0.45, 1.0, 0.6)
## The player: "keep" leaves it, "hide" hides it, "spawn" shows it with a glitch-in.
@export_enum("keep", "hide", "spawn") var player: String = "keep"
## Shows LearnedLog's lines in the log (the outro's "what you learned").
@export var show_learned: bool = false
## Kept in the short version that plays once the cutscene has been seen.
@export var in_short: bool = false
## Optional: calls call_method on every node in call_group when the shot starts.
@export var call_group: StringName = &""
@export var call_method: StringName = &""
