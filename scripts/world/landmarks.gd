## Man-made things outside the camp buildings: the boundary fence with its
## road gate, the Expedition Road and parked truck, the rope fence around the
## quarry, signposts and a picnic table by the pond. All solid, and all on
## protected no-dig ground so they never end up hanging over a hole.
##
## Sign orientation, as an example: LowPoly.sign_board text reads from the -Z
## side, so a sign that people read while standing north of it (+Z) is turned
## 180 degrees. An arrow board's local +X is its tip, so an arrow pointing
## along direction (dx, dz) gets yaw = atan2(-dz, dx).
class_name Landmarks
extends Node3D

const FENCE := 93.0
const POST_GAP := 2.5
const ROAD_Z := 33.0
const ROAD_W := 4.0
const ROAD_END_X := -1.5            # joins the spawn path
const TRUCK := Vector3(-42.0, 0.0, 28.6)
const SIGNPOST := Vector3(3.6, 0.0, 31.4)
const QUARRY_ROPE_R := 8.6

var world: VoxelWorld
var _y := VoxelWorld.SURFACE_Y


func build(p_world: VoxelWorld) -> void:
	world = p_world
	_boundary_fence()
	_road()
	_truck()
	_quarry_rope()
	_signpost()
	_pond_corner()


# ---------------------------------------------------------------- fence

func _boundary_fence() -> void:
	var wood := LowPoly.mat(Color(0.45, 0.32, 0.18))
	var post := BoxMesh.new()
	post.size = Vector3(0.18, 1.5, 0.18)
	var rail := BoxMesh.new()
	rail.size = Vector3(POST_GAP, 0.12, 0.06)
	var posts := []
	var rails := []
	var n := int(FENCE * 2.0 / POST_GAP)
	for side in 4:
		# Side 0 north (+Z), 1 south, 2 east (+X), 3 west.
		var yaw := 0.0 if side < 2 else PI * 0.5
		for i in n:
			var t := -FENCE + i * POST_GAP
			var p := _fence_point(side, t)
			posts.append(Transform3D(Basis(), p + Vector3(0, 0.75, 0)))
			var mid := _fence_point(side, t + POST_GAP * 0.5)
			if side == 3 and absf(mid.z - ROAD_Z) < ROAD_W * 0.5 + 0.6:
				continue   # the road gate fills this gap
			for h in [0.55, 1.15]:
				rails.append(Transform3D(Basis(Vector3.UP, yaw), mid + Vector3(0, h, 0)))
		# One long collider per side, and a strip of protected ground under it.
		var size := Vector3(FENCE * 2.0, 2.0, 0.3) if side < 2 else Vector3(0.3, 2.0, FENCE * 2.0)
		LowPoly.solid(self, size, _fence_point(side, 0.0) + Vector3(0, 1.0, 0))
		var strip := Vector2(FENCE * 2.0 + 2.0, 1.8) if side < 2 else Vector2(1.8, FENCE * 2.0 + 2.0)
		var c := _fence_point(side, 0.0)
		world.protect_rect("Boundary fence", Vector2(c.x, c.z), strip)
		# A sign in the middle of each side, facing into the map.
		var sign_yaw: float = [0.0, 180.0, 90.0, -90.0][side]
		var sp := _fence_point(side, 18.0) - _inward(side) * -0.4
		_board_on_posts("PERMIT BOUNDARY", sp, sign_yaw, 3.6, 1.7)
	_mm(post, wood, posts)
	_mm(rail, wood, rails)
	_gate()


func _fence_point(side: int, t: float) -> Vector3:
	match side:
		0: return Vector3(t, _y, FENCE)
		1: return Vector3(t, _y, -FENCE)
		2: return Vector3(FENCE, _y, t)
	return Vector3(-FENCE, _y, t)


func _inward(side: int) -> Vector3:
	return [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(1, 0, 0)][side]


