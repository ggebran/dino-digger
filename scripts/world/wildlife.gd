## Small animals that make the land feel alive. None of them are solid, so
## they never block the player or the dig brush.
##   Birds      two flocks wheeling over the map by day, gone at night
##   Butterflies flutter around the flower patches by day
##   Rabbits    hop around the meadows and bolt when you get close
##   Ducks      paddle laps around the lily pond
##   Fireflies  glow over the camp and the pond at night
## Rabbits read the terrain height from the voxel density, so they hop down
## into a dug hole and back out instead of floating over it. Example: a rabbit
## hopping onto a spot you dug 1 m deep lands 1 m lower.
class_name Wildlife
extends Node3D

const RABBITS := 8
const FLEE_RANGE := 6.0

var world: VoxelWorld
var birds: Array[Node3D] = []
var butterflies: Array[Node3D] = []
var rabbits: Array[Dictionary] = []
var ducks: Array[Node3D] = []

var _atmo: Atmosphere
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _fireflies: Array[CPUParticles3D] = []
var _flock_centres := [Vector3(-30, 22, -20), Vector3(40, 28, 10)]


func setup(p_world: VoxelWorld, atmo: Atmosphere) -> void:
	world = p_world
	_atmo = atmo
	_rng.seed = 2024
	_build_birds()
	_build_butterflies()
	_build_rabbits()
	_build_ducks()
	_build_fireflies()


# ---------------------------------------------------------------- builders

func _wing_pair(n: Node3D, span: float, chord: float, mat: Material) -> Array:
	var wings := []
	for side in [-1.0, 1.0]:
		var pivot := Node3D.new()
		n.add_child(pivot)
		LowPoly.box(pivot, Vector3(span, 0.02, chord), mat, Vector3(side * span * 0.5, 0, 0))
		pivot.set_meta("side", side)
		wings.append(pivot)
	return wings


func _build_birds() -> void:
	var body_mat := LowPoly.mat(Color(0.18, 0.16, 0.15))
	for f in 2:
		for i in 7:
			var b := Node3D.new()
			LowPoly.box(b, Vector3(0.14, 0.12, 0.5), body_mat, Vector3.ZERO)
			LowPoly.box(b, Vector3(0.05, 0.04, 0.12), LowPoly.mat(Color(0.85, 0.6, 0.2)), Vector3(0, 0, -0.3))
			b.set_meta("wings", _wing_pair(b, 0.45, 0.2, body_mat))
			b.set_meta("flock", f)
			b.set_meta("phase", _rng.randf() * TAU)
			b.set_meta("radius", _rng.randf_range(10.0, 18.0))
			b.set_meta("height", _rng.randf_range(-3.0, 3.0))
			b.set_meta("speed", _rng.randf_range(0.18, 0.26) * (1.0 if f == 0 else -1.0))
			add_child(b)
			birds.append(b)


func _build_butterflies() -> void:
	var spots: Array[Vector3] = []
	var nature := get_parent().get_node_or_null("Nature") as Nature
	if nature:
		spots = nature.flower_spots
	if spots.is_empty():
		spots = [Vector3(30, -0.5, 60), Vector3(-50, -0.5, 50)]
	var cols := [Color(1.0, 0.65, 0.1), Color(0.95, 0.95, 1.0), Color(0.45, 0.6, 1.0), Color(1.0, 0.9, 0.25)]
	for i in 16:
		var b := Node3D.new()
		var m := LowPoly.mat(cols[i % cols.size()], 0.7)
		LowPoly.box(b, Vector3(0.02, 0.02, 0.1), LowPoly.mat(Color(0.1, 0.08, 0.06)), Vector3.ZERO)
		b.set_meta("wings", _wing_pair(b, 0.09, 0.1, m))
		b.set_meta("home", spots[i % spots.size()] + Vector3(0, 0.6, 0))
		b.set_meta("phase", _rng.randf() * 100.0)
		add_child(b)
		butterflies.append(b)


