## Builds low-poly fossil, gem and fragment models out of primitive meshes,
## so the game needs no imported art. The same part models are used buried
## in the ground, and assembled on the museum pedestals.
##
## Example: FossilMeshBuilder.build_item("fossil:trike:0", mat) returns a
## Node3D with a box skull, a flat disc frill and three cone horns.
class_name FossilMeshBuilder
extends RefCounted

## Part kinds for each species, in the same order as GameData.SPECIES parts.
const KINDS := {
	"raptor": ["skull", "ribs", "arms", "legs", "tail"],
	"stego": ["skull", "ribs", "plates", "legs", "spiked_tail"],
	"trike": ["horned_skull", "ribs", "front_legs", "legs", "tail"],
	"ptero": ["crested_skull", "small_ribs", "wing_l", "wing_r", "ptero_legs"],
	"trex": ["jaw_skull", "ribs", "tiny_arms", "heavy_legs", "tail"],
}
const SCALE := {"raptor": 0.6, "stego": 1.0, "trike": 1.0, "ptero": 0.75, "trex": 1.4}

## Where each part sits on the museum pedestal (skeleton faces +X).
const MOUNT := {
	"raptor": [Vector3(1.1, 1.3, 0), Vector3(0, 1.1, 0), Vector3(0.55, 0.85, 0), Vector3(-0.25, 0.75, 0), Vector3(-0.75, 1.05, 0)],
	"stego": [Vector3(1.15, 0.95, 0), Vector3(0, 1.1, 0), Vector3(0, 1.45, 0), Vector3(-0.05, 0.75, 0), Vector3(-0.75, 1.05, 0)],
	"trike": [Vector3(1.05, 1.15, 0), Vector3(0, 1.1, 0), Vector3(0.45, 0.75, 0), Vector3(-0.4, 0.75, 0), Vector3(-0.75, 1.05, 0)],
	"ptero": [Vector3(0.7, 1.3, 0), Vector3(0, 1.1, 0), Vector3(0, 1.25, 0.7), Vector3(0, 1.25, -0.7), Vector3(-0.35, 0.95, 0)],
	"trex": [Vector3(1.2, 1.6, 0), Vector3(0, 1.3, 0), Vector3(0.5, 1.0, 0), Vector3(-0.25, 0.85, 0), Vector3(-0.75, 1.25, 0)],
}


static func bone_material(color := Color(0.93, 0.89, 0.76)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.8
	return m


static func ghost_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.6, 0.8, 1.0, 0.18)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Any backpack item id -> model.
static func build_item(item_id: String, mat: Material) -> Node3D:
	var p := item_id.split(":")
	match p[0]:
		"fossil":
			return build_part(p[1], int(p[2]), mat)
		"gem":
			return build_gem(mat)
	return build_fragment(mat)