## Closed gate where the road meets the west fence, with an arch sign.
func _gate() -> void:
	var dark := LowPoly.mat(Color(0.32, 0.2, 0.1))
	var n := Node3D.new()
	n.position = Vector3(-FENCE, _y, ROAD_Z)
	add_child(n)
	for dz in [-ROAD_W * 0.5 - 0.5, ROAD_W * 0.5 + 0.5]:
		LowPoly.wall(n, Vector3(0.35, 3.6, 0.35), Vector3(0, 1.8, dz), dark)
	LowPoly.box(n, Vector3(0.25, 0.3, ROAD_W + 1.6), dark, Vector3(0, 3.45, 0))
	var bar := LowPoly.mat(Color(0.85, 0.75, 0.2))
	for i in 5:
		var stripe := bar if i % 2 == 0 else LowPoly.mat(Color(0.15, 0.13, 0.12))
		LowPoly.box(n, Vector3(0.14, 0.14, ROAD_W / 5.0), stripe, Vector3(0, 1.0, -ROAD_W * 0.5 + ROAD_W / 10.0 + i * ROAD_W / 5.0))
	var arch := LowPoly.sign_board(n, "EXPEDITION ROAD", Vector3(0.2, 2.95, 0), 4.6)
	arch.rotation_degrees = Vector3(0, -90, 0)
	world.protect_rect("Road gate", Vector2(-FENCE, ROAD_Z), Vector2(2.4, ROAD_W + 2.4))


# ---------------------------------------------------------------- road + truck

func _road() -> void:
	var length := ROAD_END_X + FENCE
	var cx := (ROAD_END_X - FENCE) * 0.5
	var dirt := LowPoly.mat(Color(0.5, 0.4, 0.28))
	var rut := LowPoly.mat(Color(0.42, 0.33, 0.22))
	LowPoly.box(self, Vector3(length, 0.02, ROAD_W), dirt, Vector3(cx, _y + 0.013, ROAD_Z))
	for dz in [-0.9, 0.9]:
		LowPoly.box(self, Vector3(length, 0.02, 0.45), rut, Vector3(cx, _y + 0.016, ROAD_Z + dz))
	world.protect_rect("Expedition road", Vector2(cx, ROAD_Z), Vector2(length, ROAD_W + 1.2))


## A parked expedition truck with supply crates. Example of a prop whose
## many meshes share one simple box collider.
func _truck() -> void:
	var n := Node3D.new()
	n.name = "Truck"
	n.position = TRUCK + Vector3(0, _y, 0)
	add_child(n)
	var paint := LowPoly.mat(Color(0.42, 0.5, 0.3), 0.6)
	var dark := LowPoly.mat(Color(0.12, 0.12, 0.13), 0.7)
	var glass := LowPoly.mat(Color(0.35, 0.5, 0.6), 0.15)
	var canvas := LowPoly.mat(Color(0.75, 0.68, 0.5))
	LowPoly.box(n, Vector3(5.6, 0.35, 2.0), dark, Vector3(0, 0.75, 0))               # chassis
	LowPoly.box(n, Vector3(1.7, 1.3, 2.0), paint, Vector3(1.9, 1.55, 0))             # cab
	LowPoly.box(n, Vector3(0.05, 0.6, 1.7), glass, Vector3(2.76, 1.8, 0))            # windscreen
	for dz in [-1.01, 1.01]:
		LowPoly.box(n, Vector3(0.9, 0.5, 0.02), glass, Vector3(1.9, 1.85, dz))        # side windows
	LowPoly.box(n, Vector3(0.9, 0.7, 2.0), paint, Vector3(3.2, 1.25, 0))             # bonnet
	LowPoly.box(n, Vector3(0.1, 0.18, 0.4), LowPoly.mat(Color(1.0, 0.95, 0.75), 0.3, 1.5), Vector3(3.66, 1.3, 0.7))
	LowPoly.box(n, Vector3(0.1, 0.18, 0.4), LowPoly.mat(Color(1.0, 0.95, 0.75), 0.3, 1.5), Vector3(3.66, 1.3, -0.7))
	LowPoly.box(n, Vector3(3.4, 0.6, 2.0), paint, Vector3(-1.1, 1.2, 0))             # cargo bed
	LowPoly.cyl(n, 1.0, 1.0, 3.3, canvas, Vector3(-1.1, 1.5, 0), 8, Vector3(0, 0, 90))  # canvas cover
	for x in [2.4, -1.9]:
		for dz in [-1.0, 1.0]:
			LowPoly.cyl(n, 0.5, 0.5, 0.35, dark, Vector3(x, 0.5, dz), 10, Vector3(90, 0, 0))
			LowPoly.cyl(n, 0.22, 0.22, 0.37, LowPoly.mat(Color(0.6, 0.6, 0.6), 0.4), Vector3(x, 0.5, dz), 8, Vector3(90, 0, 0))
	LowPoly.solid(n, Vector3(7.4, 2.6, 2.2), Vector3(0.0, 1.3, 0))
	# Supply crates and a fuel drum next to it.
	var crate := LowPoly.mat(Color(0.6, 0.45, 0.25))
	var s := Node3D.new()
	s.position = Vector3(-4.9, 0, -0.2)
	n.add_child(s)
	LowPoly.box(s, Vector3(0.9, 0.9, 0.9), crate, Vector3(0, 0.45, 0))
	LowPoly.box(s, Vector3(0.9, 0.9, 0.9), crate, Vector3(0.0, 0.45, 1.0), Vector3(0, 12, 0))
	LowPoly.box(s, Vector3(0.7, 0.7, 0.7), crate, Vector3(0.05, 1.25, 0.4), Vector3(0, -15, 0))
	LowPoly.cyl(s, 0.32, 0.32, 0.9, LowPoly.mat(Color(0.7, 0.2, 0.15), 0.5), Vector3(-0.9, 0.45, 0.4), 10)
	LowPoly.solid(s, Vector3(2.2, 1.6, 2.0), Vector3(-0.35, 0.8, 0.5))
	world.protect_rect("Expedition truck", Vector2(TRUCK.x - 0.9, TRUCK.z), Vector2(9.6, 3.6))


