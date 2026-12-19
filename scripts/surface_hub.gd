## Surface Camp: flat ground around the dig site, the camp buildings
## (scripts/world/camp_buildings.gd), the stations inside them, the camp
## NPCs (scripts/npc/) and the day/night Atmosphere (scripts/world/).
## Every station is a StaticBody3D tagged with a "station" meta value; the
## player's interaction ray reads that tag. Example: looking at the counter in
## the Trading Post and pressing [E] finds meta "sell" and opens the Sell Box.
class_name SurfaceHub
extends Node3D

const GROUND_Y := -0.5
const SPAWN := Vector3(0.0, 0.6, 37.0)
const PEDESTAL_X := [10.0, 16.0, 22.0, 28.0, 34.0]
const PEDESTAL_Z := 47.0

## Banner colour per species, hung on the museum's back wall.
const BANNERS := [Color(0.55, 0.2, 0.15), Color(0.25, 0.4, 0.25), Color(0.2, 0.3, 0.5), Color(0.5, 0.4, 0.15), Color(0.35, 0.15, 0.35)]

var npc_director: NpcDirector
var atmosphere: Atmosphere
var _pedestals := {}   # species id -> {"ghost": [Node3D], "solid": [Node3D], "label": Label3D}


func build() -> void:
	_ground()
	_bounds()
	CampBuildings.sifting_shed(self, GROUND_Y)
	CampBuildings.trading_post(self, GROUND_Y)
	CampBuildings.workshop(self, GROUND_Y)
	CampBuildings.campsite(self, GROUND_Y)
	CampBuildings.paths_and_lanterns(self, GROUND_Y)
	_station("sifter", CampBuildings.SHED + Vector3(0, GROUND_Y, -1.3), _sifter_model(), Vector3(2.2, 1.6, 1.6))
	_station("sell", CampBuildings.TRADING + Vector3(0, GROUND_Y, -1.9), CampBuildings.sell_counter(), Vector3(3.2, 1.3, 0.9))
	_station("workbench", CampBuildings.WORKSHOP + Vector3(-0.4, GROUND_Y, 0.3), _bench_model(), Vector3(2.2, 1.6, 1.2))
	_museum()
	_decor()
	npc_director = NpcDirector.new()
	npc_director.name = "NpcDirector"
	add_child(npc_director)
	npc_director.build(self, GROUND_Y)
	atmosphere = Atmosphere.new()
	atmosphere.name = "Atmosphere"
	add_child(atmosphere)
	atmosphere.setup(get_parent())
	GameData.museum_changed.connect(_refresh_pedestal)
	for s in GameData.SPECIES:
		_refresh_pedestal(s.id)


func spawn_transform() -> Transform3D:
	return Transform3D(Basis(), SPAWN)   # facing -Z, toward the quarry


# ---------------------------------------------------------------- helpers

