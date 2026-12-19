## The diggable ground: a 3D grid of density + material samples covering the
## whole walkable map, split into 432 chunks of 16^3 cells (12 x 3 x 12)
## spanning X/Z -96..96 and Y -48..0. The camp sits on it too, so you can dig
## anywhere except inside protected zones (buildings, paths, roads, tree roots).
##
## density > 0 is solid, <= 0 is air. The visible surface is where density
## crosses 0, so values carry sub-voxel detail. Example: two neighbouring
## samples of +0.25 and -0.75 put the wall a quarter of the way from the first
## one, which is what makes carving look smooth instead of blocky.
##
## Protected zones are a per-column mask (X/Z only, every depth). Example: the
## Trading Post's footprint is masked, so a tunnel dug toward it from the side
## stops at a clean vertical wall under its edge and the building never floats.
class_name VoxelWorld
extends Node3D

## Emitted after a dig changed the terrain (props and grass listen to it).
signal dug(center: Vector3, radius: float)

const CHUNK := 16
const CHUNKS := Vector3i(12, 3, 12)
const MIN := Vector3i(-96, -48, -96)                  # world position of grid point (0,0,0)
const PTS := Vector3i(193, 49, 193)                   # sample points per axis (cells + 1)
const SURFACE_Y := -0.5                               # flat ground height
const DIG_RATE := 0.45                                # density removed per tick at brush centre
const QUARRY_CENTER := Vector3(0.0, -0.5, 20.0)
const QUARRY_RADII := Vector3(6.0, 5.0, 6.0)
## Shallow pond west of the dig site (bowl like the quarry, water added by Nature).
const POND_CENTER := Vector3(-44.0, -0.5, 6.0)
const POND_RADII := Vector3(9.0, 1.8, 7.0)

var density := PackedFloat32Array()
var materials := PackedByteArray()
var chunks: Array[VoxelChunk] = []
var terrain_material: StandardMaterial3D
var world_seed := 0
## Per-column zone id (index into zone_names + 1); 0 = free to dig.
var protect_mask := PackedByteArray()
var zone_names: PackedStringArray = []
## Chunks a dig has changed since generation (saved, so loading rebuilds only these).
var touched := {}


func generate(p_seed: int) -> void:
	world_seed = p_seed
	var noise := FastNoiseLite.new()
	noise.seed = p_seed
	noise.frequency = 0.06
	# Layer boundaries per column: Rocky below -14, Solid Rock below -30,
	# both wobbling +-2.5 m with 2D noise.
	var cols := PTS.x * PTS.z
	var rocky_y := PackedFloat32Array()
	var rock_y := PackedFloat32Array()
	rocky_y.resize(cols)
	rock_y.resize(cols)
	for gz in PTS.z:
		for gx in PTS.x:
			var wob := noise.get_noise_2d(MIN.x + gx, MIN.z + gz) * 2.5
			rocky_y[gx + gz * PTS.x] = -14.0 + wob
			rock_y[gx + gz * PTS.x] = -30.0 + wob
	# Flat ground is the same for every column, so whole X rows are appended
	# at once; only rows that cross a wobbling layer boundary are filled per
	# sample. Example: every row at y = -5 is all Topsoil (one append).
	density = PackedFloat32Array()
	materials = PackedByteArray()
	var d_rows: Array[PackedFloat32Array] = []
	for gy in PTS.y:
		var r := PackedFloat32Array()
		r.resize(PTS.x)
		r.fill(clampf(SURFACE_Y - (MIN.y + gy), -1.0, 1.0))
		d_rows.append(r)
	var uniform := {}
	for m in [GameData.MAT_TOPSOIL, GameData.MAT_ROCKY, GameData.MAT_ROCK]:
		var r := PackedByteArray()
		r.resize(PTS.x)
		r.fill(m)
		uniform[m] = r
	var mixed := PackedByteArray()
	mixed.resize(PTS.x)
	for gz in PTS.z:
		var crow := gz * PTS.x
		for gy in PTS.y:
			var y := float(MIN.y + gy)
			density.append_array(d_rows[gy])
			if y >= -11.5:
				materials.append_array(uniform[GameData.MAT_TOPSOIL])
			elif y < -32.5:
				materials.append_array(uniform[GameData.MAT_ROCK])
			elif y < -16.5 and y >= -27.5:
				materials.append_array(uniform[GameData.MAT_ROCKY])
			else:
				for gx in PTS.x:
					var c := crow + gx
					mixed[gx] = GameData.MAT_ROCK if y < rock_y[c] else (GameData.MAT_ROCKY if y < rocky_y[c] else GameData.MAT_TOPSOIL)
				materials.append_array(mixed)
	# Bedrock shell: the four sides below 2 m and the floor.
	for gz in PTS.z:
		for gy in PTS.y:
			if MIN.y + gy >= -2.0:
				continue
			if gz == 0 or gz == PTS.z - 1:
				for gx in PTS.x:
					materials[index(gx, gy, gz)] = GameData.MAT_BEDROCK
			else:
				materials[index(0, gy, gz)] = GameData.MAT_BEDROCK
				materials[index(PTS.x - 1, gy, gz)] = GameData.MAT_BEDROCK
	for gz in PTS.z:
		for gx in PTS.x:
			materials[index(gx, 0, gz)] = GameData.MAT_BEDROCK
	# Bowls: the starter quarry by the camp and the pond.
	_bowl(QUARRY_CENTER, QUARRY_RADII)
	_bowl(POND_CENTER, POND_RADII)
	protect_mask = PackedByteArray()
	protect_mask.resize(cols)
	zone_names = []
	touched = {}


