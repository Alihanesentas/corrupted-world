## Animates only airborne rack contents. Landed items stay in the same MultiMeshes.
extends RefCounted

const Contents := preload("res://world/props/storage_rack_contents.gd")

class Drop:
	var item: Contents.Item
	var rack: int
	var place: Transform3D
	var start: Vector3
	var end: Vector3
	var yaw: float
	var duration: float
	var elapsed: float = 0.0

	func advance(delta: float) -> Transform3D:
		elapsed += delta
		var t := minf(elapsed / duration, 1.0)
		# Slide clear of the shelf lip before accelerating downwards.
		var fall := maxf(0.0, (t - 0.28) / 0.72)
		var lip := Vector3(start.x, start.y, signf(start.z) * 0.59)
		var center := start.lerp(lip, minf(t / 0.28, 1.0)) if t < 0.28 else lip.lerp(end, fall)
		center.y = lerpf(start.y, end.y, fall * fall)
		var pose := place * Transform3D(Basis(Vector3.UP, yaw * fall), center)
		item.draw(rack, pose.translated_local(-start))
		return pose

	# The vertical player capsule against the yawed item box, in item space.
	func touches(pose: Transform3D, feet: Vector3, capsule: CapsuleShape3D) -> bool:
		var local := pose.inverse() * feet
		var half := item.half_size
		var radius := capsule.radius
		var dx := maxf(absf(local.x) - half.x, 0.0)
		var dz := maxf(absf(local.z) - half.z, 0.0)
		var dy := maxf(maxf(local.y + radius, -local.y - capsule.height + radius) - half.y, 0.0)
		return dx * dx + dy * dy + dz * dz <= radius * radius


var airborne: Array[Drop] = []
var hit: bool = false


func release(contents: Contents, rack: int, rng: RandomNumberGenerator, seconds: Vector2) -> void:
	contents.empty[rack] = true
	for item in contents.items:
		var drop := Drop.new()
		drop.item = item
		drop.rack = rack
		drop.place = contents.places[rack]
		drop.start = item.body.original.origin
		var side := signf(drop.start.z)
		var upper := drop.start.y > 1.0
		var height := item.half_size.y + 0.015
		var depth := 1.91 if upper else 1.49
		if item.is_tray:
			# Each column of five trays fans out into a shallow pile near the rack.
			var layer := item.body.offset % 5
			height += layer * item.half_size.y * 2.0
			depth = (1.11 if upper else 0.67) + (2 - layer) * 0.016
		drop.end = Vector3(drop.start.x, height, side * depth)
		drop.yaw = rng.randf_range(-0.09, 0.09) if item.is_tray else rng.randf_range(-0.35, 0.35)
		drop.duration = lerpf(seconds.x, seconds.y, drop.start.y * 0.5)
		airborne.append(drop)


func advance(delta: float, feet: Vector3, capsule: CapsuleShape3D, health: HealthComponent,
		damage: int) -> void:
	for i in range(airborne.size() - 1, -1, -1):
		var drop := airborne[i]
		var pose := drop.advance(delta)
		if not hit and health and capsule and drop.touches(pose, feet, capsule):
			hit = health.take_damage(damage)
		if drop.elapsed >= drop.duration:
			airborne.remove_at(i)