# ---------------------------------------------------------------- quarry

## Rope fence around the starter quarry with an open gap toward the camp.
func _quarry_rope() -> void:
	var c := VoxelWorld.QUARRY_CENTER
	var post_mat := LowPoly.mat(Color(0.4, 0.27, 0.14))
	var rope := LowPoly.mat(Color(0.85, 0.7, 0.35))
	var pts: Array[Vector3] = []
	for i in 13:
		var a := deg_to_rad(120.0 + i * 25.0)       # leaves a gap at +Z (60..120 degrees)
		pts.append(Vector3(c.x + cos(a) * QUARRY_ROPE_R, _y, c.z + sin(a) * QUARRY_ROPE_R))
	for i in pts.size():
		var p := pts[i]
		LowPoly.box(self, Vector3(0.14, 1.2, 0.14), post_mat, p + Vector3(0, 0.6, 0))
		LowPoly.box(self, Vector3(0.2, 0.08, 0.2), LowPoly.mat(Color(0.9, 0.35, 0.15)), p + Vector3(0, 1.22, 0))
		LowPoly.solid_cyl(self, 0.12, 1.2, p + Vector3(0, 0.6, 0))
		world.protect_circle("Rope post", Vector2(p.x, p.z), 0.6)
		if i + 1 < pts.size():
			var q := pts[i + 1]
			var mid := (p + q) * 0.5
			var yaw := atan2(-(q.z - p.z), q.x - p.x)
			var seg := p.distance_to(q)
			for h in [0.6, 1.0]:
				LowPoly.box(self, Vector3(seg, 0.04, 0.04), rope, mid + Vector3(0, h, 0), Vector3(0, rad_to_deg(yaw), 0))
			LowPoly.solid(self, Vector3(seg, 1.2, 0.1), mid + Vector3(0, 0.6, 0), Vector3(0, rad_to_deg(yaw), 0))
	# Entrance arch over the gap, read from the camp side (+Z).
	var g := Vector3(c.x, _y, c.z + QUARRY_ROPE_R + 0.4)
	_board_on_posts("QUARRY  ·  DIG SITE", g, 180.0, 4.2, 2.3)


# ---------------------------------------------------------------- signs

func _board_on_posts(text: String, pos: Vector3, yaw_deg: float, width: float, height: float) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees = Vector3(0, yaw_deg, 0)
	add_child(n)
	var dark := LowPoly.mat(Color(0.32, 0.2, 0.1))
	for x in [-width * 0.5 + 0.1, width * 0.5 - 0.1]:
		LowPoly.box(n, Vector3(0.14, height + 0.3, 0.14), dark, Vector3(x, (height + 0.3) * 0.5, 0.06))
		LowPoly.solid_cyl(n, 0.1, height, Vector3(x, height * 0.5, 0.06))
		var w := n.to_global(Vector3(x, 0, 0.06))
		world.protect_circle("Sign post", Vector2(w.x, w.z), 0.6)
	LowPoly.sign_board(n, text, Vector3(0, height, 0), width)


