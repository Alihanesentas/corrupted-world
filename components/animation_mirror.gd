class_name AnimationMirror
extends RefCounted
## Makes a left-right mirrored copy of a skeleton animation, so a right-handed
## sword swing becomes a left-handed one. Works in model space, so it does not
## care how each bone's own axes point:
##   1. Sample the clip and build every bone's model-space transform G.
##   2. Reflect it across the body's middle (x -> -x): M * G.
##   3. Give it to the twin bone (hand_r -> hand_l), with a fix C that makes the
##      twin's rest pose come out right: M * rest(b) * C = rest(twin).
##   4. Turn the result back into parent-relative (local) keys.

## Reflection across the YZ plane (the model's left/right middle).
const MIRROR := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)), Vector3.ZERO)


## The mirrored copy of `anim`, sampled at `fps`. `skeleton` gives bone names,
## parents and rest poses; `track_prefix` is the path before ":bone".
static func mirror(anim: Animation, skeleton: Skeleton3D, track_prefix: String, fps: float = 30.0) -> Animation:
	var count := skeleton.get_bone_count()
	var twin := _twins(skeleton)
	var rest_global := _rest_globals(skeleton)
	# Fix per bone b, used when b's motion is given to its twin.
	var fix: Array[Transform3D] = []
	for b in count:
		fix.append((MIRROR * rest_global[b]).affine_inverse() * rest_global[twin[b]])
	var tracks := _bone_tracks(anim, skeleton)
	var out := Animation.new()
	out.length = anim.length
	out.loop_mode = anim.loop_mode
	var rot_tracks := {}
	var pos_tracks := {}
	for b in count:
		var bone_path := NodePath("%s:%s" % [track_prefix, skeleton.get_bone_name(b)])
		if tracks.rot.has(b):
			rot_tracks[b] = out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(rot_tracks[b], bone_path)
		if tracks.pos.has(b):
			pos_tracks[b] = out.add_track(Animation.TYPE_POSITION_3D)
			out.track_set_path(pos_tracks[b], bone_path)
	var frames := maxi(int(ceil(anim.length * fps)), 1)
	for f in frames + 1:
		var t := minf(f / fps, anim.length)
		var mirrored := _mirrored_globals(anim, skeleton, tracks, twin, fix, t)
		for b in count:
			var parent := skeleton.get_bone_parent(b)
			var local := mirrored[b] if parent < 0 else mirrored[parent].affine_inverse() * mirrored[b]
			if rot_tracks.has(b):
				out.rotation_track_insert_key(rot_tracks[b], t, local.basis.orthonormalized().get_rotation_quaternion())
			if pos_tracks.has(b):
				out.position_track_insert_key(pos_tracks[b], t, local.origin)
	return out


## Model-space transforms of the mirrored pose at time t (index = bone).
static func _mirrored_globals(anim: Animation, skeleton: Skeleton3D, tracks: Dictionary,
		twin: PackedInt32Array, fix: Array[Transform3D], t: float) -> Array[Transform3D]:
	var count := skeleton.get_bone_count()
	var original: Array[Transform3D] = []
	original.resize(count)
	for b in count:  # parents come before children in Godot skeletons
		var rest := skeleton.get_bone_rest(b)
		var rot := rest.basis.get_rotation_quaternion()
		var pos := rest.origin
		if tracks.rot.has(b):
			rot = anim.rotation_track_interpolate(tracks.rot[b], t)
		if tracks.pos.has(b):
			pos = anim.position_track_interpolate(tracks.pos[b], t)
		var local := Transform3D(Basis(rot).scaled(rest.basis.get_scale()), pos)
		var parent := skeleton.get_bone_parent(b)
		original[b] = local if parent < 0 else original[parent] * local
	var mirrored: Array[Transform3D] = []
	mirrored.resize(count)
	for b in count:
		mirrored[twin[b]] = MIRROR * original[b] * fix[b]
	return mirrored


## twin[b] = the bone on the other side (hand_l <-> hand_r), or b itself.
static func _twins(skeleton: Skeleton3D) -> PackedInt32Array:
	var twin := PackedInt32Array()
	for b in skeleton.get_bone_count():
		var bone_name := skeleton.get_bone_name(b)
		var other := bone_name
		if bone_name.ends_with("_l"):
			other = bone_name.trim_suffix("_l") + "_r"
		elif bone_name.ends_with("_r"):
			other = bone_name.trim_suffix("_r") + "_l"
		var index := skeleton.find_bone(other)
		twin.append(index if index >= 0 else b)
	return twin


static func _rest_globals(skeleton: Skeleton3D) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	result.resize(skeleton.get_bone_count())
	for b in skeleton.get_bone_count():
		var parent := skeleton.get_bone_parent(b)
		var rest := skeleton.get_bone_rest(b)
		result[b] = rest if parent < 0 else result[parent] * rest
	return result


## {"rot": {bone: track}, "pos": {bone: track}} for the clip's bone tracks.
static func _bone_tracks(anim: Animation, skeleton: Skeleton3D) -> Dictionary:
	var found := {"rot": {}, "pos": {}}
	for i in anim.get_track_count():
		var bone_name := String(anim.track_get_path(i).get_concatenated_subnames())
		var kind := anim.track_get_type(i)
		if kind != Animation.TYPE_ROTATION_3D and kind != Animation.TYPE_POSITION_3D:
			continue
		var b := skeleton.find_bone(bone_name)
		if b < 0:
			continue
		found["rot" if kind == Animation.TYPE_ROTATION_3D else "pos"][b] = i
	return found

