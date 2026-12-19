## First-person digger: walking, jumping, jetpack, headlamp, digging,
## collecting, station use and the scanner.
##
## Digging: a left click carves once, holding carves again every 0.14 s.
## Every bit of dirt removed goes into the Dirt Tank, and nothing is ever
## thrown away: when the tank is full, digging stops until you sift it.
## Example: with 2 units of room left, a swing that would remove 3 units only
## removes 2, and the tank reads full.
class_name PlayerController
extends CharacterBody3D

signal station_used(tag: String)

const WALK_SPEED := 6.0
const SPRINT_SPEED := 9.0
const JUMP_VELOCITY := 7.0
const GRAVITY := 20.0
const MOUSE_SENS := 0.0025
const REACH := 4.5
const DIG_TICK_RATE := 0.14
const TANK_FULL_MSG := "Dirt Tank full! Sift it at camp ([R] to return)"
const JET_MAX_UP := 7.0
const JET_RECHARGE_TIME := 2.0     # seconds to refill an empty tank on the ground
const SCANNER_COOLDOWN := 1.5

var world: VoxelWorld
var spawner: FossilSpawner
var hub: SurfaceHub
var hud   # HudController
var input_enabled := true

var head: Node3D
var camera: Camera3D
var headlamp: SpotLight3D
var brush: MeshInstance3D
var brush_mat: StandardMaterial3D
var sparks: CPUParticles3D
var shovel: Node3D
var pickaxe: Node3D
var viewmodel: Node3D

var _pressing := false
var _dig_timer := 0.0
var _swing := 0.0
var _scan_cd := 0.0
var _jet_sfx_cd := 0.0
var _warn_cd := 0.0
var _walk_t := 0.0
var jetting := false
var scanner_reading: Dictionary = {}


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(50)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.7
	cs.shape = cap
	add_child(cs)

	head = Node3D.new()
	head.position = Vector3(0, 0.65, 0)
	add_child(head)
	camera = Camera3D.new()
	camera.fov = 75
	camera.near = 0.05
	camera.current = true
	head.add_child(camera)

	headlamp = SpotLight3D.new()
	headlamp.spot_range = 22
	headlamp.spot_angle = 32
	headlamp.light_energy = 1.6
	headlamp.light_color = Color(1.0, 0.95, 0.85)
	headlamp.shadow_enabled = false   # flat-shaded voxels show shadow acne with it on
	headlamp.position = Vector3(0.15, -0.1, 0)
	camera.add_child(headlamp)

	brush = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 16
	sm.rings = 8
	brush.mesh = sm
	brush_mat = StandardMaterial3D.new()
	brush_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	brush_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	brush_mat.albedo_color = Color(1, 1, 1, 0.12)
	brush_mat.no_depth_test = false
	brush.material_override = brush_mat
	brush.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	brush.top_level = true
	brush.visible = false
	add_child(brush)

	sparks = CPUParticles3D.new()
	sparks.emitting = false
	sparks.one_shot = true
	sparks.amount = 24
	sparks.lifetime = 0.4
	sparks.explosiveness = 0.95
	sparks.direction = Vector3(0, 1, 0)
	sparks.spread = 70
	sparks.initial_velocity_min = 3
	sparks.initial_velocity_max = 6
	sparks.gravity = Vector3(0, -12, 0)
	sparks.scale_amount_min = 0.03
	sparks.scale_amount_max = 0.06
	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3.ONE
	var spark_mat := StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.albedo_color = Color(1, 0.8, 0.3)
	spark_mesh.material = spark_mat
	sparks.mesh = spark_mesh
	sparks.top_level = true
	add_child(sparks)

	_build_viewmodels()
	GameData.changed.connect(_update_tool_model)
	_update_tool_model()


