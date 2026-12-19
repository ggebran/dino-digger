## The camp's low-poly buildings, built from boxes and cylinders in code.
## Each function builds one structure around a ground-level origin; the
## open side always faces -Z (toward the quarry and the player's spawn).
## Stations themselves (the things you press [E] on) are still created by
## SurfaceHub; these are the shells around them.
##
## Layout (x, z at ground level):
##   Sifting Shed  (-13, 44.5)   Trading Post (-4.5, 46.5)
##   Workshop      (3.5, 46.5)   Museum hall  x 7.5..37.5, z 43..52
class_name CampBuildings
extends RefCounted

const SHED := Vector3(-13.0, 0.0, 44.5)
const TRADING := Vector3(-4.5, 0.0, 46.5)
const WORKSHOP := Vector3(3.5, 0.0, 46.5)
const MUSEUM_X := Vector2(7.5, 37.5)
const MUSEUM_Z := Vector2(43.0, 52.0)
const MUSEUM_H := 7.5


static func _root(parent: Node3D, origin: Vector3, ground_y: float, name: String) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.position = origin + Vector3(0, ground_y, 0)
	parent.add_child(n)
	return n


static func _planks(n: Node3D, size: Vector3, pos: Vector3, a: Color, b: Color, vertical := false) -> void:
	# A plank wall: one collision box, plus alternating-tone boards on top.
	LowPoly.wall(n, size, pos, LowPoly.mat(a))
	var along_x := size.x >= size.z
	var length := size.x if along_x else size.z
	var count := int(length / 0.5)
	if vertical:
		for i in count:
			var off := -length * 0.5 + 0.25 + i * 0.5
			var p := pos + (Vector3(off, 0, -size.z * 0.5 - 0.01) if along_x else Vector3(-size.x * 0.5 - 0.01, 0, off))
			var s := Vector3(0.46, size.y, 0.02) if along_x else Vector3(0.02, size.y, 0.46)
			LowPoly.box(n, s, LowPoly.mat(b if i % 2 == 0 else a), p)


# ---------------------------------------------------------------- shed

static func sifting_shed(parent: Node3D, ground_y: float) -> Node3D:
	var n := _root(parent, SHED, ground_y, "SiftingShed")
	var wood := Color(0.52, 0.36, 0.2)
	var wood2 := Color(0.46, 0.31, 0.17)
	var dark := LowPoly.mat(Color(0.32, 0.2, 0.1))
	LowPoly.box(n, Vector3(6.2, 0.06, 5.2), LowPoly.mat(Color(0.45, 0.34, 0.22)), Vector3(0, 0.03, 0))
	for x in [-2.95, 2.95]:
		LowPoly.wall(n, Vector3(0.24, 3.3, 0.24), Vector3(x, 1.65, -2.45), dark)
		LowPoly.wall(n, Vector3(0.24, 2.7, 0.24), Vector3(x, 1.35, 2.45), dark)
	_planks(n, Vector3(6.0, 2.6, 0.12), Vector3(0, 1.3, 2.45), wood, wood2, true)
	for x in [-2.95, 2.95]:
		_planks(n, Vector3(0.12, 2.3, 3.2), Vector3(x, 1.15, 0.8), wood, wood2, true)
	LowPoly.wall(n, Vector3(6.8, 0.14, 5.8), Vector3(0, 3.05, 0), LowPoly.mat(Color(0.38, 0.4, 0.36)), Vector3(7, 0, 0))
	LowPoly.sign_board(n, "SIFTING SHED", Vector3(0, 3.6, -2.75), 3.8)
	# Dirt heaps, buckets and a hopper on the back wall.
	var dirt := LowPoly.mat(Color(0.47, 0.33, 0.2))
	LowPoly.cyl(n, 0.0, 0.9, 0.8, dirt, Vector3(-2.0, 0.4, 1.6), 7)
	LowPoly.cyl(n, 0.0, 0.6, 0.55, LowPoly.mat(Color(0.42, 0.38, 0.33)), Vector3(2.1, 0.28, 1.7), 7)
	for i in 3:
		LowPoly.cyl(n, 0.22, 0.18, 0.4, LowPoly.mat(Color(0.35, 0.37, 0.4), 0.5), Vector3(1.0 + i * 0.5, 0.2, 2.0), 8)
	LowPoly.box(n, Vector3(1.4, 0.9, 0.9), LowPoly.mat(wood2), Vector3(0, 2.0, 1.9), Vector3(-20, 0, 0))
	LowPoly.solid_cyl(n, 0.8, 0.8, Vector3(-2.0, 0.4, 1.6))           # heaps and buckets are solid
	LowPoly.solid_cyl(n, 0.5, 0.55, Vector3(2.1, 0.28, 1.7))
	LowPoly.solid(n, Vector3(1.5, 0.4, 0.5), Vector3(1.5, 0.2, 2.0))
	LowPoly.lamp(n, Vector3(0, 2.6, 0.3), 8.0, 1.1)
	return n