func _build_rabbits() -> void:
	var fur := [Color(0.55, 0.45, 0.35), Color(0.62, 0.58, 0.52), Color(0.42, 0.33, 0.25)]
	var placed := 0
	var tries := 0
	while placed < RABBITS and tries < 400:
		tries += 1
		var p := Vector3(_rng.randf_range(-80, 80), 0, _rng.randf_range(-80, 80))
		if not _rabbit_ok(p):
			continue
		var r := Node3D.new()
		r.name = "Rabbit%d" % placed
		var m := LowPoly.mat(fur[placed % fur.size()])
		LowPoly.sphere(r, 0.16, m, Vector3(0, 0.16, 0.05), 6)                     # body
		LowPoly.sphere(r, 0.1, m, Vector3(0, 0.27, -0.15), 6)                     # head
		for x in [-0.04, 0.04]:
			LowPoly.box(r, Vector3(0.035, 0.16, 0.05), m, Vector3(x, 0.42, -0.13), Vector3(-12, 0, 0))   # ears
		LowPoly.sphere(r, 0.05, LowPoly.mat(Color(0.95, 0.93, 0.9)), Vector3(0, 0.2, 0.2), 5)          # tail
		p.y = world.ground_y(p.x, p.z)
		r.position = p
		add_child(r)
		rabbits.append({"node": r, "from": p, "to": p, "t": 1.0, "wait": _rng.randf_range(0.5, 3.0), "fleeing": false})
		placed += 1


func _rabbit_ok(p: Vector3) -> bool:
	if absf(p.x) > 88.0 or absf(p.z) > 88.0:
		return false
	if world.zone_at(p) != "":
		return false
	var c := VoxelWorld.POND_CENTER
	if Vector2((p.x - c.x) / (VoxelWorld.POND_RADII.x + 1.0), (p.z - c.z) / (VoxelWorld.POND_RADII.z + 1.0)).length() < 1.0:
		return false
	var q := VoxelWorld.QUARRY_CENTER
	return Vector2(p.x - q.x, p.z - q.z).length() > 9.5


func _build_ducks() -> void:
	var body := LowPoly.mat(Color(0.45, 0.35, 0.25))
	var head := LowPoly.mat(Color(0.12, 0.4, 0.25), 0.5)
	for i in 3:
		var d := Node3D.new()
		LowPoly.sphere(d, 0.2, body, Vector3(0, 0.05, 0), 7)
		LowPoly.sphere(d, 0.11, head, Vector3(0, 0.25, -0.17), 6)
		LowPoly.box(d, Vector3(0.07, 0.03, 0.1), LowPoly.mat(Color(0.95, 0.65, 0.15)), Vector3(0, 0.23, -0.29))
		d.set_meta("phase", TAU * i / 3.0 + _rng.randf() * 0.4)
		d.set_meta("ring", _rng.randf_range(0.35, 0.6))
		add_child(d)
		ducks.append(d)


func _build_fireflies() -> void:
	var spots := [[Vector3(-4, 0.8, 38), Vector3(26, 1.5, 6)], [VoxelWorld.POND_CENTER + Vector3(0, 0.9, 0), Vector3(12, 1.2, 10)]]
	for s in spots:
		var p := CPUParticles3D.new()
		p.amount = 50
		p.lifetime = 5.0
		p.local_coords = false
		p.position = s[0]
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = s[1]
		p.gravity = Vector3.ZERO
		p.direction = Vector3(0, 1, 0)
		p.spread = 180.0
		p.initial_velocity_min = 0.1
		p.initial_velocity_max = 0.35
		var q := QuadMesh.new()
		q.size = Vector2(0.07, 0.07)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.emission_enabled = true
		m.emission = Color(0.8, 1.0, 0.3)
		m.emission_energy_multiplier = 3.0
		q.material = m
		p.mesh = q
		var blink := Gradient.new()
		blink.set_color(0, Color(0.8, 1.0, 0.3, 0.0))
		blink.set_color(1, Color(0.8, 1.0, 0.3, 0.0))
		blink.add_point(0.3, Color(0.85, 1.0, 0.35, 1.0))
		blink.add_point(0.6, Color(0.85, 1.0, 0.35, 0.2))
		blink.add_point(0.8, Color(0.85, 1.0, 0.35, 0.9))
		p.color_ramp = blink
		p.emitting = false
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		_fireflies.append(p)


# ---------------------------------------------------------------- per frame