static func build_part(species_id: String, part: int, mat: Material) -> Node3D:
	var root := Node3D.new()
	var kind: String = KINDS[species_id][part]
	var b := PartBuilder.new(root, mat)
	match kind:
		"skull":
			b.box(Vector3(0.55, 0.3, 0.3), Vector3(0, 0, 0))
			b.box(Vector3(0.45, 0.08, 0.26), Vector3(0.04, -0.2, 0))
			b.box(Vector3(0.25, 0.2, 0.22), Vector3(-0.3, 0.02, 0))
			for i in 4:
				b.cone(0.025, 0.08, Vector3(0.2 - i * 0.1, -0.13, 0.1), Vector3(180, 0, 0))
		"jaw_skull":
			b.box(Vector3(0.75, 0.42, 0.4), Vector3(0, 0.05, 0))
			b.box(Vector3(0.7, 0.12, 0.36), Vector3(0.03, -0.26, 0))
			for i in 6:
				b.cone(0.035, 0.12, Vector3(0.3 - i * 0.11, -0.12, 0.14), Vector3(180, 0, 0))
				b.cone(0.035, 0.12, Vector3(0.3 - i * 0.11, -0.12, -0.14), Vector3(180, 0, 0))
		"horned_skull":
			b.box(Vector3(0.55, 0.32, 0.34), Vector3(0, 0, 0))
			b.cyl(0.42, 0.06, Vector3(-0.3, 0.18, 0), Vector3(0, 0, 70))
			b.cone(0.06, 0.4, Vector3(0.05, 0.32, 0.12), Vector3(0, 0, -50))
			b.cone(0.06, 0.4, Vector3(0.05, 0.32, -0.12), Vector3(0, 0, -50))
			b.cone(0.05, 0.18, Vector3(0.3, 0.16, 0), Vector3(0, 0, -30))
		"crested_skull":
			b.box(Vector3(0.7, 0.12, 0.12), Vector3(0.15, 0, 0))
			b.box(Vector3(0.2, 0.16, 0.16), Vector3(-0.2, 0.02, 0))
			b.prism(Vector3(0.4, 0.3, 0.04), Vector3(-0.35, 0.15, 0), Vector3(0, 0, 40))
		"ribs":
			b.cyl(0.06, 1.1, Vector3(0, 0.25, 0), Vector3(0, 0, 90))
			for i in 5:
				b.torus(0.22, 0.27, Vector3(-0.36 + i * 0.18, 0.05, 0), Vector3(0, 0, 90))
		"small_ribs":
			b.cyl(0.04, 0.6, Vector3(0, 0.12, 0), Vector3(0, 0, 90))
			for i in 3:
				b.torus(0.12, 0.15, Vector3(-0.15 + i * 0.15, 0.0, 0), Vector3(0, 0, 90))
		"arms":
			for s in [-1.0, 1.0]:
				b.cyl(0.035, 0.32, Vector3(0, -0.1, 0.18 * s), Vector3(0, 0, 25))
				b.cyl(0.03, 0.26, Vector3(0.1, -0.3, 0.18 * s), Vector3(0, 0, -30))
				for c in 3:
					b.cone(0.02, 0.1, Vector3(0.2, -0.42, 0.18 * s + (c - 1) * 0.03), Vector3(0, 0, 120))
		"tiny_arms":
			for s in [-1.0, 1.0]:
				b.cyl(0.04, 0.2, Vector3(0, -0.05, 0.22 * s), Vector3(0, 0, 40))
				b.cone(0.025, 0.08, Vector3(0.08, -0.15, 0.22 * s), Vector3(0, 0, 120))
		"front_legs":
			for s in [-1.0, 1.0]:
				b.cyl(0.07, 0.4, Vector3(0, -0.2, 0.25 * s), Vector3.ZERO)
				b.cyl(0.06, 0.35, Vector3(0.03, -0.55, 0.25 * s), Vector3.ZERO)
				b.box(Vector3(0.2, 0.06, 0.14), Vector3(0.06, -0.72, 0.25 * s))
		"legs", "heavy_legs":
			var r := 0.06 if kind == "legs" else 0.09
			for s in [-1.0, 1.0]:
				b.cyl(r, 0.42, Vector3(0.05, -0.18, 0.22 * s), Vector3(0, 0, -20))
				b.cyl(r * 0.8, 0.38, Vector3(0.05, -0.53, 0.22 * s), Vector3(0, 0, 20))
				b.box(Vector3(0.26, 0.06, 0.16), Vector3(0.1, -0.72, 0.22 * s))
		"ptero_legs":
			for s in [-1.0, 1.0]:
				b.cyl(0.025, 0.4, Vector3(0, -0.2, 0.08 * s), Vector3(0, 0, -10))
			b.cyl(0.02, 0.4, Vector3(-0.25, 0.0, 0), Vector3(0, 0, 80))
		"tail", "spiked_tail":
			for i in 5:
				var rr := 0.08 - i * 0.012
				b.cyl(rr, 0.26, Vector3(-0.24 * i, -0.04 * i, 0), Vector3(0, 0, 85))
			if kind == "spiked_tail":
				for s in [-1.0, 1.0]:
					b.cone(0.04, 0.35, Vector3(-0.85, 0.05, 0.12 * s), Vector3(60 * s, 0, 0))
					b.cone(0.04, 0.3, Vector3(-1.0, 0.02, 0.1 * s), Vector3(60 * s, 0, 0))
		"plates":
			for i in 5:
				var h := 0.25 + 0.12 * (2 - absi(i - 2))
				b.prism(Vector3(0.26, h, 0.05), Vector3(-0.5 + i * 0.25, h * 0.5, 0), Vector3.ZERO)
		"wing_l", "wing_r":
			var s := 1.0 if kind == "wing_l" else -1.0
			b.cyl(0.025, 1.0, Vector3(0, 0, 0.5 * s), Vector3(90, 0, 0))
			b.prism(Vector3(1.0, 0.6, 0.02), Vector3(-0.2, 0, 0.5 * s), Vector3(90, 0, 180 if s > 0 else 0))
	root.scale = Vector3.ONE * SCALE[species_id]
	return root