# ---------------------------------------------------------------- trading post

static func trading_post(parent: Node3D, ground_y: float) -> Node3D:
	var n := _root(parent, TRADING, ground_y, "TradingPost")
	var wall := Color(0.62, 0.48, 0.3)
	var wall2 := Color(0.57, 0.43, 0.26)
	var dark := LowPoly.mat(Color(0.32, 0.2, 0.1))
	LowPoly.box(n, Vector3(6.2, 0.06, 5.2), LowPoly.mat(Color(0.5, 0.38, 0.24)), Vector3(0, 0.03, 0))
	_planks(n, Vector3(6.0, 3.0, 0.14), Vector3(0, 1.5, 2.45), wall, wall2, true)
	for x in [-2.95, 2.95]:
		_planks(n, Vector3(0.14, 3.0, 5.0), Vector3(x, 1.5, 0), wall, wall2, true)
		LowPoly.wall(n, Vector3(0.24, 3.2, 0.24), Vector3(x, 1.6, -2.45), dark)
	LowPoly.wall(n, Vector3(6.6, 0.16, 5.6), Vector3(0, 3.15, 0.1), LowPoly.mat(Color(0.4, 0.28, 0.16)))
	# Striped canvas awning over the counter.
	for i in 12:
		var c := Color(0.75, 0.2, 0.15) if i % 2 == 0 else Color(0.93, 0.88, 0.75)
		LowPoly.box(n, Vector3(0.52, 0.05, 1.4), LowPoly.mat(c), Vector3(-2.86 + i * 0.52, 2.85, -3.0), Vector3(-18, 0, 0))
	LowPoly.sign_board(n, "TRADING POST", Vector3(0, 3.65, -2.65), 3.8)
	# Shelves with jars of gems and stacked crates.
	var shelf := LowPoly.mat(Color(0.4, 0.26, 0.13))
	var gem_cols := [Color(0.85, 0.9, 1.0), Color(1.0, 0.6, 0.1), Color(0.9, 0.1, 0.2)]
	for s in 2:
		var y := 1.2 + s * 0.7
		LowPoly.box(n, Vector3(4.6, 0.06, 0.4), shelf, Vector3(0, y, 2.15))
		for j in 7:
			var col: Color = gem_cols[(j + s) % 3]
			LowPoly.cyl(n, 0.1, 0.1, 0.28, LowPoly.mat(col, 0.2, 0.4), Vector3(-1.9 + j * 0.62, y + 0.17, 2.15), 6)
	var crate := LowPoly.mat(Color(0.6, 0.45, 0.25))
	LowPoly.box(n, Vector3(0.8, 0.8, 0.8), crate, Vector3(-2.2, 0.4, 1.0))
	LowPoly.box(n, Vector3(0.6, 0.6, 0.6), crate, Vector3(-2.2, 1.1, 1.0), Vector3(0, 20, 0))
	LowPoly.solid(n, Vector3(4.6, 2.2, 0.45), Vector3(0, 1.1, 2.15))   # shelves
	LowPoly.solid(n, Vector3(0.85, 1.4, 0.85), Vector3(-2.2, 0.7, 1.0))   # crates
	LowPoly.lamp(n, Vector3(0, 2.6, 0.2), 8.0, 1.1)
	return n


