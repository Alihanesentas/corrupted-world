class_name RootMotion
extends Node
## Turns the travel stored in attack clips into real body movement. UAL2 sword
## clips move their `root` bone (a dash goes 3.7 m). The AnimationTree is told
## that bone is the root motion track, so it keeps the model in place and
## reports how far the root moved each update; this node adds that up in world
## space and the Attack state turns it into velocity, so walls still stop it.

@export var animation_tree: AnimationTree
## The node the root bone track belongs to (its space is the motion's space).
@export var skeleton: Node3D
## Track path relative to the tree's root node.
@export var root_track: NodePath = NodePath("Armature/Skeleton3D:root")

## Travel since the last take_velocity() call, world space.
var _travel := Vector3.ZERO


func _ready() -> void:
	animation_tree.root_motion_track = root_track
	animation_tree.mixer_applied.connect(_on_mixer_applied)


## Called after every animation update; the tree's delta is in skeleton space.
func _on_mixer_applied() -> void:
	_travel += skeleton.global_basis * animation_tree.get_root_motion_position()


## Flat velocity that covers the travel since the last call over `delta`
## seconds, and starts a new count.
func take_velocity(delta: float) -> Vector3:
	var flat := Vector3(_travel.x, 0.0, _travel.z)
	_travel = Vector3.ZERO
	return flat / delta if delta > 0.0 else Vector3.ZERO


## Drops travel collected while nothing used it (call when a hit starts).
func clear() -> void:
	_travel = Vector3.ZERO
