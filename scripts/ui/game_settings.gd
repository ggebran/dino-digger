## Player settings: mouse sensitivity, volumes and field of view.
## Stored in user://settings.cfg (separate from the save game) and applied
## live. Example: GameSettings.set_value("fov", 90.0) widens the camera at
## once and is remembered next launch.
class_name GameSettings
extends RefCounted

const PATH := "user://settings.cfg"
const AMBIENCE_BUS := "Ambience"
const DEFAULTS := {
	"mouse_sensitivity": 1.0,   # multiplier on the base look speed
	"master_volume": 0.8,       # 0..1 linear
	"ambience_volume": 0.7,     # 0..1 linear
	"fov": 75.0,                # degrees
}
const BASE_MOUSE_SENS := 0.0025   # radians per pixel at 1.0x (matches PlayerController)

static var values: Dictionary = DEFAULTS.duplicate()
static var camera: Camera3D        # set by the HUD so FOV applies live


static func load_settings() -> void:
	values = DEFAULTS.duplicate()
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		for k in DEFAULTS:
			values[k] = float(cf.get_value("settings", k, DEFAULTS[k]))
	apply()


static func save_settings() -> void:
	var cf := ConfigFile.new()
	for k in values:
		cf.set_value("settings", k, values[k])
	cf.save(PATH)


static func get_value(key: String) -> float:
	return float(values.get(key, DEFAULTS.get(key, 0.0)))


static func set_value(key: String, v: float) -> void:
	values[key] = v
	apply()


static func ensure_buses() -> void:
	if AudioServer.get_bus_index(AMBIENCE_BUS) == -1:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, AMBIENCE_BUS)
		AudioServer.set_bus_send(i, "Master")


static func apply() -> void:
	ensure_buses()
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(get_value("master_volume"), 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(AMBIENCE_BUS),
		linear_to_db(maxf(get_value("ambience_volume"), 0.0001)))
	if is_instance_valid(camera):
		camera.fov = get_value("fov")


static func look_speed() -> float:
	return BASE_MOUSE_SENS * get_value("mouse_sensitivity")