func _mat(c: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func _mesh(parent: Node3D, m: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi


func _box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mesh(parent, b, mat, pos, rot)


func _solid_box(size: Vector3, center: Vector3, mat: Material, visible_mesh := true) -> void:
	var body := StaticBody3D.new()
	body.position = center
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	if visible_mesh:
		_box(body, size, mat, Vector3.ZERO)
	add_child(body)


func _label(parent: Node3D, text: String, pos: Vector3) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 48
	l.pixel_size = 0.006
	l.outline_size = 12
	l.modulate = Color(1, 0.95, 0.8)
	parent.add_child(l)
	return l


# ---------------------------------------------------------------- ground

## Four slabs around the 64x64 dig volume, leaving the hole for the voxels.
func _ground() -> void:
	var grass := _mat(Color(0.36, 0.55, 0.25))
	var t := 4.0
	var cy := GROUND_Y - t * 0.5
	_solid_box(Vector3(200, t, 68), Vector3(0, cy, -66), grass)
	_solid_box(Vector3(200, t, 68), Vector3(0, cy, 66), grass)
	_solid_box(Vector3(68, t, 64), Vector3(-66, cy, 0), grass)
	_solid_box(Vector3(68, t, 64), Vector3(66, cy, 0), grass)


func _bounds() -> void:
	for d in [Vector3(0, 0, -100), Vector3(0, 0, 100), Vector3(-100, 0, 0), Vector3(100, 0, 0)]:
		var size := Vector3(200, 40, 1) if d.x == 0 else Vector3(1, 40, 200)
		_solid_box(size, d + Vector3(0, 10, 0), null, false)


# ---------------------------------------------------------------- stations

## Stations are named by the painted sign on their building; the HUD shows
## the "[E] ..." prompt when you look at one, so no floating labels.
func _station(tag: String, pos: Vector3, model: Node3D, box_size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.set_meta("station", tag)
	body.add_child(model)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = box_size
	cs.shape = sh
	cs.position = Vector3(0, box_size.y * 0.5, 0)
	body.add_child(cs)
	add_child(body)
	return body


func _sifter_model() -> Node3D:
	var n := Node3D.new()
	var wood := _mat(Color(0.55, 0.38, 0.2))
	var metal := _mat(Color(0.5, 0.52, 0.55), 0.4)
	for x in [-0.9, 0.9]:
		for z in [-0.6, 0.6]:
			_box(n, Vector3(0.12, 1.2, 0.12), wood, Vector3(x, 0.6, z))
	_box(n, Vector3(2.0, 0.1, 1.4), metal, Vector3(0, 1.15, 0), Vector3(0, 0, 6))
	_box(n, Vector3(2.0, 0.3, 0.08), wood, Vector3(0, 1.3, 0.7))
	_box(n, Vector3(2.0, 0.3, 0.08), wood, Vector3(0, 1.3, -0.7))
	var pile := CylinderMesh.new()
	pile.top_radius = 0.0
	pile.bottom_radius = 0.6
	pile.height = 0.5
	_mesh(n, pile, _mat(Color(0.47, 0.33, 0.2)), Vector3(0, 0.25, 0))
	return n


func _crate_model() -> Node3D:
	var n := Node3D.new()
	_box(n, Vector3(1.4, 1.0, 1.0), _mat(Color(0.6, 0.45, 0.25)), Vector3(0, 0.5, 0))
	_box(n, Vector3(0.5, 0.4, 0.4), _mat(Color(0.25, 0.25, 0.28), 0.4), Vector3(0, 1.2, 0))
	_box(n, Vector3(0.3, 0.05, 0.25), _mat(Color(0.95, 0.8, 0.2), 0.3), Vector3(0, 1.43, 0))
	return n


func _bench_model() -> Node3D:
	var n := Node3D.new()
	var wood := _mat(Color(0.45, 0.3, 0.17))
	_box(n, Vector3(2.0, 0.12, 1.0), wood, Vector3(0, 0.95, 0))
	for x in [-0.9, 0.9]:
		_box(n, Vector3(0.12, 0.95, 0.9), wood, Vector3(x, 0.47, 0))
	_box(n, Vector3(0.5, 0.2, 0.3), _mat(Color(0.3, 0.3, 0.35), 0.3), Vector3(-0.5, 1.1, 0))
	_box(n, Vector3(0.08, 0.08, 0.7), _mat(Color(0.7, 0.7, 0.72), 0.3), Vector3(0.4, 1.05, 0), Vector3(0, 30, 0))
	return n


# ---------------------------------------------------------------- museum

func _museum() -> void:
	var stone := _mat(Color(0.78, 0.76, 0.72))
	CampBuildings.museum_hall(self, GROUND_Y, BANNERS)
	var bone := FossilMeshBuilder.bone_material()
	var ghost := FossilMeshBuilder.ghost_material()
	for i in GameData.SPECIES.size():
		var s: Dictionary = GameData.SPECIES[i]
		var body := StaticBody3D.new()
		body.position = Vector3(PEDESTAL_X[i], GROUND_Y, PEDESTAL_Z)
		body.set_meta("station", "museum:" + s.id)
		var base := CylinderMesh.new()
		base.top_radius = 1.5
		base.bottom_radius = 1.7
		base.height = 0.4
		base.radial_segments = 8
		_mesh(body, base, stone, Vector3(0, 0.2, 0))
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 1.6
		sh.height = 0.4
		cs.shape = sh
		cs.position = Vector3(0, 0.2, 0)
		body.add_child(cs)
		# A tall trigger-only box above the base so the skeleton is clickable too.
		var hit := Area3D.new()
		hit.collision_layer = 4
		hit.monitoring = false
		hit.set_meta("station", "museum:" + s.id)
		var hcs := CollisionShape3D.new()
		var hsh := BoxShape3D.new()
		hsh.size = Vector3(3.2, 2.6, 2.0)
		hcs.shape = hsh
		hcs.position = Vector3(0, 1.6, 0)
		hit.add_child(hcs)
		body.add_child(hit)
		var skel := Node3D.new()
		skel.position = Vector3(0, 0.4, 0)
		var sc: float = FossilMeshBuilder.SCALE[s.id]
		skel.scale = Vector3.ONE * (1.1 if s.id == "trex" else 1.5)   # side-on view from the camp
		body.add_child(skel)
		var ghosts := []
		var solids := []
		for p in 5:
			var g := FossilMeshBuilder.build_part(s.id, p, ghost)
			var b := FossilMeshBuilder.build_part(s.id, p, bone)
			var mount: Vector3 = FossilMeshBuilder.MOUNT[s.id][p] * sc
			g.position = mount
			b.position = mount
			skel.add_child(g)
			skel.add_child(b)
			ghosts.append(g)
			solids.append(b)
		var label := _label(body, "", Vector3(0, 4.2, 0))
		label.font_size = 36
		add_child(body)
		_pedestals[s.id] = {"ghost": ghosts, "solid": solids, "label": label}


func _refresh_pedestal(species_id: String) -> void:
	if not _pedestals.has(species_id):
		return
	var ped: Dictionary = _pedestals[species_id]
	var s := GameData.species_by_id(species_id)
	var n := 0
	for p in 5:
		var on: bool = GameData.museum[species_id][p]
		ped.ghost[p].visible = not on
		ped.solid[p].visible = on
		if on:
			n += 1
	var status := "COMPLETE!" if n == 5 else "%d / 5 bones" % n
	ped.label.text = "%s (%s)\n%s" % [s.name, s.rarity, status]
	ped.label.modulate = Color.GOLD if n == 5 else Color(1, 0.95, 0.8)


# ---------------------------------------------------------------- decor

func _decor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var trunk := _mat(Color(0.4, 0.27, 0.15))
	var leaves := _mat(Color(0.2, 0.42, 0.2))
	var placed := 0
	while placed < 60:
		var p := Vector3(rng.randf_range(-90, 90), GROUND_Y, rng.randf_range(-90, 90))
		var in_dig := absf(p.x) < 36 and absf(p.z) < 36
		var in_camp := p.x > -25 and p.x < 42 and p.z > 32 and p.z < 58
		if in_dig or in_camp:
			continue
		placed += 1
		var t := Node3D.new()
		t.position = p
		var h := rng.randf_range(3.0, 6.0)
		var tc := CylinderMesh.new()
		tc.top_radius = 0.2
		tc.bottom_radius = 0.3
		tc.height = h
		tc.radial_segments = 6
		_mesh(t, tc, trunk, Vector3(0, h * 0.5, 0))
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = rng.randf_range(1.5, 2.5)
		cone.height = h
		cone.radial_segments = 7
		_mesh(t, cone, leaves, Vector3(0, h * 1.1, 0))
		add_child(t)