func _process(delta: float) -> void:
	_t += delta
	var daylight := _atmo.daylight if _atmo else 1.0
	var day := daylight > 0.25
	for i in birds.size():
		var b := birds[i]
		b.visible = day
		if not day:
			continue
		var f: int = b.get_meta("flock")
		var centre: Vector3 = _flock_centres[f] + Vector3(sin(_t * 0.03 + f) * 25.0, 0, cos(_t * 0.025 + f * 2.0) * 25.0)
		var a: float = b.get_meta("phase") + _t * float(b.get_meta("speed"))
		var r: float = b.get_meta("radius")
		var pos := centre + Vector3(cos(a) * r, b.get_meta("height") + sin(_t * 0.7 + i) * 0.8, sin(a) * r)
		var vel := pos - b.position
		b.position = pos
		if vel.length() > 0.002:
			b.look_at(pos + vel, Vector3.UP)
		_flap(b, 9.0 + i * 0.3, 0.6)
	for i in butterflies.size():
		var b := butterflies[i]
		b.visible = day
		if not day:
			continue
		var ph: float = b.get_meta("phase")
		var home: Vector3 = b.get_meta("home")
		var tt := _t * 0.45 + ph
		var pos := home + Vector3(sin(tt * 1.3) * 2.2 + sin(tt * 3.1) * 0.4, 0.4 + sin(tt * 2.3) * 0.35, cos(tt * 0.9) * 2.2)
		var vel := pos - b.position
		b.position = pos
		if vel.length() > 0.002:
			b.look_at(pos + vel, Vector3.UP)
		_flap(b, 22.0, 1.0)
	_update_rabbits(delta)
	var c := VoxelWorld.POND_CENTER
	for d in ducks:
		var a: float = d.get_meta("phase") + _t * 0.08
		var k: float = d.get_meta("ring")
		var pos := Vector3(c.x + cos(a) * VoxelWorld.POND_RADII.x * k * 0.85, Nature.WATER_Y + sin(_t * 2.0 + a) * 0.02, c.z + sin(a) * VoxelWorld.POND_RADII.z * k * 0.85)
		var vel := pos - d.position
		d.position = pos
		if Vector2(vel.x, vel.z).length() > 0.002:
			d.look_at(pos + Vector3(vel.x, 0, vel.z), Vector3.UP)
	for p in _fireflies:
		p.emitting = daylight < 0.35


func _flap(b: Node3D, speed: float, amp: float) -> void:
	var s := sin(_t * speed + b.get_instance_id() % 100)
	for w in b.get_meta("wings"):
		var wing: Node3D = w
		wing.rotation.z = s * amp * float(wing.get_meta("side"))


func is_any_rabbit_fleeing() -> bool:
	for r in rabbits:
		if r.fleeing:
			return true
	return false


func _update_rabbits(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var player := cam.global_position if cam else Vector3(0, 1000, 0)
	for r in rabbits:
		var n: Node3D = r.node
		var away := n.position - player
		away.y = 0.0
		var scared := away.length() < FLEE_RANGE and absf(player.y - n.position.y) < 4.0
		if r.t < 1.0:
			# Mid-hop: slide along the arc.
			r.t = minf(r.t + delta / (0.28 if r.fleeing else 0.4), 1.0)
			var p: Vector3 = (r.from as Vector3).lerp(r.to, r.t)
			p.y += sin(r.t * PI) * (0.45 if r.fleeing else 0.3)
			n.position = p
			continue
		r.wait -= delta
		if scared:
			r.wait = 0.0
		if r.wait > 0.0:
			# Idle: a little nose twitch.
			n.rotation.x = sin(_t * 12.0 + n.get_instance_id()) * 0.03
			continue
		r.fleeing = scared
		var dir: Vector3
		if scared:
			dir = away.normalized().rotated(Vector3.UP, _rng.randf_range(-0.6, 0.6))
		else:
			dir = Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU)
		var step := _rng.randf_range(1.6, 2.4) if scared else _rng.randf_range(0.6, 1.4)
		var target: Vector3 = n.position + dir * step
		if not _rabbit_ok(target):
			target = n.position - dir * step * 0.5
			if not _rabbit_ok(target):
				r.wait = 0.5
				continue
		var gy := world.ground_y(target.x, target.z)
		if gy < n.position.y - 1.5:
			r.wait = 0.4               # too steep a drop: think again
			continue
		target.y = gy
		r.from = n.position
		r.to = target
		r.t = 0.0
		r.wait = 0.05 if scared else _rng.randf_range(0.6, 3.5)
		n.rotation = Vector3(0, atan2(-dir.x, -dir.z), 0)
