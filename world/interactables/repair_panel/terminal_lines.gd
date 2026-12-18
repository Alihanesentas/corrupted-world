class_name TerminalLines
extends Resource
## What one region's repair terminal types on its screen. Lines starting with "$ " are typed
## key by key (the keyboard shows them); the others are program output and appear at once.

@export var region_id: StringName = &"memory"
@export var lines: PackedStringArray = []