func _build_viewmodels() -> void:
	viewmodel = Node3D.new()
	viewmodel.position = Vector3(0.38, -0.32, -0.55)
	camera.add_child(viewmodel)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.55, 0.38, 0.2)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.6, 0.62, 0.66)
	steel.metallic = 0.6
	steel.roughness = 0.35

	shovel = Node3D.new()
	shovel.rotation_degrees = Vector3(-60, 10, 0)
	_vm_part(shovel, _cyl(0.025, 0.8), wood, Vector3(0, 0, 0))
	_vm_part(shovel, _boxm(Vector3(0.2, 0.26, 0.03)), steel, Vector3(0, 0.5, 0))
	viewmodel.add_child(shovel)

	pickaxe = Node3D.new()
	pickaxe.rotation_degrees = Vector3(-60, 10, 0)
	_vm_part(pickaxe, _cyl(0.025, 0.8), wood, Vector3(0, 0, 0))
	_vm_part(pickaxe, _boxm(Vector3(0.5, 0.06, 0.05)), steel, Vector3(0, 0.38, 0), Vector3(0, 0, 8))
	viewmodel.add_child(pickaxe)


func _cyl(r: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	m.radial_segments = 6
	return m


func _boxm(s: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = s
	return m


func _vm_part(parent: Node3D, m: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _update_tool_model() -> void:
	if shovel == null:
		return
	shovel.visible = GameData.tool_tier() == 0
	pickaxe.visible = GameData.tool_tier() >= 1


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENS)
		head.rotate_x(-event.relative.y * MOUSE_SENS)
		head.rotation.x = clampf(head.rotation.x, deg_to_rad(-89), deg_to_rad(89))
	elif event.is_action_pressed("interact"):
		_interact()
	elif event.is_action_pressed("return_to_surface"):
		return_to_surface()
	elif event.is_action_pressed("headlamp"):
		headlamp.visible = not headlamp.visible
	elif event.is_action_pressed("scanner"):
		_scan()


func return_to_surface() -> void:
	global_transform = hub.spawn_transform()
	head.rotation = Vector3.ZERO
	velocity = Vector3.ZERO
	GameData.notify("Returned to Surface Camp", Color.SKY_BLUE)


# ---------------------------------------------------------------- movement

func _physics_process(delta: float) -> void:
	var on_floor := is_on_floor()
	if not on_floor:
		velocity.y -= GRAVITY * delta

	var dir := Vector3.ZERO
	if input_enabled:
		var in2 := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		dir = (transform.basis * Vector3(in2.x, 0, in2.y)).normalized()
	var speed := SPRINT_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED
	velocity.x = move_toward(velocity.x, dir.x * speed, 60.0 * delta)
	velocity.z = move_toward(velocity.z, dir.z * speed, 60.0 * delta)

	# Jump on the ground; hold Space in the air to thrust.
	jetting = false
	var space := input_enabled and Input.is_action_pressed("jump")
	if on_floor:
		GameData.jet_fuel = minf(GameData.jet_fuel + GameData.jet_capacity() / JET_RECHARGE_TIME * delta, GameData.jet_capacity())
		if input_enabled and Input.is_action_just_pressed("jump"):
			velocity.y = JUMP_VELOCITY
	elif space and GameData.jet_fuel > 0.0 and velocity.y < 3.0:
		jetting = true
		velocity.y = minf(velocity.y + (GameData.jet_thrust() + GRAVITY) * delta, JET_MAX_UP)
		GameData.jet_fuel = maxf(GameData.jet_fuel - delta, 0.0)
		_jet_sfx_cd -= delta
		if _jet_sfx_cd <= 0.0:
			_jet_sfx_cd = 0.1
			Sfx.play("jet", 1.0, -8.0)

	move_and_slide()
	if global_position.y < -60.0:
		return_to_surface()

	if dir != Vector3.ZERO and on_floor:
		_walk_t += delta * speed


# ---------------------------------------------------------------- per frame

func _process(delta: float) -> void:
	_scan_cd = maxf(_scan_cd - delta, 0.0)
	_warn_cd = maxf(_warn_cd - delta, 0.0)
	_update_brush()
	_update_hover()
	_update_digging(delta)
	# Viewmodel: bob while walking, swing on each dig.
	_swing = maxf(_swing - delta * 6.0, 0.0)
	var bob := Vector3(sin(_walk_t * 1.2) * 0.012, absf(cos(_walk_t * 1.2)) * 0.015, 0)
	viewmodel.position = Vector3(0.38, -0.32, -0.55) + bob
	viewmodel.rotation_degrees = Vector3(-sin(_swing * PI) * 50.0, 0, 0)
	if not scanner_reading.is_empty():
		scanner_reading["age"] = scanner_reading.get("age", 0.0) + delta


func _ray(mask: int, areas: bool) -> Dictionary:
	var from := camera.global_position
	var to := from - camera.global_transform.basis.z * REACH
	var q := PhysicsRayQueryParameters3D.create(from, to, mask, [get_rid()])
	q.collide_with_areas = areas
	return get_world_3d().direct_space_state.intersect_ray(q)


func _dig_hit() -> Dictionary:
	var hit := _ray(1, false)
	if hit.is_empty() or not (hit.collider.get_parent() is VoxelChunk):
		return {}
	return hit


func _update_brush() -> void:
	var hit := _dig_hit()
	if hit.is_empty() or not _can_dig():
		brush.visible = false
		return
	brush.visible = true
	var r := GameData.dig_radius()
	brush.global_position = hit.position
	brush.scale = Vector3.ONE * r
	brush_mat.albedo_color = brush_color(hit)


## Brush tint for a dig target. Example: aiming at a camp path gives blue.
func brush_color(hit: Dictionary) -> Color:
	var mat := world.material_at(hit.position - hit.normal * 0.4)
	var hard := mat == GameData.MAT_BEDROCK or (mat == GameData.MAT_ROCK and not GameData.can_break_rock())
	if world.zone_at(hit.position) != "":
		return Color(0.3, 0.6, 1.0, 0.16)    # blue: protected ground
	if hard:
		return Color(1, 0.3, 0.2, 0.14)      # red: can't dig this
	if GameData.tank_full():
		return Color(1, 0.65, 0.1, 0.14)     # orange: tank full
	return Color(1, 1, 1, 0.1)


func _can_dig() -> bool:
	return input_enabled and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _update_digging(delta: float) -> void:
	var held := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if not _can_dig():
		# A click that only grabs the mouse (or closes a window) doesn't dig.
		_pressing = held
		return
	if held and not _pressing:
		_pressing = true
		_dig_timer = DIG_TICK_RATE
		_dig_once()                     # dig right away on the click
	elif held:
		_dig_timer -= delta
		if _dig_timer <= 0.0:
			_dig_timer = DIG_TICK_RATE
			_dig_once()                 # keep digging while held
	else:
		_pressing = false


func _dig_once() -> void:
	var hit := _dig_hit()
	if hit.is_empty():
		return
	var room := GameData.tank_capacity() - GameData.tank_total()
	if room <= 0.001:
		if _warn_cd <= 0.0:
			Sfx.play("error")
		_warn(TANK_FULL_MSG)
		return
	_swing = 1.0
	var r := GameData.dig_radius()
	var ray_dir := -camera.global_transform.basis.z
	var center: Vector3 = hit.position + ray_dir * r * 0.35
	# `room` caps how much solid dirt this swing may remove, so every bit of
	# removed dirt fits in the tank.
	var res := world.dig(center, r, GameData.dig_strength(), GameData.can_break_rock(), room)
	if res.removed > 0.0:
		GameData.add_dirt(res.by_layer)
		Sfx.play("dig", 1.0, -4.0)
		if GameData.tank_full():
			Sfx.play("collect")
			_warn(TANK_FULL_MSG)
	elif res.protected:
		if _warn_cd <= 0.0:
			Sfx.play("error")
		var zone := world.zone_at(hit.position)
		_warn("Protected ground: %s. Dig somewhere else." % (zone if zone != "" else "camp"))
	elif res.blocked:
		sparks.global_position = hit.position
		sparks.restart()
		sparks.emitting = true
		Sfx.play("clink")
		var mat := world.material_at(hit.position - hit.normal * 0.4)
		if mat == GameData.MAT_BEDROCK:
			_warn("Bedrock: this is the edge of the dig site")
		else:
			_warn("Solid Rock! Needs a Pickaxe or Dig Strength %.1f" % GameData.ROCK_STRENGTH_GATE)


func _warn(text: String) -> void:
	if _warn_cd > 0.0:
		return
	_warn_cd = 1.5
	GameData.notify(text, Color.ORANGE)


# ---------------------------------------------------------------- interaction

func _target() -> Dictionary:
	var hit := _ray(1 | 4, true)
	if hit.is_empty():
		return {}
	var c: Object = hit.collider
	if c.has_meta("buried_item"):
		return {"item": c.get_meta("buried_item")}
	if c.has_meta("station"):
		return {"station": c.get_meta("station")}
	return {}


func _update_hover() -> void:
	if hud == null:
		return
	var t := _target()
	var text := ""
	if t.has("item"):
		var it: BuriedItem = t.item
		if it.collectable:
			text = "[E] Collect %s" % it.display_name()
		else:
			text = "Buried %s: %d%% exposed (need 60%%)" % [it.display_name(), int(it.exposed_ratio * 100)]
	elif t.has("station"):
		var tag: String = t.station
		if tag == "sifter":
			text = "[E] Sift Dirt Tank (%.0f units)" % GameData.tank_total()
		elif tag == "sell":
			text = "[E] Open Sell Box"
		elif tag == "workbench":
			text = "[E] Open Upgrade Workbench"
		elif tag.begins_with("museum:"):
			var s := GameData.species_by_id(tag.split(":")[1])
			text = "[E] Mount %s bones" % s.name
	if text == "":
		var hit := _dig_hit()
		if not hit.is_empty() and world.zone_at(hit.position) != "":
			text = "No digging: %s" % world.zone_at(hit.position)
	hud.set_prompt(text)


func _interact() -> void:
	var t := _target()
	if t.has("item"):
		var it: BuriedItem = t.item
		if not it.collectable:
			GameData.notify("Dig more around it first (%d%% exposed)" % int(it.exposed_ratio * 100), Color.ORANGE)
			Sfx.play("error")
		elif GameData.add_to_backpack(it.item_id):
			GameData.notify("Collected %s" % it.display_name(), Color.LIGHT_GREEN)
			Sfx.play("pickup")
			spawner.remove_item(it)
		else:
			GameData.notify("Backpack full! Sell or mount items at camp", Color.ORANGE_RED)
			Sfx.play("error")
	elif t.has("station"):
		station_used.emit(t.station)


func _scan() -> void:
	if GameData.levels["scanner"] <= 0:
		GameData.notify("No scanner yet. Buy one at the Workbench.", Color.ORANGE)
		return
	if _scan_cd > 0.0:
		return
	_scan_cd = SCANNER_COOLDOWN
	var res := spawner.query_scanner(camera.global_position, GameData.scanner_range())
	if res.is_empty():
		scanner_reading = {"strength": 0.0, "text": "Nothing within %dm" % int(GameData.scanner_range()), "age": 0.0}
		Sfx.play("ping", 0.6)
		return
	var strength: float = 1.0 - res.distance / GameData.scanner_range()
	# Direction relative to where the player looks.
	var local: Vector3 = global_transform.basis.inverse() * res.direction
	var horiz := ""
	if absf(local.x) > 0.35:
		horiz = "right" if local.x > 0 else "left"
	var fwd := "ahead" if local.z < -0.35 else ("behind" if local.z > 0.35 else "")
	var vert := "below" if res.direction.y < -0.4 else ("above" if res.direction.y > 0.4 else "")
	var parts: PackedStringArray = []
	for w in [vert, fwd, horiz]:
		if w != "":
			parts.append(w)
	scanner_reading = {"strength": strength, "age": 0.0,
		"text": "Signal %.0fm %s" % [res.distance, " ".join(parts)]}
	Sfx.play("ping", 0.8 + strength * 0.8)