## Carves an ellipsoid bowl into the fresh density grid.
func _bowl(center: Vector3, radii: Vector3) -> void:
	var reach := radii * 1.34   # the soft rim (x3 clamp) reaches 1/3 past the radius
	var lo := Vector3i((center - reach - Vector3(MIN)).floor()).clamp(Vector3i.ZERO, PTS - Vector3i.ONE)
	var hi := Vector3i((center + reach - Vector3(MIN)).ceil()).clamp(Vector3i.ZERO, PTS - Vector3i.ONE)
	for gz in range(lo.z, hi.z + 1):
		for gy in range(lo.y, hi.y + 1):
			for gx in range(lo.x, hi.x + 1):
				var p := Vector3(MIN) + Vector3(gx, gy, gz)
				var q := (p - center) / radii
				var i := index(gx, gy, gz)
				density[i] = minf(density[i], clampf((q.length() - 1.0) * 3.0, -1.0, 1.0))


## Builds chunk meshes. With `only_surface`, chunks that are still untouched
## and lie entirely below the deepest generated hollow are skipped: they are
## solid all the way through, so marching cubes would find nothing in them.
## Example: of the 432 chunks only the top layer (144) is meshed at startup.
func build_chunks(only_surface := false) -> void:
	if terrain_material == null:
		terrain_material = StandardMaterial3D.new()
		terrain_material.vertex_color_use_as_albedo = true
		terrain_material.roughness = 0.95
		terrain_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if chunks.is_empty():
		for cz in CHUNKS.z:
			for cy in CHUNKS.y:
				for cx in CHUNKS.x:
					var c := VoxelChunk.new()
					c.name = "Chunk_%d_%d_%d" % [cx, cy, cz]
					add_child(c)
					c.setup(self, Vector3i(cx, cy, cz), terrain_material)
					chunks.append(c)
	var deepest := minf(QUARRY_CENTER.y - QUARRY_RADII.y, POND_CENTER.y - POND_RADII.y) - 1.0
	for k in chunks.size():
		var c := chunks[k]
		var top := MIN.y + (c.coord.y + 1) * CHUNK
		if only_surface and top < deepest and not touched.has(k):
			c.clear()
		else:
			c.build()


func index(gx: int, gy: int, gz: int) -> int:
	return gx + gy * PTS.x + gz * PTS.x * PTS.y


func is_boundary(gx: int, gy: int, gz: int) -> bool:
	return gx == 0 or gz == 0 or gx == PTS.x - 1 or gz == PTS.z - 1 or gy == 0


func in_bounds(p: Vector3) -> bool:
	return p.x >= MIN.x and p.x <= MIN.x + PTS.x - 1 and p.y >= MIN.y and p.y <= MIN.y + PTS.y - 1 \
		and p.z >= MIN.z and p.z <= MIN.z + PTS.z - 1


