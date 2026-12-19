## The living land around the camp, all built in code from low-poly parts:
## groves of trees, boulders, a lily pond, and ground cover (grass tufts,
## flowers, pebbles, reeds). Trees and boulders are solid and protect their
## own roots from digging; ground cover is removed where you dig it away.
##
## Everything that repeats is drawn with MultiMeshes (one draw per part type)
## and sways with a shared wind shader. Example: all 70 pine crowns in the
## map are one MultiMesh, so adding trees costs almost nothing per frame.
##
## Ground cover listens to VoxelWorld.dug: a tuft whose soil is gone (the
## density just under its base is air) is hidden, and it comes back if a
## quick load restores the ground.
class_name Nature
extends Node3D

const FENCE := 93.0                  # boundary fence line (see Landmarks)
const BACKDROP_OUT := 150.0          # the backdrop forest beyond the fence
const COVER_CELL := 8.0              # bucket size for the dig look-up

## Areas kept clear of trees and boulders: the fossil field around the
## quarry (so roots never block a buried bone) and the camp.
const FOSSIL_FIELD := Rect2(-34, -34, 68, 68)
const CAMP_AREA := Rect2(-28, 29, 72, 30)
const ROAD_AREA := Rect2(-95, 30, 95, 6)

const FOLIAGE_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 albedo : source_color = vec4(0.3, 0.5, 0.25, 1.0);
uniform float sway = 0.02;
uniform float wind = 1.0;
uniform bool up_normal = false;   // grass: light it like the ground under it
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = max(VERTEX.y, 0.0);
	float t = TIME * (1.2 + wind * 0.7) + wp.x * 0.23 + wp.z * 0.17;
	VERTEX.x += sin(t) * sway * wind * h;
	VERTEX.z += cos(t * 0.83) * sway * wind * h * 0.6;
}
void fragment() {
	NORMAL = up_normal ? normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz) : normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	ALBEDO = albedo.rgb * COLOR.rgb;
	ROUGHNESS = 0.92;
}
"""

const WATER_SHADER := """
shader_type spatial;
render_mode cull_disabled, depth_draw_always;
uniform vec4 shallow : source_color = vec4(0.25, 0.55, 0.55, 0.72);
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(TIME * 1.4 + wp.x * 0.9) * 0.015 + cos(TIME * 1.1 + wp.z * 1.3) * 0.015;
}
void fragment() {
	float ripple = sin(TIME * 2.0 + (VERTEX.x + VERTEX.z) * 3.0) * 0.5 + 0.5;
	ALBEDO = shallow.rgb + vec3(0.04) * ripple;
	ALPHA = shallow.a;
	ROUGHNESS = 0.06;
	METALLIC = 0.1;
	SPECULAR = 0.7;
}
"""

var world: VoxelWorld
var foliage_mats: Array[ShaderMaterial] = []
var trees: Array[Vector3] = []        # trunk bases inside the fence (with collision)
var rocks: Array[Vector3] = []
var flower_spots: Array[Vector3] = []  # patch centres, butterflies gather here
var cover_hidden := 0                  # tufts currently hidden by digging

var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _cover := {}                       # Vector2i bucket -> Array of [MultiMesh, index, Transform3D, shown]
var _cover_all: Array = []


func build(p_world: VoxelWorld) -> void:
	world = p_world
	_rng.seed = 4242
	_noise.seed = 99
	_noise.frequency = 0.025
	_trees()
	_backdrop_forest()
	_rocks()
	_pond()
	_ground_cover()
	world.dug.connect(_on_dug)


## Wind strength 1 = breeze; Weather raises it during gusts.
func set_wind(w: float) -> void:
	for m in foliage_mats:
		m.set_shader_parameter("wind", w)


# ---------------------------------------------------------------- placement

func _inside(p: Vector3) -> bool:
	return absf(p.x) < FENCE - 3.0 and absf(p.z) < FENCE - 3.0


func _in_pond(p: Vector3, margin: float) -> bool:
	var q := Vector2((p.x - VoxelWorld.POND_CENTER.x) / (VoxelWorld.POND_RADII.x + margin),
		(p.z - VoxelWorld.POND_CENTER.z) / (VoxelWorld.POND_RADII.z + margin))
	return q.length() < 1.0


## Free land for a tree or boulder of footprint `r`.
func _open_land(p: Vector3, r: float) -> bool:
	if not _inside(p):
		return false
	var p2 := Vector2(p.x, p.z)
	for area in [FOSSIL_FIELD, CAMP_AREA, ROAD_AREA]:
		var r2: Rect2 = area
		if r2.grow(r).has_point(p2):
			return false
	if _in_pond(p, r + 2.0):
		return false
	for a in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r), Vector2.ZERO]:
		if world.zone_at(p + Vector3(a.x, 0, a.y)) != "":
			return false
	for t in trees:
		if Vector2(t.x, t.z).distance_to(p2) < r + 2.2:
			return false
	for t in rocks:
		if Vector2(t.x, t.z).distance_to(p2) < r + 2.5:
			return false
	return true


func _foliage(c: Color, sway: float, up := false) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = FOLIAGE_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("albedo", c)
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("up_normal", up)
	foliage_mats.append(m)
	return m


func _multimesh(mesh: Mesh, material: Material, xforms: Array, colors: Array = [], shadows := true) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i] if i < colors.size() else Color.WHITE)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Merges primitive meshes (each with its own offset) into one mesh whose
## origin is the tree's base, so the shader can sway by height above ground.
func _merge(parts: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in parts:
		st.append_from(part[0], 0, Transform3D(Basis(), part[1]))
	return st.commit()


func _cone(r_bot: float, h: float, sides := 7, r_top := 0.0) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	return c


func _blob(r: float, segs := 6) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 1.7
	s.radial_segments = segs
	s.rings = 3
	return s


# ---------------------------------------------------------------- trees

## Tree kinds (all 1 unit = 1 m at scale 1):
##   pine:  3 stacked cones on a short trunk, ~6 m tall
##   oak:   thick trunk with a cluster of 4 leaf blobs, ~5 m
##   birch: slim pale trunk with a narrow crown, ~6 m
func _tree_meshes() -> Dictionary:
	return {
		"pine": {
			"trunk": _merge([[_cone(0.28, 1.6, 6, 0.2), Vector3(0, 0.8, 0)]]),
			"crown": _merge([[_cone(1.9, 2.4), Vector3(0, 2.3, 0)], [_cone(1.5, 2.1), Vector3(0, 3.5, 0)], [_cone(1.0, 1.9), Vector3(0, 4.7, 0)]]),
			"crown_color": Color(0.22, 0.45, 0.26), "trunk_r": 0.3,
		},
		"oak": {
			"trunk": _merge([[_cone(0.4, 2.6, 6, 0.28), Vector3(0, 1.3, 0)], [_cone(0.14, 1.3, 5, 0.08), Vector3(0.45, 2.6, 0)]]),
			"crown": _merge([[_blob(1.7), Vector3(0, 3.6, 0)], [_blob(1.3), Vector3(1.2, 3.2, 0.3)], [_blob(1.25), Vector3(-1.0, 3.3, -0.5)], [_blob(1.1), Vector3(0.2, 4.6, 0.4)]]),
			"crown_color": Color(0.3, 0.5, 0.2), "trunk_r": 0.42,
		},
		"birch": {
			"trunk": _merge([[_cone(0.17, 4.2, 6, 0.1), Vector3(0, 2.1, 0)]]),
			"crown": _merge([[_blob(1.0), Vector3(0, 4.0, 0)], [_blob(0.85), Vector3(0.3, 5.0, 0.2)], [_blob(0.7), Vector3(-0.3, 4.7, -0.3)]]),
			"crown_color": Color(0.48, 0.6, 0.25), "trunk_r": 0.2,
		},
	}


func _trees() -> void:
	var kinds := _tree_meshes()
	var by_kind := {}
	for k in kinds:
		by_kind[k] = {"x": [], "c": []}
	# Groves: candidates are kept where the noise is high, so trees cluster.
	var tries := 0
	while trees.size() < 85 and tries < 6000:
		tries += 1
		var p := Vector3(_rng.randf_range(-88, 88), VoxelWorld.SURFACE_Y, _rng.randf_range(-88, 88))
		if _noise.get_noise_2d(p.x, p.z) < 0.05 and _rng.randf() > 0.12:
			continue
		if not _open_land(p, 1.2):
			continue
		var kind: String = ["pine", "pine", "oak", "birch"][_rng.randi() % 4]
		var s := _rng.randf_range(0.8, 1.3)
		var xf := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), p)
		by_kind[kind].x.append(xf)
		by_kind[kind].c.append(Color(1, 1, 1).darkened(_rng.randf_range(0.0, 0.25)))
		trees.append(p)
		# Solid trunk and protected roots.
		var r: float = kinds[kind].trunk_r * s
		LowPoly.solid_cyl(self, r, 4.0 * s, p + Vector3(0, 2.0 * s, 0))
		world.protect_circle("Tree roots", Vector2(p.x, p.z), maxf(r + 0.7, 1.0))
	var bark := LowPoly.mat(Color(0.4, 0.27, 0.15))
	var birch_bark := LowPoly.mat(Color(0.85, 0.83, 0.78))
	for k in kinds:
		var d: Dictionary = by_kind[k]
		if d.x.is_empty():
			continue
		_multimesh(kinds[k].trunk, birch_bark if k == "birch" else bark, d.x)
		_multimesh(kinds[k].crown, _foliage(kinds[k].crown_color, 0.018), d.x, d.c)


## A thick ring of trees past the fence so the map ends in a forest, not a
## flat edge. Visual only (the player can't get there).
func _backdrop_forest() -> void:
	var kinds := _tree_meshes()
	var by_kind := {"pine": [], "oak": [], "birch": []}
	var cols := {"pine": [], "oak": [], "birch": []}
	for i in 420:
		var a := _rng.randf() * TAU
		var side := _rng.randi() % 4
		var along := _rng.randf_range(-BACKDROP_OUT, BACKDROP_OUT)
		var out := _rng.randf_range(FENCE + 6.0, BACKDROP_OUT)
		var p := Vector3(along, VoxelWorld.SURFACE_Y, out)
		if side == 1:
			p = Vector3(along, VoxelWorld.SURFACE_Y, -out)
		elif side == 2:
			p = Vector3(out, VoxelWorld.SURFACE_Y, along)
		elif side == 3:
			p = Vector3(-out, VoxelWorld.SURFACE_Y, along)
		var kind: String = ["pine", "pine", "pine", "oak", "birch"][_rng.randi() % 5]
		var s := _rng.randf_range(1.0, 1.8)
		by_kind[kind].append(Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * s), p))
		cols[kind].append(Color(1, 1, 1).darkened(_rng.randf_range(0.05, 0.3)))
	var bark := LowPoly.mat(Color(0.37, 0.25, 0.14))
	for k in by_kind:
		_multimesh(kinds[k].trunk, bark, by_kind[k], [], false)
		_multimesh(kinds[k].crown, _foliage(kinds[k].crown_color, 0.012), by_kind[k], cols[k], false)


# ---------------------------------------------------------------- rocks

func _rocks() -> void:
	var variants: Array[ArrayMesh] = []
	var tones := [Color(0.55, 0.53, 0.5), Color(0.6, 0.56, 0.5), Color(0.48, 0.47, 0.46)]
	for v in 6:
		variants.append(LowPoly.rock_mesh(v * 31 + 7, tones[v % 3]))
	var mat := LowPoly.vcol_mat()
	var tries := 0
	while rocks.size() < 40 and tries < 4000:
		tries += 1
		var p := Vector3(_rng.randf_range(-88, 88), VoxelWorld.SURFACE_Y, _rng.randf_range(-88, 88))
		var size := _rng.randf_range(0.5, 1.0) if _rng.randf() < 0.6 else _rng.randf_range(1.1, 2.1)
		if not _open_land(p, size):
			continue
		_add_rock(variants[_rng.randi() % variants.size()], mat, p, size)
		# Outcrops: a few smaller stones around big ones.
		if size > 1.4:
			for j in _rng.randi_range(1, 3):
				var q := p + Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized() * (size + 0.6)
				_add_rock(variants[_rng.randi() % variants.size()], mat, q, _rng.randf_range(0.35, 0.7))


func _add_rock(m: ArrayMesh, mat: Material, p: Vector3, size: float) -> void:
	var scale := Vector3(size, size * _rng.randf_range(0.7, 1.1), size * _rng.randf_range(0.8, 1.2))
	var body := StaticBody3D.new()
	body.position = p + Vector3(0, size * 0.25, 0)        # sunk into the soil a little
	body.rotation.y = _rng.randf() * TAU
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.scale = scale
	body.add_child(mi)
	# Collision shapes can't be scaled unevenly, so the hull points are scaled instead.
	var pts := PackedVector3Array()
	for v in m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		pts.append(v * scale)
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = sh
	body.add_child(cs)
	add_child(body)
	rocks.append(p)
	world.protect_circle("Boulder", Vector2(p.x, p.z), size + 0.4)


# ---------------------------------------------------------------- pond

const WATER_Y := -1.15


func _pond() -> void:
	var c := VoxelWorld.POND_CENTER
	var r := VoxelWorld.POND_RADII
	# Horizontal size of the bowl at the water line (ellipsoid cross-section).
	var k := sqrt(1.0 - pow((WATER_Y - c.y) / r.y, 2.0)) + 0.06
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.02
	disc.radial_segments = 28
	disc.rings = 1
	var sh := Shader.new()
	sh.code = WATER_SHADER
	var water_mat := ShaderMaterial.new()
	water_mat.shader = sh
	var water := MeshInstance3D.new()
	water.name = "PondWater"
	water.mesh = disc
	water.material_override = water_mat
	water.position = Vector3(c.x, WATER_Y, c.z)
	water.scale = Vector3(r.x * k, 1.0, r.z * k)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	# Lily pads (flat discs with a notch-coloured flower on a few).
	var pad := _cone(0.32, 0.02, 9, 0.32)
	var pads := []
	var pad_cols := []
	for i in 14:
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(0.2, 0.8)
		pads.append(Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * _rng.randf_range(0.7, 1.3)),
			Vector3(c.x + cos(a) * r.x * k * d, WATER_Y + 0.03, c.z + sin(a) * r.z * k * d)))
		pad_cols.append(Color(1, 1, 1).darkened(_rng.randf_range(0.0, 0.2)))
	_multimesh(pad, LowPoly.mat(Color(0.25, 0.5, 0.2)), pads, pad_cols, false)
	var lotus := _blob(0.1, 6)
	var lotus_x := []
	for i in 5:
		lotus_x.append(Transform3D(Basis(), (pads[i] as Transform3D).origin + Vector3(0, 0.05, 0)))
	_multimesh(lotus, LowPoly.mat(Color(0.95, 0.75, 0.85), 0.6, 0.2), lotus_x, [], false)
	flower_spots.append(Vector3(c.x, VoxelWorld.SURFACE_Y, c.z + r.z + 1.5))


# ---------------------------------------------------------------- ground cover

func _tuft_mesh() -> ArrayMesh:
	# Three crossed blades: dark at the root, light at the tip.
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	for i in 3:
		var a := TAU * i / 3.0
		var side := Vector3(cos(a), 0, sin(a)) * 0.12
		var lean := Vector3(-sin(a), 0, cos(a)) * 0.05
		for tri in [[-side, side, lean + Vector3(0, 0.38, 0)]]:
			for v in tri:
				verts.append(v)
			cols.append(Color(0.55, 0.62, 0.55))
			cols.append(Color(0.55, 0.62, 0.55))
			cols.append(Color(1.15, 1.2, 0.95))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_COLOR] = cols
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _ground_cover() -> void:
	var grass_x := []
	var grass_c := []
	var flower_x := []
	var flower_c := []
	var pebble_x := []
	var reed_x := []
	var petals := [Color(0.95, 0.85, 0.2), Color(0.95, 0.95, 0.95), Color(0.85, 0.35, 0.6), Color(0.55, 0.5, 0.95), Color(0.95, 0.5, 0.2)]
	# Grass everywhere it fits, denser where the grove noise is high.
	var tries := 0
	while grass_x.size() < 4200 and tries < 30000:
		tries += 1
		var p := Vector3(_rng.randf_range(-91, 91), VoxelWorld.SURFACE_Y, _rng.randf_range(-91, 91))
		if _noise.get_noise_2d(p.x * 2.0, p.z * 2.0) < -0.25 or not _cover_ok(p):
			continue
		grass_x.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.7, 1.5)), p))
		grass_c.append(Color(0.33, 0.55, 0.22).lerp(Color(0.55, 0.62, 0.25), _rng.randf()))
	# Flower patches: a few dozen flowers around each patch centre.
	for patch in 26:
		var centre := Vector3(_rng.randf_range(-85, 85), VoxelWorld.SURFACE_Y, _rng.randf_range(-85, 85))
		if not _cover_ok(centre):
			continue
		flower_spots.append(centre)
		var col: Color = petals[_rng.randi() % petals.size()]
		for i in _rng.randi_range(14, 30):
			var p := centre + Vector3(_rng.randfn(0, 2.2), 0, _rng.randfn(0, 2.2))
			if not _cover_ok(p):
				continue
			flower_x.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.3)), p))
			flower_c.append(col.lerp(Color.WHITE, _rng.randf() * 0.2))
	# Pebbles and small stones.
	for i in 500:
		var p := Vector3(_rng.randf_range(-91, 91), VoxelWorld.SURFACE_Y + 0.02, _rng.randf_range(-91, 91))
		if _cover_ok(p, true):
			pebble_x.append(Transform3D(Basis(Vector3(0.3, 1, 0.2).normalized(), _rng.randf() * TAU).scaled(Vector3(1.0, 0.6, 0.8) * _rng.randf_range(0.06, 0.16)), p))
	# Reeds around the pond's edge.
	var c := VoxelWorld.POND_CENTER
	var r := VoxelWorld.POND_RADII
	for i in 90:
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(0.82, 1.08)
		var x := c.x + cos(a) * r.x * d
		var z := c.z + sin(a) * r.z * d
		var gy := world.ground_y(x, z)
		if gy > WATER_Y - 0.4:
			reed_x.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(1, _rng.randf_range(0.55, 1.05), 1)), Vector3(x, gy, z)))
	var grass_mi := _multimesh(_tuft_mesh(), _foliage(Color(1, 1, 1), 0.15, true), grass_x, grass_c, false)
	var flower := _merge([[_cone(0.015, 0.36, 4, 0.015), Vector3(0, 0.18, 0)], [_blob(0.07, 5), Vector3(0, 0.38, 0)]])
	var flower_mi := _multimesh(flower, _foliage(Color(1, 1, 1), 0.1, true), flower_x, flower_c, false)
	var pebble_mi := _multimesh(LowPoly.rock_mesh(5, Color(0.55, 0.53, 0.5)), LowPoly.vcol_mat(), pebble_x, [], false)
	var reed := _merge([[_cone(0.03, 1.4, 4, 0.01), Vector3(0, 0.7, 0)], [_cone(0.025, 1.1, 4, 0.01), Vector3(0.08, 0.55, 0.05)], [_cone(0.05, 0.22, 5, 0.05), Vector3(0, 1.25, 0)]])
	var reed_mi := _multimesh(reed, _foliage(Color(0.42, 0.52, 0.22), 0.06, true), reed_x, [], false)
	# Transforms are kept here, not read back from the MultiMesh (the headless
	# renderer used by the tests doesn't store them).
	var sets := [[grass_mi, grass_x], [flower_mi, flower_x], [pebble_mi, pebble_x], [reed_mi, reed_x]]
	for group in sets:
		var mm: MultiMesh = group[0].multimesh
		var xfs: Array = group[1]
		for i in xfs.size():
			var xf: Transform3D = xfs[i]
			var entry := [mm, i, xf, true]   # last value: currently shown
			var key := Vector2i(floori(xf.origin.x / COVER_CELL), floori(xf.origin.z / COVER_CELL))
			if not _cover.has(key):
				_cover[key] = []
			_cover[key].append(entry)
			_cover_all.append(entry)


func _cover_ok(p: Vector3, allow_paths := false) -> bool:
	if not _inside(p) or _in_pond(p, 0.3):
		return false
	var q := (p - VoxelWorld.QUARRY_CENTER) / (VoxelWorld.QUARRY_RADII + Vector3.ONE * 1.5)
	if Vector2(q.x, q.z).length() < 1.0:
		return false
	var zone := world.zone_at(p)
	if zone != "" and not (allow_paths and zone.ends_with("path")):
		return false
	for t in trees:
		if Vector2(t.x, t.z).distance_to(Vector2(p.x, p.z)) < 0.6:
			return false
	return true


## Hides (or restores) ground cover whose soil changed. radius INF = recheck all.
func _on_dug(center: Vector3, radius: float) -> void:
	var entries: Array = []
	if is_inf(radius):
		entries = _cover_all
	else:
		var reach := radius + 0.6
		var lo := Vector2i(floori((center.x - reach) / COVER_CELL), floori((center.z - reach) / COVER_CELL))
		var hi := Vector2i(floori((center.x + reach) / COVER_CELL), floori((center.z + reach) / COVER_CELL))
		for bx in range(lo.x, hi.x + 1):
			for bz in range(lo.y, hi.y + 1):
				entries.append_array(_cover.get(Vector2i(bx, bz), []))
	for e in entries:
		var mm: MultiMesh = e[0]
		var xf: Transform3D = e[2]
		if not is_inf(radius) and Vector2(xf.origin.x - center.x, xf.origin.z - center.z).length() > radius + 0.6:
			continue
		var has_soil := world.sample_density(xf.origin + Vector3(0, -0.2, 0)) > 0.0
		if has_soil and not e[3]:
			mm.set_instance_transform(e[1], xf)
			e[3] = true
			cover_hidden -= 1
		elif not has_soil and e[3]:
			mm.set_instance_transform(e[1], Transform3D(Basis().scaled(Vector3.ONE * 0.001), xf.origin))
			e[3] = false
			cover_hidden += 1