## Crossroads signpost south of the spawn: one arrow per destination.
func _signpost() -> void:
	var n := Node3D.new()
	n.name = "Signpost"
	n.position = SIGNPOST + Vector3(0, _y, 0)
	add_child(n)
	var dark := LowPoly.mat(Color(0.32, 0.2, 0.1))
	LowPoly.box(n, Vector3(0.16, 2.6, 0.16), dark, Vector3(0, 1.3, 0))
	LowPoly.solid_cyl(n, 0.12, 2.6, Vector3(0, 1.3, 0))
	world.protect_circle("Signpost", Vector2(SIGNPOST.x, SIGNPOST.z), 0.8)
	var dests := [
		["DIG SITE", Vector3(0, 0, 20), Color(0.55, 0.36, 0.18)],
		["MUSEUM", Vector3(22, 0, 43), Color(0.5, 0.32, 0.15)],
		["TRADING POST", Vector3(-4.5, 0, 43), Color(0.55, 0.36, 0.18)],
		["LILY POND", VoxelWorld.POND_CENTER, Color(0.5, 0.32, 0.15)],
		["EXPEDITION ROAD", Vector3(-60, 0, ROAD_Z), Color(0.55, 0.36, 0.18)],
	]
	for i in dests.size():
		var d: Vector3 = dests[i][1] - SIGNPOST
		var yaw := atan2(-d.z, d.x)
		_arrow(n, dests[i][0], 2.35 - i * 0.34, yaw, dests[i][2])


func _arrow(parent: Node3D, text: String, h: float, yaw: float, col: Color) -> void:
	var a := Node3D.new()
	a.position = Vector3(0, h, 0)
	a.rotation.y = yaw
	parent.add_child(a)
	var w := 0.3 + text.length() * 0.15
	LowPoly.box(a, Vector3(w, 0.26, 0.05), LowPoly.mat(col), Vector3(w * 0.5 + 0.1, 0, 0))
	var tip := PrismMesh.new()
	tip.size = Vector3(0.26, 0.2, 0.05)
	LowPoly.mesh(a, tip, LowPoly.mat(col), Vector3(w + 0.2, 0, 0), Vector3(0, 0, -90))
	for side in [1.0, -1.0]:
		var l := Label3D.new()
		l.text = text
		l.font = JournalTheme.serif()
		l.font_size = 40
		l.pixel_size = 0.005
		l.outline_size = 6
		l.outline_modulate = Color(0.2, 0.1, 0.03)
		l.modulate = Color(0.98, 0.92, 0.75)
		l.double_sided = false
		l.position = Vector3(w * 0.5 + 0.12, 0, 0.035 * side)
		l.rotation_degrees = Vector3(0, 0 if side > 0 else 180, 0)
		a.add_child(l)


## Picnic table and a small sign by the pond.
func _pond_corner() -> void:
	var c := VoxelWorld.POND_CENTER
	var pos := Vector3(c.x + 7.0, _y, c.z + VoxelWorld.POND_RADII.z + 3.5)
	var n := Node3D.new()
	n.name = "PicnicTable"
	n.position = pos
	n.rotation_degrees = Vector3(0, 20, 0)
	add_child(n)
	var wood := LowPoly.mat(Color(0.58, 0.42, 0.25))
	LowPoly.box(n, Vector3(2.0, 0.08, 0.9), wood, Vector3(0, 0.78, 0))
	for dz in [-0.75, 0.75]:
		LowPoly.box(n, Vector3(2.0, 0.06, 0.3), wood, Vector3(0, 0.45, dz))
	for x in [-0.8, 0.8]:
		for dz in [-0.55, 0.55]:
			LowPoly.box(n, Vector3(0.08, 0.8, 0.08), wood, Vector3(x, 0.4, dz), Vector3(dz * 25.0, 0, 0))
		LowPoly.box(n, Vector3(0.08, 0.06, 1.7), wood, Vector3(x, 0.42, 0))
	LowPoly.solid(n, Vector3(2.0, 0.85, 1.9), Vector3(0, 0.42, 0))
	world.protect_circle("Picnic table", Vector2(pos.x, pos.z), 1.6)
	_board_on_posts("LILY POND", Vector3(c.x + 2.0, _y, c.z + VoxelWorld.POND_RADII.z + 2.2), 180.0, 2.4, 1.3)


func _mm(mesh: Mesh, material: Material, xforms: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = material
	add_child(mi)