## Trilinear density at any world point (air above/outside the grid).
func sample_density(p: Vector3) -> float:
	if not in_bounds(p):
		return -1.0
	var g := p - Vector3(MIN)
	var x0 := mini(int(floor(g.x)), PTS.x - 2)
	var y0 := mini(int(floor(g.y)), PTS.y - 2)
	var z0 := mini(int(floor(g.z)), PTS.z - 2)
	var f := g - Vector3(x0, y0, z0)
	var c000 := density[index(x0, y0, z0)]
	var c100 := density[index(x0 + 1, y0, z0)]
	var c010 := density[index(x0, y0 + 1, z0)]
	var c110 := density[index(x0 + 1, y0 + 1, z0)]
	var c001 := density[index(x0, y0, z0 + 1)]
	var c101 := density[index(x0 + 1, y0, z0 + 1)]
	var c011 := density[index(x0, y0 + 1, z0 + 1)]
	var c111 := density[index(x0 + 1, y0 + 1, z0 + 1)]
	var x00 := lerpf(c000, c100, f.x)
	var x10 := lerpf(c010, c110, f.x)
	var x01 := lerpf(c001, c101, f.x)
	var x11 := lerpf(c011, c111, f.x)
	return lerpf(lerpf(x00, x10, f.y), lerpf(x01, x11, f.y), f.z)


func material_at(p: Vector3) -> int:
	if not in_bounds(p):
		return GameData.MAT_AIR
	var g := Vector3i((p - Vector3(MIN)).round())
	return materials[index(g.x, g.y, g.z)]


## Carves a sphere. Hardness divides the amount removed, and Solid Rock is
## skipped entirely unless `can_break_rock` is true. `max_solid` caps the
## solid volume removed (the room left in the Dirt Tank), so no dug dirt is
## ever lost: once the cap is reached the rest of the brush is left alone.
## Example: strength 1.0 on Rocky soil (hardness 4) removes 0.45/4 = 0.11
## density per tick at the centre, so it takes ~9 ticks to open one voxel
## versus ~2 ticks in Topsoil.
## Samples in a protected column are never changed; `protected` reports that
## the brush touched solid ground there.
## Returns {"removed": float, "by_layer": {layer: volume}, "blocked": bool,
## "capped": bool, "protected": bool}.
func dig(center: Vector3, radius: float, strength: float, can_break_rock: bool, max_solid := INF) -> Dictionary:
	var by_layer := {}
	var removed := 0.0
	var blocked := false
	var capped := false
	var protected := false
	var dirty := {}
	var g := center - Vector3(MIN)
	var lo := Vector3i((g - Vector3.ONE * radius).floor()).clamp(Vector3i.ZERO, PTS - Vector3i.ONE)
	var hi := Vector3i((g + Vector3.ONE * radius).ceil()).clamp(Vector3i.ZERO, PTS - Vector3i.ONE)
	for gz in range(lo.z, hi.z + 1):
		for gy in range(lo.y, hi.y + 1):
			for gx in range(lo.x, hi.x + 1):
				var dist := Vector3(gx, gy, gz).distance_to(g)
				if dist > radius:
					continue
				var i := index(gx, gy, gz)
				var d := density[i]
				if d <= -1.0:
					continue
				if protect_mask[gx + gz * PTS.x] != 0:
					if d > 0.0:
						protected = true
					continue
				var mat := materials[i]
				if is_boundary(gx, gy, gz) or mat == GameData.MAT_BEDROCK:
					if d > 0.0:
						blocked = true
					continue
				if mat == GameData.MAT_ROCK and not can_break_rock:
					if d > 0.0:
						blocked = true
					continue
				var info: Dictionary = GameData.MATERIALS[mat]
				var falloff := maxf(1.0 - dist / radius, 0.2)
				var nd := maxf(d - DIG_RATE * strength * falloff / info.hardness, -1.0)
				var solid_removed := maxf(d, 0.0) - maxf(nd, 0.0)
				if solid_removed > 0.0:
					var budget := max_solid - removed
					if budget <= 0.0:
						capped = true
						continue
					if solid_removed > budget:
						# Only take what still fits: lower this sample by exactly `budget`.
						nd = d - budget
						solid_removed = budget
						capped = true
				density[i] = nd
				if solid_removed > 0.0:
					removed += solid_removed
					by_layer[info.layer] = by_layer.get(info.layer, 0.0) + solid_removed
				_mark_dirty(gx, gy, gz, dirty)
	for key in dirty:
		chunks[key].build()
		touched[key] = true
	if not dirty.is_empty():
		dug.emit(center, radius)
	return {"removed": removed, "by_layer": by_layer, "blocked": blocked, "capped": capped, "protected": protected}


# ---------------------------------------------------------------- no-dig zones

