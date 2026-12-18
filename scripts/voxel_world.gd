## The diggable underground: a 3D grid of density + material samples, split
## into 48 chunks of 16^3 cells (4 x 3 x 4) covering X/Z -32..31, Y -48..-1.
##
## density > 0 is solid, <= 0 is air. The visible surface is where density
## crosses 0, so values carry sub-voxel detail. Example: two neighbouring
## samples of +0.25 and -0.75 put the wall a quarter of the way from the first
## one, which is what makes carving look smooth instead of blocky.
class_name VoxelWorld
extends Node3D

const CHUNK := 16
const CHUNKS := Vector3i(4, 3, 4)
const MIN := Vector3i(-32, -48, -32)                  # world position of grid point (0,0,0)
const PTS := Vector3i(65, 49, 65)                     # sample points per axis (cells + 1)
const SURFACE_Y := -0.5                               # flat ground height
const DIG_RATE := 0.45                                # density removed per tick at brush centre
const QUARRY_CENTER := Vector3(0.0, -0.5, 20.0)
const QUARRY_RADII := Vector3(6.0, 5.0, 6.0)

var density := PackedFloat32Array()
var materials := PackedByteArray()
var chunks: Array[VoxelChunk] = []
var terrain_material: StandardMaterial3D
var world_seed := 0


func generate(p_seed: int) -> void:
	world_seed = p_seed
	var n := PTS.x * PTS.y * PTS.z
	density.resize(n)
	materials.resize(n)
	var noise := FastNoiseLite.new()
	noise.seed = p_seed
	noise.frequency = 0.06
	for gz in PTS.z:
		for gy in PTS.y:
			for gx in PTS.x:
				var p := Vector3(MIN) + Vector3(gx, gy, gz)
				var i := index(gx, gy, gz)
				var d := clampf(SURFACE_Y - p.y, -1.0, 1.0)
				# Starter quarry: a bowl carved into the ground near the camp.
				var q := (p - QUARRY_CENTER) / QUARRY_RADII
				d = minf(d, clampf((q.length() - 1.0) * 3.0, -1.0, 1.0))
				density[i] = d
				var wobble := noise.get_noise_2d(p.x, p.z) * 2.5
				var mat := GameData.MAT_TOPSOIL
				if p.y < -30.0 + wobble:
					mat = GameData.MAT_ROCK
				elif p.y < -14.0 + wobble:
					mat = GameData.MAT_ROCKY
				if is_boundary(gx, gy, gz) and p.y < -2.0:
					mat = GameData.MAT_BEDROCK
				materials[i] = mat


func build_chunks() -> void:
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
	for c in chunks:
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
## Returns {"removed": float, "by_layer": {layer: volume}, "blocked": bool, "capped": bool}.
func dig(center: Vector3, radius: float, strength: float, can_break_rock: bool, max_solid := INF) -> Dictionary:
	var by_layer := {}
	var removed := 0.0
	var blocked := false
	var capped := false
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
	return {"removed": removed, "by_layer": by_layer, "blocked": blocked, "capped": capped}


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
	}


func from_dict(d: Dictionary) -> void:
	generate(int(d.get("seed", 0)))   # rebuilds materials from the same seed
	var packed := Marshalls.base64_to_raw(String(d.get("density", "")))
	var raw := packed.decompress(int(d.get("size", 0)), FileAccess.COMPRESSION_ZSTD)
	if raw.size() == density.size() * 4:
		density = raw.to_float32_array()
	build_chunks()
