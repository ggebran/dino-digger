## Day/night cycle at camp, fog and darker tones underground, and the
## ambient soundscape (wind + birds by day, crickets at night, rumble and
## water drips in the tunnels).
## It drives the WorldEnvironment and sun that main.gd creates (found by
## type among the main node's children), so main.gd needs no changes.
## Example: time_of_day 0.5 is noon, 0.0 midnight; a full day lasts
## DAY_LENGTH seconds (10 minutes), starting at 07:30.
## "Underground" fades in over the first ~8 m below the surface, by camera
## height: at 2 m deep you get a light haze, at 8 m+ full cave fog.
class_name Atmosphere
extends Node

const DAY_LENGTH := 600.0
const START_TIME := 0.3125          # 07:30

var time_of_day := START_TIME
var day := 1
var daylight := 1.0                 # 0 night .. 1 full day
var underground := 0.0              # 0 surface .. 1 deep

var _env: Environment
var _sky: ProceduralSkyMaterial
var _sun: DirectionalLight3D
var _wind: AudioStreamPlayer
var _cave: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()
var _bird_t := 3.0
var _cricket_t := 2.0
var _drip_t := 2.0
var _flicker_t := 0.0

# Palettes: [night, dusk, day]
const SKY_TOP := [Color(0.02, 0.03, 0.09), Color(0.25, 0.3, 0.55), Color(0.35, 0.55, 0.85)]
const SKY_HORIZON := [Color(0.06, 0.08, 0.16), Color(0.95, 0.58, 0.35), Color(0.75, 0.82, 0.9)]
const GROUND_HORIZON := [Color(0.05, 0.06, 0.08), Color(0.5, 0.38, 0.3), Color(0.6, 0.6, 0.55)]
const SUN_COLOR := [Color(0.55, 0.65, 1.0), Color(1.0, 0.62, 0.38), Color(1.0, 0.97, 0.9)]
const CAVE_FOG := Color(0.13, 0.1, 0.08)
const CAVE_AMBIENT := Color(0.55, 0.45, 0.36)


func setup(main: Node) -> void:
	_rng.randomize()
	for c in main.get_children():
		if c is WorldEnvironment:
			_env = c.environment
		elif c is DirectionalLight3D and _sun == null:
			_sun = c
	if _env:
		_env.fog_enabled = true
		_env.fog_sky_affect = 0.25
		_env.adjustment_enabled = true
		if _env.sky:
			_sky = _env.sky.sky_material as ProceduralSkyMaterial
	_wind = _loop_player("wind_loop", "Wind")
	_cave = _loop_player("cave_loop", "CaveRumble")
	_apply(0.0)


func _loop_player(stream_name: String, n: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = n
	p.stream = Sfx.stream(stream_name)
	p.bus = GameSettings.AMBIENCE_BUS
	p.volume_db = -80.0
	p.autoplay = true
	add_child(p)
	return p


func clock_text() -> String:
	var mins := int(time_of_day * 24.0 * 60.0)
	return "Day %d · %02d:%02d" % [day, mins / 60, mins % 60]


func is_night() -> bool:
	return daylight < 0.3


func _process(delta: float) -> void:
	time_of_day += delta / DAY_LENGTH
	if time_of_day >= 1.0:
		time_of_day -= 1.0
		day += 1
	_apply(delta)


## Three-way blend for the palettes: night -> dusk -> day.
func _tone(p: Array, e: float) -> Color:
	if e < 0.0:
		return p[1].lerp(p[0], clampf(-e / 0.25, 0.0, 1.0))
	return p[1].lerp(p[2], clampf(e / 0.35, 0.0, 1.0))


func _apply(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var cam_y := cam.global_position.y if cam else 1.0
	var target_u := clampf((-cam_y - 0.5) / 8.0, 0.0, 1.0)
	underground = target_u if delta == 0.0 else lerpf(underground, target_u, clampf(delta * 3.0, 0.0, 1.0))
	var u := underground
	var e := sin((time_of_day - 0.25) * TAU)       # sun elevation, -1..1
	daylight = smoothstep(-0.12, 0.25, e)

	if _sun:
		var elev := rad_to_deg(asin(absf(e)))
		_sun.rotation_degrees = Vector3(-maxf(elev, 10.0), 35.0 + time_of_day * 360.0, 0.0)
		_sun.light_color = _tone(SUN_COLOR, e)
		_sun.light_energy = lerpf(0.15, 1.0, daylight) * (1.0 - 0.85 * u)
		_sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY if e > -0.05 else DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	if _sky:
		_sky.sky_top_color = _tone(SKY_TOP, e)
		_sky.sky_horizon_color = _tone(SKY_HORIZON, e)
		_sky.ground_horizon_color = _tone(GROUND_HORIZON, e)
		_sky.ground_bottom_color = _tone(GROUND_HORIZON, e).darkened(0.4)
	if _env:
		var amb := Color(0.25, 0.3, 0.45).lerp(Color(0.55, 0.6, 0.7), daylight)
		_env.ambient_light_color = amb.lerp(CAVE_AMBIENT, u)
		_env.ambient_light_energy = lerpf(lerpf(0.16, 0.35, daylight), 0.14, u)
		_env.fog_light_color = _tone(SKY_HORIZON, e).lerp(CAVE_FOG, u)
		_env.fog_density = lerpf(0.0025, 0.045, u)
		_env.fog_sky_affect = lerpf(0.25, 1.0, u)
		_env.adjustment_brightness = lerpf(1.0, 0.92, u)
		_env.adjustment_saturation = lerpf(1.0, 0.82, u)

	# Camp lamps glow brighter as the sun goes down; the campfire flickers.
	_flicker_t += delta
	var lamp_k := lerpf(1.6, 0.35, daylight)
	for l in get_tree().get_nodes_in_group("camp_lights"):
		var base: float = l.get_meta("base_energy", 1.0)
		var f := 1.0
		if l.has_meta("flicker"):
			f = 0.85 + 0.15 * sin(_flicker_t * 13.0) * sin(_flicker_t * 7.3 + 1.0)
		l.light_energy = base * lamp_k * f

	_update_sound(delta, u)


func _update_sound(delta: float, u: float) -> void:
	if _wind == null:
		return
	var surface := 1.0 - u
	_wind.volume_db = linear_to_db(maxf(surface * lerpf(0.45, 0.3, daylight), 0.0001)) - 6.0
	_cave.volume_db = linear_to_db(maxf(u * 0.8, 0.0001)) - 2.0
	if delta == 0.0:
		return
	if surface > 0.7 and daylight > 0.5:
		_bird_t -= delta
		if _bird_t <= 0.0:
			_bird_t = _rng.randf_range(3.0, 9.0)
			Sfx.play_ambient("bird", _rng.randf_range(0.85, 1.25), -14.0)
	if surface > 0.7 and daylight < 0.3:
		_cricket_t -= delta
		if _cricket_t <= 0.0:
			_cricket_t = _rng.randf_range(0.8, 2.5)
			Sfx.play_ambient("cricket", _rng.randf_range(0.95, 1.05), -16.0)
	if u > 0.5:
		_drip_t -= delta
		if _drip_t <= 0.0:
			_drip_t = _rng.randf_range(1.5, 6.0)
			Sfx.play_ambient("drip", _rng.randf_range(0.7, 1.3), -12.0)
