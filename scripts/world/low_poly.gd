## Tiny helpers for building low-poly props from primitive meshes in code.
## Example: LowPoly.wall(parent, Vector3(6, 3, 0.2), Vector3(0, 1.5, 2), wood)
## adds a 6 x 3 m plank wall the player can't walk through.
class_name LowPoly
extends RefCounted

static var _mats := {}


## Cached flat material, so 40 planks of the same wood share one material.
static func mat(c: Color, rough := 0.9, emissive := 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [c.to_html(), rough, emissive]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emissive
	_mats[key] = m
	return m


static func mesh(parent: Node3D, m: Mesh, material: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi


static func box(parent: Node3D, size: Vector3, material: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return mesh(parent, b, material, pos, rot)


static func cyl(parent: Node3D, r_top: float, r_bot: float, h: float, material: Material, pos: Vector3, sides := 8, rot := Vector3.ZERO) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	return mesh(parent, c, material, pos, rot)


static func sphere(parent: Node3D, r: float, material: Material, pos: Vector3, segs := 8) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segs
	s.rings = maxi(segs / 2, 3)
	return mesh(parent, s, material, pos)


## A visible box with collision (walls, roofs, counters).
static func wall(parent: Node3D, size: Vector3, pos: Vector3, material: Material, rot := Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation_degrees = rot
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	box(body, size, material, Vector3.ZERO)
	parent.add_child(body)
	return body


## A painted wooden sign readable from the -Z side (where the player stands).
static func sign_board(parent: Node3D, text: String, pos: Vector3, width: float, ink := Color(0.98, 0.92, 0.75)) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	box(n, Vector3(width, 0.7, 0.08), mat(Color(0.36, 0.22, 0.1)), Vector3.ZERO)
	box(n, Vector3(width - 0.15, 0.55, 0.1), mat(Color(0.5, 0.32, 0.15)), Vector3.ZERO)
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = 0.0075
	l.outline_size = 10
	l.outline_modulate = Color(0.2, 0.1, 0.03)
	l.modulate = ink
	l.position = Vector3(0, 0, -0.07)
	l.rotation_degrees = Vector3(0, 180, 0)
	l.font = JournalTheme.serif()
	n.add_child(l)
	return n


## Warm point light registered with the Atmosphere: dim by day, bright at night.
static func lamp(parent: Node3D, pos: Vector3, rng := 9.0, energy := 1.3, color := Color(1.0, 0.75, 0.45)) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.omni_range = rng
	l.light_energy = energy
	l.light_color = color
	l.shadow_enabled = false
	l.set_meta("base_energy", energy)
	l.add_to_group("camp_lights")
	parent.add_child(l)
	return l


## Lantern on a post with its light.
static func lantern_post(parent: Node3D, pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	var wood := mat(Color(0.35, 0.22, 0.1))
	box(n, Vector3(0.14, 2.4, 0.14), wood, Vector3(0, 1.2, 0))
	solid_cyl(n, 0.12, 2.4, Vector3(0, 1.2, 0))
	box(n, Vector3(0.6, 0.1, 0.1), wood, Vector3(0.25, 2.35, 0))
	box(n, Vector3(0.22, 0.3, 0.22), mat(Color(1.0, 0.7, 0.35), 0.5, 1.2), Vector3(0.48, 2.1, 0))
	box(n, Vector3(0.28, 0.06, 0.28), mat(Color(0.15, 0.13, 0.12)), Vector3(0.48, 2.28, 0))
	lamp(n, Vector3(0.48, 2.0, 0), 8.0, 1.0)


## An invisible box collider (for props whose visible parts are several meshes).
## Example: LowPoly.solid(n, Vector3(0.8, 0.8, 0.8), crate_pos) makes a crate solid.
static func solid(parent: Node3D, size: Vector3, pos: Vector3, rot := Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation_degrees = rot
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	parent.add_child(body)
	return body


## An invisible upright cylinder collider (tree trunks, posts, barrels, fire rings).
static func solid_cyl(parent: Node3D, radius: float, height: float, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = height
	cs.shape = sh
	body.add_child(cs)
	parent.add_child(body)
	return body


## Faceted boulder mesh: a low-poly sphere with every vertex pushed in or out
## by a hash of its position, then flat-shaded (one normal per triangle).
## The same seed always gives the same rock. Shared seam vertices get the same
## push, so the surface never cracks open.
static func rock_mesh(seed_value: int, color: Color) -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 7
	sm.rings = 5
	var arr := sm.get_mesh_arrays()
	var src: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var moved := PackedVector3Array()
	for v in src:
		var key := Vector3i((v * 100.0).round())
		var h := hash(Vector4i(key.x, key.y, key.z, seed_value))
		var k := 0.78 + float(h % 1000) / 1000.0 * 0.4
		moved.append(Vector3(v.x * k, v.y * k * 0.72, v.z * k))
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for t in range(0, idx.size(), 3):
		var a := moved[idx[t]]
		var b := moved[idx[t + 1]]
		var c := moved[idx[t + 2]]
		var n := (c - a).cross(b - a).normalized()
		var shade := color.darkened(0.12 * float(hash(t + seed_value) % 3))
		for p in [a, b, c]:
			verts.append(p)
			normals.append(n)
			colors.append(shade)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_COLOR] = colors
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return m


## Flat material that takes its colour from the mesh's vertex colours.
static func vcol_mat(rough := 0.9) -> StandardMaterial3D:
	var key := "vcol|%.2f" % rough
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	_mats[key] = m
	return m
