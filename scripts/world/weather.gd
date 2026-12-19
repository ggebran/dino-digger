## Sky and air: drifting low-poly clouds, wind with gusts (trees and grass
## sway harder, leaves blow past, the windsock swings round), pollen motes in
## the sunlight and smoke from the campfire. Clouds take the light of the
## time of day from the Atmosphere.
##
## Example of a gust: every 15-40 s the wind ramps from 1.0 to ~2.4 over two
## seconds, holds, and eases back; Nature.set_wind() pushes that value into
## the shared foliage shader, so every tree in the map reacts at once.
class_name Weather
extends Node3D

const CLOUD_COUNT := 16
const CLOUD_SPAN := 230.0
const CAMPFIRE := Vector3(-19.5, -0.5, 40.5)
const WINDSOCK := Vector3(-26.0, -0.5, 36.2)

var wind := 1.0
var wind_dir := Vector3(1, 0, 0.35).normalized()
var gusting := false

var _atmo: Atmosphere
var _nature: Nature
var _clouds: Array[Node3D] = []
var _cloud_mat: StandardMaterial3D
var _motes: CPUParticles3D
var _leaves: CPUParticles3D
var _smoke: CPUParticles3D
var _sock: Node3D
var _rng := RandomNumberGenerator.new()
var _gust_t := 12.0
var _gust_phase := 0.0             # seconds into the current gust (<0 = none)


func setup(atmo: Atmosphere, nature: Nature) -> void:
	_atmo = atmo
	_nature = nature
	_rng.seed = 5150
	_gust_phase = -1.0
	_build_clouds()
	_motes = _particles(140, 7.0, Color(1.0, 0.95, 0.7, 0.8), 0.05, true)
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_motes.emission_box_extents = Vector3(18, 4, 18)
	_motes.gravity = Vector3(0, 0.02, 0)
	_motes.initial_velocity_min = 0.05
	_motes.initial_velocity_max = 0.25
	_motes.spread = 180.0
	_leaves = _particles(40, 4.0, Color(0.75, 0.55, 0.2), 0.12, false)
	_leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_leaves.emission_box_extents = Vector3(10, 3, 10)
	_leaves.gravity = Vector3(0, -0.6, 0)
	_leaves.initial_velocity_min = 3.0
	_leaves.initial_velocity_max = 5.0
	_leaves.angular_velocity_min = -200.0
	_leaves.angular_velocity_max = 200.0
	_leaves.color_initial_ramp = _ramp([Color(0.8, 0.55, 0.2), Color(0.45, 0.6, 0.25), Color(0.7, 0.35, 0.15)])
	_leaves.emitting = false
	_smoke = _particles(30, 5.0, Color(0.55, 0.53, 0.5, 0.45), 0.5, true)
	_smoke.position = CAMPFIRE + Vector3(0, 1.0, 0)
	_smoke.direction = Vector3(0, 1, 0)
	_smoke.spread = 12.0
	_smoke.gravity = Vector3(0, 0.15, 0)
	_smoke.initial_velocity_min = 0.6
	_smoke.initial_velocity_max = 1.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(1, 2.4))
	_smoke.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.6, 0.58, 0.55, 0.5))
	fade.set_color(1, Color(0.7, 0.7, 0.7, 0.0))
	_smoke.color_ramp = fade
	_build_windsock()


func _ramp(cols: Array) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, cols[0])
	g.set_color(1, cols[cols.size() - 1])
	for i in range(1, cols.size() - 1):
		g.add_point(float(i) / (cols.size() - 1), cols[i])
	return g