## The Sell Box station model: a counter with a cash box on top.
static func sell_counter() -> Node3D:
	var n := Node3D.new()
	var top := LowPoly.mat(Color(0.42, 0.27, 0.13))
	LowPoly.box(n, Vector3(3.0, 1.0, 0.7), LowPoly.mat(Color(0.55, 0.4, 0.22)), Vector3(0, 0.5, 0))
	LowPoly.box(n, Vector3(3.2, 0.08, 0.85), top, Vector3(0, 1.04, 0))
	LowPoly.box(n, Vector3(0.6, 0.35, 0.4), LowPoly.mat(Color(0.25, 0.25, 0.28), 0.4), Vector3(-0.7, 1.25, 0))
	LowPoly.box(n, Vector3(0.3, 0.04, 0.2), LowPoly.mat(Color(0.95, 0.8, 0.2), 0.3, 0.3), Vector3(-0.7, 1.44, 0))
	LowPoly.box(n, Vector3(0.5, 0.05, 0.35), LowPoly.mat(Color(0.93, 0.88, 0.72)), Vector3(0.7, 1.11, 0), Vector3(0, 12, 0))
	LowPoly.cyl(n, 0.15, 0.15, 0.06, LowPoly.mat(Color(0.75, 0.6, 0.2), 0.3), Vector3(0.2, 1.11, 0.1), 8)
	return n


# ---------------------------------------------------------------- workshop

static func workshop(parent: Node3D, ground_y: float) -> Node3D:
	var n := _root(parent, WORKSHOP, ground_y, "Workshop")
	var metal := Color(0.47, 0.52, 0.55)
	var metal2 := Color(0.41, 0.46, 0.5)
	var beam := LowPoly.mat(Color(0.3, 0.3, 0.32), 0.5)
	LowPoly.box(n, Vector3(6.2, 0.06, 5.2), LowPoly.mat(Color(0.5, 0.5, 0.48)), Vector3(0, 0.03, 0))
	_planks(n, Vector3(6.0, 3.0, 0.12), Vector3(0, 1.5, 2.45), metal, metal2, true)
	for x in [-2.95, 2.95]:
		_planks(n, Vector3(0.12, 3.0, 5.0), Vector3(x, 1.5, 0), metal, metal2, true)
		LowPoly.wall(n, Vector3(0.22, 3.3, 0.22), Vector3(x, 1.65, -2.45), beam)
	LowPoly.wall(n, Vector3(6.6, 0.14, 5.8), Vector3(0, 3.2, 0), LowPoly.mat(Color(0.55, 0.32, 0.22), 0.6), Vector3(-6, 0, 0))
	LowPoly.sign_board(n, "WORKSHOP", Vector3(0, 3.75, -2.7), 3.2)
	# Tool board, a big wall gear, barrels and an anvil.
	LowPoly.box(n, Vector3(2.4, 1.2, 0.05), LowPoly.mat(Color(0.55, 0.42, 0.25)), Vector3(-1.2, 1.8, 2.36))
	var steel := LowPoly.mat(Color(0.62, 0.64, 0.68), 0.35)
	for i in 4:
		LowPoly.box(n, Vector3(0.06, 0.8, 0.04), steel, Vector3(-2.0 + i * 0.5, 1.8, 2.32), Vector3(0, 0, -10 + i * 7))
	var gear := LowPoly.cyl(n, 0.7, 0.7, 0.12, LowPoly.mat(Color(0.6, 0.45, 0.2), 0.4), Vector3(1.6, 2.0, 2.33), 12, Vector3(90, 0, 0))
	gear.name = "Gear"
	for i in 8:
		var a := TAU * i / 8.0
		LowPoly.box(n, Vector3(0.22, 0.22, 0.12), LowPoly.mat(Color(0.6, 0.45, 0.2), 0.4), Vector3(1.6 + cos(a) * 0.78, 2.0 + sin(a) * 0.78, 2.33), Vector3(0, 0, rad_to_deg(a)))
	var barrel := LowPoly.mat(Color(0.25, 0.4, 0.55), 0.5)
	LowPoly.cyl(n, 0.35, 0.35, 0.9, barrel, Vector3(-2.3, 0.45, -0.5), 10)
	LowPoly.cyl(n, 0.35, 0.35, 0.9, barrel, Vector3(-2.3, 0.45, 0.3), 10)
	LowPoly.box(n, Vector3(0.4, 0.5, 0.3), LowPoly.mat(Color(0.2, 0.2, 0.22), 0.4), Vector3(1.9, 0.25, 0.9))
	LowPoly.box(n, Vector3(0.7, 0.2, 0.32), LowPoly.mat(Color(0.2, 0.2, 0.22), 0.4), Vector3(1.9, 0.6, 0.9))
	LowPoly.solid(n, Vector3(0.75, 0.9, 1.55), Vector3(-2.3, 0.45, -0.1))   # barrels
	LowPoly.solid(n, Vector3(0.7, 0.7, 0.35), Vector3(1.9, 0.35, 0.9))      # anvil
	LowPoly.lamp(n, Vector3(0, 2.7, 0.2), 8.0, 1.1, Color(1.0, 0.85, 0.65))
	return n


