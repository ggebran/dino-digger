## One 16x16x16 block of the voxel world. It owns a mesh and a trimesh
## collider, and rebuilds both from VoxelWorld's density grid with
## marching cubes whenever it is marked dirty.
class_name VoxelChunk
extends MeshInstance3D

const SIZE := 16
const GRASS := Color(0.36, 0.55, 0.25)   # matches the surface slabs
const GRASS_ABOVE := -0.8

var coord: Vector3i               # chunk coordinate (0..11, 0..2, 0..11)
var world                         # VoxelWorld (untyped to avoid a cyclic class reference)
var body: StaticBody3D
var shape: CollisionShape3D


func setup(p_world, p_coord: Vector3i, mat: Material) -> void:
	world = p_world
	coord = p_coord
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	shape = CollisionShape3D.new()
	body.add_child(shape)
	add_child(body)


## Drops the mesh and collider (a chunk that is solid all the way through).
func clear() -> void:
	mesh = null
	shape.shape = null


## Marching cubes over this chunk's 16^3 cells.
## Example: a cell whose 4 bottom corners are solid (density 0.5) and 4 top
## corners are air (density -0.5) produces a flat quad (2 triangles) exactly
## halfway up the cell, because each crossing point is at t = 0.5/(0.5+0.5).
func build() -> void:
	var dens: PackedFloat32Array = world.density
	var mats: PackedByteArray = world.materials
	var sx: int = world.PTS.x
	var sxy: int = world.PTS.x * world.PTS.y
	var origin: Vector3i = coord * SIZE                 # grid index of this chunk's first point
	var world_min := Vector3(world.MIN)

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()

	var corner_d := PackedFloat32Array()
	corner_d.resize(8)
	var corner_i := PackedInt32Array()
	corner_i.resize(8)
	var offs := PackedInt32Array()
	for c in MCTables.CORNERS:
		offs.append(c.x + c.y * sx + c.z * sxy)
	var corners: Array = MCTables.CORNERS
	var edge_corners: Array = MCTables.EDGE_CORNERS
	var edge_table: Array = MCTables.EDGE_TABLE
	var tri_table: Array = MCTables.TRI_TABLE
	var mat_colors := {}
	for m in GameData.MATERIALS:
		mat_colors[m] = GameData.MATERIALS[m].color
	var edge_pos: Array[Vector3] = []
	edge_pos.resize(12)
	var edge_col: Array[Color] = []
	edge_col.resize(12)

	for z in SIZE:
		for y in SIZE:
			var row := (origin.y + y) * sx + (origin.z + z) * sxy + origin.x
			for x in SIZE:
				var base := row + x
				var ci := 0
				for k in 8:
					var i := base + offs[k]
					var d := dens[i]
					corner_d[k] = d
					corner_i[k] = i
					if d <= 0.0:
						ci |= 1 << k
				if ci == 0 or ci == 255:
					continue
				var edges: int = edge_table[ci]
				var cell := world_min + Vector3(origin.x + x, origin.y + y, origin.z + z)
				# Gradient points from air toward solid; the surface normal is its opposite.
				var grad := Vector3.ZERO
				for k in 8:
					grad += (Vector3(corners[k]) - Vector3(0.5, 0.5, 0.5)) * corner_d[k]
				var want := -grad
				for e in 12:
					if edges & (1 << e):
						var a: int = edge_corners[e * 2]
						var b: int = edge_corners[e * 2 + 1]
						var da := corner_d[a]
						var db := corner_d[b]
						var t := 0.5
						if absf(da - db) > 0.00001:
							t = clampf(da / (da - db), 0.0, 1.0)
						var pa := Vector3(corners[a])
						var pb := Vector3(corners[b])
						edge_pos[e] = cell + pa.lerp(pb, t)
						var solid_i := corner_i[a] if da > db else corner_i[b]
						edge_col[e] = mat_colors.get(mats[solid_i], Color.MAGENTA)
						if edge_pos[e].y > GRASS_ABOVE and mats[solid_i] == GameData.MAT_TOPSOIL:
							edge_col[e] = GRASS
				var tbase := ci * 16
				var n := 0
				while tri_table[tbase + n] != -1:
					var e0: int = tri_table[tbase + n]
					var e1: int = tri_table[tbase + n + 1]
					var e2: int = tri_table[tbase + n + 2]
					n += 3
					var p0 := edge_pos[e0]
					var p1 := edge_pos[e1]
					var p2 := edge_pos[e2]
					# Godot draws clockwise triangles as front faces, which means
					# (p2 - p0) x (p1 - p0) is the visible-side normal.
					var fn := (p2 - p0).cross(p1 - p0)
					if fn.length_squared() < 1e-10:
						continue
					if fn.dot(want) < 0.0:
						var tmp := p1; p1 = p2; p2 = tmp
						var te := e1; e1 = e2; e2 = te
						fn = -fn
					fn = fn.normalized()
					verts.append(p0); verts.append(p1); verts.append(p2)
					normals.append(fn); normals.append(fn); normals.append(fn)
					colors.append(edge_col[e0]); colors.append(edge_col[e1]); colors.append(edge_col[e2])

	if verts.is_empty():
		mesh = null
		shape.shape = null
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = am
	var col := ConcavePolygonShape3D.new()
	col.backface_collision = true
	col.set_faces(verts)
	shape.shape = col