func _particles(amount: int, life: float, col: Color, size: float, emitting: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = Color(1, 1, 1, col.a)
	q.material = m
	p.mesh = q
	p.color = col
	p.emitting = emitting
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


# ---------------------------------------------------------------- clouds

func _build_clouds() -> void:
	_cloud_mat = StandardMaterial3D.new()
	_cloud_mat.albedo_color = Color.WHITE
	_cloud_mat.roughness = 1.0
	_cloud_mat.emission_enabled = true
	_cloud_mat.emission = Color(0.5, 0.5, 0.55)
	var puff := SphereMesh.new()
	puff.radius = 1.0
	puff.height = 2.0
	puff.radial_segments = 8
	puff.rings = 4
	for i in CLOUD_COUNT:
		var c := Node3D.new()
		c.position = Vector3(_rng.randf_range(-CLOUD_SPAN, CLOUD_SPAN), _rng.randf_range(55, 80), _rng.randf_range(-CLOUD_SPAN, CLOUD_SPAN))
		var size := _rng.randf_range(6.0, 13.0)
		for j in _rng.randi_range(3, 6):
			var mi := MeshInstance3D.new()
			mi.mesh = puff
			mi.material_override = _cloud_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var r := size * _rng.randf_range(0.5, 0.9)
			mi.scale = Vector3(r, r * 0.55, r * 0.8)
			mi.position = Vector3(_rng.randf_range(-1.2, 1.2) * size, _rng.randf_range(-0.1, 0.3) * size, _rng.randf_range(-0.5, 0.5) * size)
			c.add_child(mi)
		add_child(c)
		_clouds.append(c)


# ---------------------------------------------------------------- windsock

func _build_windsock() -> void:
	var n := Node3D.new()
	n.name = "Windsock"
	n.position = WINDSOCK
	add_child(n)
	LowPoly.box(n, Vector3(0.12, 4.0, 0.12), LowPoly.mat(Color(0.6, 0.6, 0.62), 0.4), Vector3(0, 2.0, 0))
	LowPoly.solid_cyl(n, 0.1, 4.0, Vector3(0, 2.0, 0))
	if _nature and _nature.world:
		_nature.world.protect_circle("Windsock", Vector2(WINDSOCK.x, WINDSOCK.z), 0.7)
	_sock = Node3D.new()
	_sock.position = Vector3(0, 3.85, 0)
	n.add_child(_sock)
	for i in 4:
		var col := Color(0.95, 0.45, 0.1) if i % 2 == 0 else Color(0.95, 0.95, 0.9)
		var r0 := 0.24 - i * 0.035
		LowPoly.cyl(_sock, r0 - 0.035, r0, 0.32, LowPoly.mat(col), Vector3(0.18 + i * 0.32, 0, 0), 8, Vector3(0, 0, 90))


# ---------------------------------------------------------------- per frame

func _process(delta: float) -> void:
	_update_wind(delta)
	var daylight := _atmo.daylight if _atmo else 1.0
	var under := _atmo.underground if _atmo else 0.0
	# Clouds drift with the wind and wrap around; tinted by the time of day.
	var drift := wind_dir * (1.2 + wind * 0.8) * delta
	for c in _clouds:
		c.position += drift
		if c.position.x > CLOUD_SPAN:
			c.position.x -= CLOUD_SPAN * 2.0
		if c.position.z > CLOUD_SPAN:
			c.position.z -= CLOUD_SPAN * 2.0
	var day_col := Color(1, 1, 1)
	var dusk_col := Color(1.0, 0.7, 0.55)
	var night_col := Color(0.12, 0.13, 0.2)
	var tint := dusk_col.lerp(day_col, smoothstep(0.4, 0.9, daylight))
	_cloud_mat.albedo_color = night_col.lerp(tint, daylight)
	_cloud_mat.emission = Color(0.03, 0.03, 0.05).lerp(Color(0.45, 0.45, 0.5), daylight)
	# Pollen and gust leaves follow the camera on the surface.
	var cam := get_viewport().get_camera_3d()
	if cam:
		var at := cam.global_position
		_motes.global_position = at + Vector3(0, 1.0, 0)
		_leaves.global_position = at - wind_dir * 8.0 + Vector3(0, 1.5, 0)
	_motes.emitting = under < 0.3 and daylight > 0.35
	_leaves.direction = wind_dir + Vector3(0, 0.15, 0)
	_leaves.emitting = gusting and under < 0.3
	# Smoke leans with the wind.
	_smoke.gravity = Vector3(0, 0.15, 0) + wind_dir * 0.25 * wind
	if _sock:
		var want := atan2(-wind_dir.z, wind_dir.x)
		_sock.rotation.y = lerp_angle(_sock.rotation.y, want + sin(Time.get_ticks_msec() * 0.003) * 0.15 * wind, clampf(delta * 2.0, 0.0, 1.0))
		_sock.rotation.z = lerpf(_sock.rotation.z, -0.9 + minf(wind, 2.5) * 0.36, clampf(delta * 2.0, 0.0, 1.0))


func _update_wind(delta: float) -> void:
	if _gust_phase < 0.0:
		_gust_t -= delta
		if _gust_t <= 0.0:
			_gust_phase = 0.0
			wind_dir = wind_dir.rotated(Vector3.UP, _rng.randf_range(-0.5, 0.5))
	else:
		_gust_phase += delta
		if _gust_phase > 7.0:
			_gust_phase = -1.0
			_gust_t = _rng.randf_range(15.0, 40.0)
	var target := 1.0
	if _gust_phase >= 0.0:
		# Up over 2 s, hold 3 s, down over 2 s.
		target = 1.0 + 1.4 * clampf(minf(_gust_phase / 2.0, (7.0 - _gust_phase) / 2.0), 0.0, 1.0)
	wind = move_toward(wind, target, delta * 1.5)
	gusting = wind > 1.6
	if _nature:
		_nature.set_wind(wind)


## Starts a gust now (used by tests and handy for debugging).
func gust() -> void:
	_gust_phase = 0.0