static func build_gem(mat: Material) -> Node3D:
	var root := Node3D.new()
	var b := PartBuilder.new(root, mat)
	b.prism(Vector3(0.18, 0.35, 0.18), Vector3(0, 0.1, 0), Vector3.ZERO)
	b.prism(Vector3(0.14, 0.26, 0.14), Vector3(0.12, 0.05, 0.05), Vector3(0, 0, -30))
	b.prism(Vector3(0.12, 0.22, 0.12), Vector3(-0.1, 0.04, -0.06), Vector3(20, 0, 25))
	return root


static func build_fragment(mat: Material) -> Node3D:
	var root := Node3D.new()
	var b := PartBuilder.new(root, mat)
	b.cyl(0.05, 0.3, Vector3.ZERO, Vector3(0, 0, 80))
	b.sphere(0.07, Vector3(0.15, 0, 0))
	return root


## Little helper that adds primitive meshes to a root node.
class PartBuilder:
	var root: Node3D
	var mat: Material

	func _init(p_root: Node3D, p_mat: Material) -> void:
		root = p_root
		mat = p_mat

	func _add(m: Mesh, pos: Vector3, rot_deg: Vector3) -> void:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = mat
		mi.position = pos
		mi.rotation_degrees = rot_deg
		root.add_child(mi)

	func box(size: Vector3, pos: Vector3, rot := Vector3.ZERO) -> void:
		var m := BoxMesh.new()
		m.size = size
		_add(m, pos, rot)

	func cyl(radius: float, height: float, pos: Vector3, rot: Vector3) -> void:
		var m := CylinderMesh.new()
		m.top_radius = radius
		m.bottom_radius = radius
		m.height = height
		m.radial_segments = 6
		m.rings = 1
		_add(m, pos, rot)

	func cone(radius: float, height: float, pos: Vector3, rot: Vector3) -> void:
		var m := CylinderMesh.new()
		m.top_radius = 0.0
		m.bottom_radius = radius
		m.height = height
		m.radial_segments = 5
		m.rings = 1
		_add(m, pos, rot)

	func torus(inner: float, outer: float, pos: Vector3, rot: Vector3) -> void:
		var m := TorusMesh.new()
		m.inner_radius = inner
		m.outer_radius = outer
		m.rings = 10
		m.ring_segments = 4
		_add(m, pos, rot)

	func prism(size: Vector3, pos: Vector3, rot: Vector3) -> void:
		var m := PrismMesh.new()
		m.size = size
		_add(m, pos, rot)

	func sphere(radius: float, pos: Vector3) -> void:
		var m := SphereMesh.new()
		m.radius = radius
		m.height = radius * 2.0
		m.radial_segments = 6
		m.rings = 3
		_add(m, pos, Vector3.ZERO)