# ---------------------------------------------------------------- museum

static func museum_hall(parent: Node3D, ground_y: float, banner_colors: Array) -> Node3D:
	var cx := (MUSEUM_X.x + MUSEUM_X.y) * 0.5
	var cz := (MUSEUM_Z.x + MUSEUM_Z.y) * 0.5
	var w := MUSEUM_X.y - MUSEUM_X.x
	var d := MUSEUM_Z.y - MUSEUM_Z.x
	var h := MUSEUM_H
	var n := _root(parent, Vector3(cx, 0, cz), ground_y, "Museum")
	var stone := LowPoly.mat(Color(0.86, 0.82, 0.74))
	var stone_dark := LowPoly.mat(Color(0.72, 0.68, 0.6))
	var inner := LowPoly.mat(Color(0.9, 0.84, 0.7))
	# Floor tiles in a soft checker.
	for i in 10:
		for j in 3:
			var c := Color(0.66, 0.62, 0.56) if (i + j) % 2 == 0 else Color(0.58, 0.55, 0.5)
			LowPoly.box(n, Vector3(w / 10.0, 0.1, d / 3.0), LowPoly.mat(c, 0.5), Vector3(-w * 0.5 + w / 20.0 + i * w / 10.0, 0.05, -d * 0.5 + d / 6.0 + j * d / 3.0))
	LowPoly.box(n, Vector3(w - 2.0, 0.02, 1.6), LowPoly.mat(Color(0.55, 0.15, 0.12)), Vector3(0, 0.11, -d * 0.5 + 1.1))
	# Walls.
	LowPoly.wall(n, Vector3(w + 0.8, h, 0.4), Vector3(0, h * 0.5, d * 0.5 + 0.2), inner)
	for sx in [-1.0, 1.0]:
		LowPoly.wall(n, Vector3(0.4, h, d + 0.4), Vector3(sx * (w * 0.5 + 0.2), h * 0.5, 0), inner)
	LowPoly.wall(n, Vector3(w + 1.6, 0.35, d + 1.6), Vector3(0, h + 0.175, 0), stone_dark)
	# Portico: columns between the pedestals, entablature and pediment.
	var front := -d * 0.5
	for x in [-14.6, -9.5, -3.5, 2.5, 8.5, 14.6]:
		LowPoly.box(n, Vector3(1.0, 0.3, 1.0), stone_dark, Vector3(x, 0.15, front))
		var col := StaticBody3D.new()
		col.position = Vector3(x, h * 0.5, front)
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.4
		sh.height = h
		cs.shape = sh
		col.add_child(cs)
		LowPoly.cyl(col, 0.34, 0.4, h, stone, Vector3.ZERO, 10)
		n.add_child(col)
	LowPoly.wall(n, Vector3(w + 1.6, 1.0, 1.2), Vector3(0, h + 0.2, front), stone)
	var ped := PrismMesh.new()
	ped.size = Vector3(w + 1.6, 1.8, 1.0)
	LowPoly.mesh(n, ped, stone, Vector3(0, h + 1.6, front))
	LowPoly.sign_board(n, "DINO MUSEUM", Vector3(0, h + 0.2, front - 0.65), 7.0, Color(1.0, 0.9, 0.55))
	# Species banners above each pedestal and soft interior lights.
	for i in banner_colors.size():
		var bx: float = 10.0 + i * 6.0 - cx
		LowPoly.box(n, Vector3(1.4, 2.4, 0.05), LowPoly.mat(banner_colors[i]), Vector3(bx, 5.9, d * 0.5 - 0.04))
		LowPoly.box(n, Vector3(1.6, 0.08, 0.08), LowPoly.mat(Color(0.75, 0.6, 0.2), 0.3), Vector3(bx, 7.15, d * 0.5 - 0.06))
	for x in [-9.0, 0.0, 9.0]:
		LowPoly.lamp(n, Vector3(x, h - 1.2, 0.5), 11.0, 1.4, Color(1.0, 0.88, 0.7))
		LowPoly.cyl(n, 0.3, 0.1, 0.25, LowPoly.mat(Color(1.0, 0.85, 0.55), 0.5, 2.0), Vector3(x, h - 0.4, 0.5), 8)
	return n


