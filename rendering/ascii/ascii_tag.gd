class_name AsciiTag
extends Node
## Put under a model: the ASCII pass draws every mesh of the parent with this
## style, over any material style. The closest tag above a mesh wins.
## Skinned meshes can draw their hands with hand_style, so a held weapon never
## melts into the hand.

@export var style: AsciiStyle
## Style for the parts of a skinned mesh that follow a hand bone. Empty = none.
@export var hand_style: AsciiStyle
## A skin bone counts as a hand bone when its name starts with one of these.
@export var hand_bone_prefixes: PackedStringArray = ["hand_", "thumb_", "index_", "middle_", "ring_", "pinky_"]


## Bit mask of the hand bones of a skin, 16 bones per int (ascii_mask.gdshader).
func hand_bone_bits(skin: Skin) -> PackedInt32Array:
	var bits := PackedInt32Array()
	bits.resize(8)
	for i in mini(skin.get_bind_count(), 128):
		var bone := String(skin.get_bind_name(i))
		for prefix in hand_bone_prefixes:
			if bone.begins_with(prefix):
				bits[i / 16] |= 1 << (i % 16)
				break
	return bits
