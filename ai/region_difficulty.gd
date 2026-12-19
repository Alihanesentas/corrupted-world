class_name RegionDifficulty
extends RefCounted
## The difficulty curve over the map, as data (x, 18 Dec 2026). The same Bug or Worm .tres is
## used everywhere; an enemy placed under a region gets extra StatBlock points from this table,
## on its own copy of the data. Memory, the first region, stays as the .tres says.
## The deeper the region, the more Integrity (HP) and, near Storage, Power (damage) and Clock
## (speed). An enemy outside any listed region (test scenes, spawned elsewhere) is unchanged.
##
## The region is found by name: the region scenes are instanced in world/world.tscn as Memory,
## Network, Quarantine, DeadLink and RecycleBin, and the enemies sit under them.

## Region node name -> extra [integrity, power, clock] points.
const BONUS: Dictionary[StringName, Vector3i] = {
	&"Memory": Vector3i(0, 0, 0),
	&"Quarantine": Vector3i(1, 0, 0),
	&"Network": Vector3i(2, 0, 0),
	&"DeadLink": Vector3i(2, 1, 0),
	&"RecycleBin": Vector3i(3, 2, 1),
}


## The data `enemy` should use: `data` itself, or a stronger copy when it stands in a region
## with a bonus. Call it in the enemy's _ready before reading HP or damage from the data.
static func data_for(enemy: Node, data: EnemyData) -> EnemyData:
	if data == null or data.stats == null:
		return data
	var bonus := bonus_for(enemy)
	if bonus == Vector3i.ZERO:
		return data
	var copy := data.duplicate() as EnemyData
	copy.stats = data.stats.duplicate() as StatBlock
	copy.stats.integrity += bonus.x
	copy.stats.power += bonus.y
	copy.stats.clock += bonus.z
	return copy


## Extra points for the region `enemy` stands in (the nearest listed ancestor).
static func bonus_for(enemy: Node) -> Vector3i:
	var node := enemy.get_parent()
	while node != null:
		if BONUS.has(StringName(node.name)):
			return BONUS[StringName(node.name)]
		node = node.get_parent()
	return Vector3i.ZERO
