class_name AnimationLibraryLoader
extends Node
## Adds the clips of another model file that shares this skeleton (e.g. UAL2)
## to a character's AnimationPlayer as an extra library, so they play as
## "<library_name>/<clip>". Clips listed in mirrored_clips are also mirrored
## left-right (AnimationMirror) into "<mirror_library>/<clip>". Runs in _ready,
## before the AnimationTree needs the clips.

@export var animation_player: AnimationPlayer
## The character's skeleton (bone names, parents and rest poses for mirroring).
@export var skeleton: Skeleton3D
## The model file whose clips are borrowed; only its AnimationPlayer is used.
@export var source: PackedScene
@export var library_name: StringName = &"ual2"
## Clip names (inside source) to also add mirrored.
@export var mirrored_clips: Array[StringName] = []
@export var mirror_library: StringName = &"mirror"
## Clip names (inside source) that should loop.
@export var looping_clips: Array[StringName] = []


func _ready() -> void:
	var instance := source.instantiate()
	var source_player := instance.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var library := source_player.get_animation_library(&"")
	instance.free()  # only the library is kept; it is a shared resource
	for clip in looping_clips:
		if library.has_animation(clip):
			library.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	animation_player.add_animation_library(library_name, library)
	if not mirrored_clips.is_empty():
		animation_player.add_animation_library(mirror_library, _mirror(library))


func _mirror(library: AnimationLibrary) -> AnimationLibrary:
	var mirrored := AnimationLibrary.new()
	var prefix := String(animation_player.get_node(animation_player.root_node).get_path_to(skeleton))
	for clip in mirrored_clips:
		if library.has_animation(clip):
			mirrored.add_animation(clip, AnimationMirror.mirror(library.get_animation(clip), skeleton, prefix))
		else:
			push_warning("AnimationLibraryLoader: no clip %s to mirror" % clip)
	return mirrored
