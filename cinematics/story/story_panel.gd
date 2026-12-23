class_name StoryPanel
extends Resource
## One panel of a story reel (x 23 Dec 2026, story animation decisions all a): a moving ASCII
## drawing (`scene`, drawn by StoryArt) with narrator lines typed under it. Panels are data:
## a new panel is a new entry in the reel's .tres, a new drawing is a new scene in StoryArt.

## Seconds on screen.
@export var duration: float = 6.0
## Which StoryArt drawing plays; its animation runs from 0 to 1 over `duration`.
@export var scene: StringName = &"monitor"
## Narrator lines, typed one after the other under the drawing.
@export var lines: PackedStringArray = []
## Characters typed per second.
@export var type_speed: float = 34.0
## Colour of the drawing.
@export var colour: Color = Color(0.55, 1.0, 0.65)
## UiSfx role played when the panel starts ("" for none): key, ok, error, ping, glitch...
@export var sfx: StringName = &""
## 0..1: how much the whole screen flickers with noise characters.
@export_range(0.0, 1.0) var glitch: float = 0.0
## Kept in the short cut that plays once the reel has been seen.
@export var in_short: bool = false
