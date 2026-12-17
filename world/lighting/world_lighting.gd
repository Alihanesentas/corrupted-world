class_name WorldLighting
extends Node3D
## The game's lighting (1.8, x 17 Dec 2026), kept out of y's world.tscn: a dark environment,
## one dim cool sun (the only shadow caster, low quality, 40 m), a RegionLight over each
## region and the ObjectiveBeam. On ready it removes the world's greybox preview light and
## environment (two WorldEnvironments would fight) and hangs each RegionLight over its region.

@export var world: Node3D
## Greybox preview nodes inside the world that this scene replaces.
@export var replaced_paths: Array[NodePath] = [
	^"GreyboxPreview/WorldEnvironment", ^"GreyboxPreview/Sun"]


func _ready() -> void:
	if not world:
		return
	for path in replaced_paths:
		var old := world.get_node_or_null(path)
		if old:
			old.get_parent().remove_child(old)
			old.queue_free()
	for light in region_lights():
		var region := world.get_node_or_null(light.region_path) as Node3D
		if region:
			light.global_position = region.global_position + Vector3.UP * light.height
		else:
			push_warning("WorldLighting: no region at %s" % light.region_path)


func region_lights() -> Array[RegionLight]:
	var lights: Array[RegionLight] = []
	for child in get_node(^"Regions").get_children():
		if child is RegionLight:
			lights.append(child)
	return lights