func _zone_id(zone_name: String) -> int:
	var k := zone_names.find(zone_name)
	if k == -1:
		zone_names.append(zone_name)
		k = zone_names.size() - 1
	return k + 1


## Protects an axis-aligned X/Z rectangle (centre, full size) at every depth.
## Example: protect_rect("Workshop", Vector2(3.5, 46.5), Vector2(7, 6)).
func protect_rect(zone_name: String, center: Vector2, size: Vector2) -> void:
	var id := _zone_id(zone_name)
	var lo := Vector2i((center - size * 0.5 - Vector2(MIN.x, MIN.z)).floor())
	var hi := Vector2i((center + size * 0.5 - Vector2(MIN.x, MIN.z)).ceil())
	for gz in range(maxi(lo.y, 0), mini(hi.y, PTS.z - 1) + 1):
		for gx in range(maxi(lo.x, 0), mini(hi.x, PTS.x - 1) + 1):
			protect_mask[gx + gz * PTS.x] = id


## Protects a disc of columns (tree roots, boulders, sign posts).
func protect_circle(zone_name: String, center: Vector2, radius: float) -> void:
	var id := _zone_id(zone_name)
	var c := center - Vector2(MIN.x, MIN.z)
	for gz in range(maxi(int(floor(c.y - radius)), 0), mini(int(ceil(c.y + radius)), PTS.z - 1) + 1):
		for gx in range(maxi(int(floor(c.x - radius)), 0), mini(int(ceil(c.x + radius)), PTS.x - 1) + 1):
			if Vector2(gx, gz).distance_to(c) <= radius:
				protect_mask[gx + gz * PTS.x] = id


## Name of the protected zone whose column is nearest to `p`, or "".
func zone_at(p: Vector3) -> String:
	var gx := int(round(p.x - MIN.x))
	var gz := int(round(p.z - MIN.z))
	if gx < 0 or gz < 0 or gx >= PTS.x or gz >= PTS.z:
		return ""
	var id := protect_mask[gx + gz * PTS.x]
	return "" if id == 0 else zone_names[id - 1]


## Ground height at X/Z: the highest solid-to-air crossing in the column
## (falls back to SURFACE_Y outside the grid). Used to place props on dug land.
func ground_y(x: float, z: float) -> float:
	if not in_bounds(Vector3(x, -1.0, z)):
		return SURFACE_Y
	var y := 0.0
	var prev := sample_density(Vector3(x, y, z))
	while y > MIN.y:
		var d := sample_density(Vector3(x, y - 0.5, z))
		if d > 0.0 and prev <= 0.0:
			return y - 0.5 * (-prev / (d - prev))   # linear zero crossing
		prev = d
		y -= 0.5
	return MIN.y


## A sample on a chunk edge is shared by the neighbouring chunk, so both rebuild.
func _mark_dirty(gx: int, gy: int, gz: int, dirty: Dictionary) -> void:
	for cx in _chunks_for(gx, CHUNKS.x):
		for cy in _chunks_for(gy, CHUNKS.y):
			for cz in _chunks_for(gz, CHUNKS.z):
				dirty[cx + cy * CHUNKS.x + cz * CHUNKS.x * CHUNKS.y] = true


func _chunks_for(g: int, count: int) -> Array[int]:
	var out: Array[int] = []
	var c := g / CHUNK
	if c < count:
		out.append(c)
	if g % CHUNK == 0 and c - 1 >= 0:
		out.append(c - 1)
	return out


# ---------------------------------------------------------------- save/load

func to_dict() -> Dictionary:
	var raw := density.to_byte_array()
	return {
		"seed": world_seed,
		"size": raw.size(),
		"density": Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_ZSTD)),
		"touched": touched.keys(),
	}


func from_dict(d: Dictionary) -> void:
	var mask := protect_mask    # zones come from the camp layout, not the save
	var names := zone_names
	generate(int(d.get("seed", 0)))   # rebuilds materials from the same seed
	protect_mask = mask
	zone_names = names
	var packed := Marshalls.base64_to_raw(String(d.get("density", "")))
	var raw := packed.decompress(int(d.get("size", 0)), FileAccess.COMPRESSION_ZSTD)
	if raw.size() == density.size() * 4:
		density = raw.to_float32_array()
		for k in d.get("touched", range(chunks.size())):   # older saves: mesh everything
			touched[int(k)] = true
	# A save from the smaller v1 map doesn't fit, so its terrain starts fresh.
	build_chunks(true)
	dug.emit(Vector3.ZERO, INF)