# ---------------------------------------------------------------- camp life

static func campsite(parent: Node3D, ground_y: float) -> void:
	var n := _root(parent, Vector3(-19.5, 0, 40.5), ground_y, "Campsite")
	var tent := PrismMesh.new()
	tent.size = Vector3(3.2, 2.2, 3.6)
	LowPoly.mesh(n, tent, LowPoly.mat(Color(0.78, 0.5, 0.24)), Vector3(-0.5, 1.1, 5.0))
	LowPoly.box(n, Vector3(0.9, 1.4, 0.05), LowPoly.mat(Color(0.25, 0.15, 0.08)), Vector3(-0.5, 0.7, 3.19))
	LowPoly.solid(n, Vector3(3.0, 2.0, 3.4), Vector3(-0.5, 1.0, 5.0))      # tent
	# Campfire: ring of stones, logs, emissive embers and a flickering light.
	for i in 8:
		var a := TAU * i / 8.0
		LowPoly.sphere(n, 0.22, LowPoly.mat(Color(0.45, 0.44, 0.42)), Vector3(cos(a) * 0.8, 0.1, sin(a) * 0.8), 6)
	var logm := LowPoly.mat(Color(0.35, 0.22, 0.1))
	LowPoly.cyl(n, 0.1, 0.1, 1.1, logm, Vector3(0, 0.15, 0), 6, Vector3(0, 30, 80))
	LowPoly.cyl(n, 0.1, 0.1, 1.1, logm, Vector3(0, 0.15, 0), 6, Vector3(0, -40, 80))
	var flame := LowPoly.cyl(n, 0.0, 0.35, 0.8, LowPoly.mat(Color(1.0, 0.55, 0.15), 0.5, 3.0), Vector3(0, 0.55, 0), 6)
	flame.name = "Flame"
	var fire := LowPoly.lamp(n, Vector3(0, 1.0, 0), 10.0, 1.6, Color(1.0, 0.6, 0.3))
	fire.name = "FireLight"
	fire.set_meta("flicker", true)
	LowPoly.solid_cyl(n, 0.95, 0.5, Vector3(0, 0.25, 0))                 # fire ring
	# Logs to sit on.
	LowPoly.cyl(n, 0.22, 0.22, 1.6, logm, Vector3(0, 0.22, -1.7), 7, Vector3(0, 0, 90))
	LowPoly.cyl(n, 0.22, 0.22, 1.6, logm, Vector3(1.7, 0.22, 0.2), 7, Vector3(90, 0, 0))
	LowPoly.solid(n, Vector3(1.6, 0.44, 0.44), Vector3(0, 0.22, -1.7))
	LowPoly.solid(n, Vector3(0.44, 0.44, 1.6), Vector3(1.7, 0.22, 0.2))


static func paths_and_lanterns(parent: Node3D, ground_y: float) -> void:
	var dirt := LowPoly.mat(Color(0.52, 0.42, 0.29))
	var y := ground_y + 0.012
	# From the spawn toward each building.
	LowPoly.box(parent, Vector3(3, 0.02, 9), dirt, Vector3(0, y, 37.5))
	LowPoly.box(parent, Vector3(26, 0.02, 2.2), dirt, Vector3(-6, y, 41.2))
	LowPoly.box(parent, Vector3(22, 0.02, 2.2), dirt, Vector3(14, y, 41.2))
	for p in SurfaceHub.LANTERNS:
		LowPoly.lantern_post(parent, p + Vector3(0, ground_y, 0))
