class_name MapGrid
extends RefCounted
## The map screen's grid (8.5, x 17 Dec 2026): the level seen from above, cut into text cells.
## A cell is walkable when the walk map (navmesh) covers its middle. Built once from the
## navmesh polygons, so the map follows the world when y changes it and the walk map is
## baked again. Pure data, no nodes: the screen draws it, the test checks it.
##
## Axes: world x → column (east is right), world z → row (north, -z, is up).

## The level's floor seen from above, in world x/z metres.
var bounds := Rect2()
var columns: int = 0
var rows: int = 0
## Metres per cell: x across a column, y (world z) down a row.
var cell_size := Vector2.ONE
## One byte per cell, row by row: 1 walkable, 0 not.
var cells := PackedByteArray()


## Builds a grid `columns` wide over every polygon of `meshes`. `glyph_aspect` is a glyph's
## width over its line height: rows are that much taller, so the map is not squashed.
static func from_navmeshes(meshes: Array[NavigationMesh], columns_wide: int,
		glyph_aspect: float, margin: float = 2.0) -> MapGrid:
	var polygons: Array[PackedVector2Array] = []
	for mesh in meshes:
		if mesh:
			polygons.append_array(flat_polygons(mesh))
	return from_polygons(polygons, columns_wide, glyph_aspect, margin)


static func from_polygons(polygons: Array[PackedVector2Array], columns_wide: int,
		glyph_aspect: float, margin: float = 2.0) -> MapGrid:
	var grid := MapGrid.new()
	if polygons.is_empty() or columns_wide <= 0:
		return grid
	var area := Rect2(polygons[0][0], Vector2.ZERO)
	for polygon in polygons:
		for point in polygon:
			area = area.expand(point)
	grid.bounds = area.grow(margin)
	grid.columns = columns_wide
	var width := grid.bounds.size.x / columns_wide
	grid.cell_size = Vector2(width, width / maxf(glyph_aspect, 0.05))
	grid.rows = maxi(1, ceili(grid.bounds.size.y / grid.cell_size.y))
	grid.cells.resize(grid.columns * grid.rows)
	grid.cells.fill(0)
	for polygon in polygons:
		grid._fill(polygon)
	return grid


## Every polygon of a navmesh as x/z points (height dropped).
static func flat_polygons(mesh: NavigationMesh) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var vertices := mesh.get_vertices()
	for i in mesh.get_polygon_count():
		var flat := PackedVector2Array()
		for index in mesh.get_polygon(i):
			var v: Vector3 = vertices[index]
			flat.append(Vector2(v.x, v.z))
		if flat.size() >= 3:
			out.append(flat)
	return out


## The cell a world position falls in (may be outside the grid: check has_cell).
func cell_of(world_position: Vector3) -> Vector2i:
	var local := Vector2(world_position.x, world_position.z) - bounds.position
	return Vector2i(floori(local.x / cell_size.x), floori(local.y / cell_size.y))


## A cell's middle in world x/z.
func cell_centre(cell: Vector2i) -> Vector2:
	return bounds.position + (Vector2(cell) + Vector2(0.5, 0.5)) * cell_size


func has_cell(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < columns and cell.y < rows


func is_walkable(cell: Vector2i) -> bool:
	return has_cell(cell) and cells[cell.y * columns + cell.x] == 1


## Same cell clamped onto the grid (a marker outside the map sits on its border).
func clamp_cell(cell: Vector2i) -> Vector2i:
	return Vector2i(clampi(cell.x, 0, columns - 1), clampi(cell.y, 0, rows - 1))


## Marks the cells whose middle lies inside the polygon. A polygon too thin to hold any cell
## middle still marks the cell under its own middle, so narrow bridges and ledges show.
func _fill(polygon: PackedVector2Array) -> void:
	var box := Rect2(polygon[0], Vector2.ZERO)
	var middle := Vector2.ZERO
	for point in polygon:
		box = box.expand(point)
		middle += point
	middle /= polygon.size()
	var first := cell_of(Vector3(box.position.x, 0, box.position.y))
	var last := cell_of(Vector3(box.end.x, 0, box.end.y))
	var marked := false
	for row in range(maxi(first.y, 0), mini(last.y, rows - 1) + 1):
		for column in range(maxi(first.x, 0), mini(last.x, columns - 1) + 1):
			var cell := Vector2i(column, row)
			if Geometry2D.is_point_in_polygon(cell_centre(cell), polygon):
				cells[row * columns + column] = 1
				marked = true
	if not marked:
		var own := cell_of(Vector3(middle.x, 0, middle.y))
		if has_cell(own):
			cells[own.y * columns + own.x] = 1
