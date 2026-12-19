## A simple low-poly camp character. Stands at its post, turns to face the
## player when they come close, greets them, and shows short lines of
## dialogue in a parchment speech bubble. Pressing [E] on it talks (the
## NpcDirector picks the line). Example: CampNpc.create(spec) where spec is
## one entry of NpcDirector.ROSTER.
class_name CampNpc
extends StaticBody3D

const FACE_RANGE := 9.0       # turns toward the player inside this distance
const GREET_RANGE := 4.5      # says hello when the player walks up
const TAG_RANGE := 6.0        # shows the name tag + "[E] Talk"

var id := ""
var display_name := ""
var role := ""
var greetings: Array = []
var home_yaw := 0.0

var _model: Node3D
var _head: Node3D
var _arm_r: Node3D
var _arm_l: Node3D
var _bubble: Node3D
var _bubble_bg: MeshInstance3D
var _bubble_text: Label3D
var _tag: Label3D
var _say_left := 0.0
var _greeted := false
var _greet_cd := 0.0
var _t := 0.0
var last_line := ""


static func create(spec: Dictionary) -> CampNpc:
	var n := CampNpc.new()
	n.id = spec.id
	n.name = "Npc_" + String(spec.id)
	n.display_name = spec.name
	n.role = spec.role
	n.greetings = spec.greetings
	n.home_yaw = spec.get("yaw", 0.0)
	n.rotation.y = n.home_yaw
	n.set_meta("station", "npc:" + String(spec.id))
	n._build(spec)
	return n


# ---------------------------------------------------------------- model

func _build(spec: Dictionary) -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position = Vector3(0, 0.9, 0)
	add_child(cs)

	_model = Node3D.new()
	add_child(_model)
	var skin := LowPoly.mat(spec.get("skin", Color(0.85, 0.66, 0.5)))
	var shirt := LowPoly.mat(spec.shirt)
	var pants := LowPoly.mat(spec.pants)
	var boots := LowPoly.mat(Color(0.22, 0.15, 0.1))
	var dark := LowPoly.mat(Color(0.1, 0.08, 0.07))
	for x in [-0.11, 0.11]:
		LowPoly.box(_model, Vector3(0.17, 0.78, 0.2), pants, Vector3(x, 0.47, 0))
		LowPoly.box(_model, Vector3(0.19, 0.12, 0.28), boots, Vector3(x, 0.06, -0.03))
	LowPoly.box(_model, Vector3(0.48, 0.62, 0.28), shirt, Vector3(0, 1.16, 0))
	LowPoly.box(_model, Vector3(0.5, 0.08, 0.3), LowPoly.mat(Color(0.3, 0.2, 0.1)), Vector3(0, 0.88, 0))   # belt
	_arm_r = _arm(Vector3(0.31, 1.42, 0), shirt, skin)
	_arm_l = _arm(Vector3(-0.31, 1.42, 0), shirt, skin)
	_head = Node3D.new()
	_head.position = Vector3(0, 1.52, 0)
	_model.add_child(_head)
	LowPoly.box(_head, Vector3(0.12, 0.08, 0.12), skin, Vector3(0, 0.02, 0))
	LowPoly.box(_head, Vector3(0.3, 0.32, 0.3), skin, Vector3(0, 0.2, 0))
	for x in [-0.07, 0.07]:
		LowPoly.box(_head, Vector3(0.05, 0.05, 0.02), dark, Vector3(x, 0.24, -0.155))
	LowPoly.box(_head, Vector3(0.05, 0.07, 0.05), LowPoly.mat(Color(0.8, 0.58, 0.44)), Vector3(0, 0.18, -0.17))
	LowPoly.box(_head, Vector3(0.1, 0.02, 0.02), LowPoly.mat(Color(0.45, 0.2, 0.15)), Vector3(0, 0.1, -0.155))
	match String(spec.get("outfit", "")):
		"curator":
			# Field vest, round glasses, pith helmet.
			LowPoly.box(_model, Vector3(0.5, 0.5, 0.3), LowPoly.mat(Color(0.55, 0.5, 0.35)), Vector3(0, 1.2, 0))
			LowPoly.box(_model, Vector3(0.12, 0.5, 0.02), shirt, Vector3(0, 1.2, -0.155))
			LowPoly.box(_head, Vector3(0.24, 0.03, 0.02), dark, Vector3(0, 0.24, -0.165))
			LowPoly.box(_head, Vector3(0.32, 0.12, 0.32), LowPoly.mat(Color(0.4, 0.3, 0.2)), Vector3(0, 0.3, 0.02))  # hair
			var helmet := LowPoly.sphere(_head, 0.2, LowPoly.mat(Color(0.88, 0.82, 0.62)), Vector3(0, 0.4, 0), 10)
			helmet.scale = Vector3(1, 0.7, 1.05)
			LowPoly.cyl(_head, 0.28, 0.28, 0.03, LowPoly.mat(Color(0.84, 0.77, 0.56)), Vector3(0, 0.37, 0), 12)
		"shopkeeper":
			# Apron, headscarf, a pencil behind the ear.
			LowPoly.box(_model, Vector3(0.42, 0.75, 0.02), LowPoly.mat(Color(0.93, 0.88, 0.75)), Vector3(0, 1.0, -0.15))
			LowPoly.box(_head, Vector3(0.33, 0.14, 0.33), LowPoly.mat(Color(0.75, 0.2, 0.15)), Vector3(0, 0.38, 0.01))
			LowPoly.box(_head, Vector3(0.32, 0.25, 0.06), LowPoly.mat(Color(0.18, 0.1, 0.06)), Vector3(0, 0.2, 0.16))
			LowPoly.box(_head, Vector3(0.02, 0.02, 0.18), LowPoly.mat(Color(0.95, 0.8, 0.2)), Vector3(0.16, 0.26, 0))
		"mechanic":
			# Overalls with straps, cap with visor, goggles.
			LowPoly.box(_model, Vector3(0.5, 0.36, 0.3), pants, Vector3(0, 1.0, 0))
			for x in [-0.12, 0.12]:
				LowPoly.box(_model, Vector3(0.06, 0.32, 0.02), pants, Vector3(x, 1.3, -0.15))
			LowPoly.box(_head, Vector3(0.32, 0.1, 0.32), LowPoly.mat(Color(0.2, 0.35, 0.55)), Vector3(0, 0.39, 0))
			LowPoly.box(_head, Vector3(0.3, 0.03, 0.14), LowPoly.mat(Color(0.2, 0.35, 0.55)), Vector3(0, 0.35, -0.2))
			LowPoly.box(_head, Vector3(0.32, 0.06, 0.02), LowPoly.mat(Color(0.25, 0.2, 0.15)), Vector3(0, 0.3, -0.16))
			for x in [-0.07, 0.07]:
				LowPoly.cyl(_head, 0.05, 0.05, 0.03, LowPoly.mat(Color(0.6, 0.85, 0.9), 0.2), Vector3(x, 0.3, -0.17), 8, Vector3(90, 0, 0))
			LowPoly.box(_head, Vector3(0.2, 0.06, 0.02), LowPoly.mat(Color(0.3, 0.2, 0.12)), Vector3(0, 0.08, -0.16))  # beard
	_build_labels()


func _arm(pos: Vector3, sleeve: Material, skin: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	_model.add_child(pivot)
	LowPoly.box(pivot, Vector3(0.13, 0.42, 0.15), sleeve, Vector3(0, -0.2, 0))
	LowPoly.box(pivot, Vector3(0.11, 0.16, 0.12), skin, Vector3(0, -0.48, 0))
	return pivot


func _build_labels() -> void:
	_tag = Label3D.new()
	_tag.text = "%s\n%s  ·  [E] Talk" % [display_name, role]
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.font_size = 40
	_tag.pixel_size = 0.004
	_tag.outline_size = 10
	_tag.modulate = Color(1, 0.95, 0.8)
	_tag.outline_modulate = Color(0.2, 0.1, 0.03)
	_tag.position = Vector3(0, 2.25, 0)
	_tag.visible = false
	add_child(_tag)

	_bubble = Node3D.new()
	_bubble.position = Vector3(0, 2.75, 0)
	_bubble.visible = false
	add_child(_bubble)
	_bubble_bg = MeshInstance3D.new()
	_bubble_bg.mesh = QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.96, 0.91, 0.78, 0.95)
	m.render_priority = 1
	_bubble_bg.material_override = m
	_bubble_bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bubble.add_child(_bubble_bg)
	_bubble_text = Label3D.new()
	_bubble_text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble_text.font_size = 40
	_bubble_text.pixel_size = 0.0045
	_bubble_text.outline_size = 0
	_bubble_text.modulate = Color(0.2, 0.13, 0.07)
	_bubble_text.render_priority = 2
	_bubble_text.width = 600
	_bubble_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble.add_child(_bubble_text)


# ---------------------------------------------------------------- talking

## Shows a line in the speech bubble for a few seconds (longer lines stay up
## longer) and plays a murmur. Example: say("Another raptor bone!").
func say(text: String, seconds := 0.0) -> void:
	last_line = text
	_bubble_text.text = text
	var lines := ceili(text.length() / 26.0)
	(_bubble_bg.mesh as QuadMesh).size = Vector2(minf(text.length(), 26.0) * 0.1 + 0.35, lines * 0.22 + 0.2)
	_bubble.visible = true
	_say_left = seconds if seconds > 0.0 else clampf(2.0 + text.length() * 0.06, 3.0, 7.0)
	Sfx.play("talk", randf_range(0.9, 1.15) * (1.25 if id == "shopkeeper" else 1.0), -10.0)


func is_speaking() -> bool:
	return _say_left > 0.0


# ---------------------------------------------------------------- per frame

func _process(delta: float) -> void:
	_t += delta
	_greet_cd = maxf(_greet_cd - delta, 0.0)
	var cam := get_viewport().get_camera_3d()
	var dist := INF
	if cam:
		var to := cam.global_position - global_position
		to.y = 0.0
		dist = to.length()
		var target_yaw := home_yaw
		if dist < FACE_RANGE and dist > 0.1:
			target_yaw = atan2(-to.x, -to.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 4.0, 0.0, 1.0))
	_tag.visible = dist < TAG_RANGE
	if dist < GREET_RANGE and not _greeted and _greet_cd <= 0.0 and not greetings.is_empty():
		_greeted = true
		_greet_cd = 25.0
		say(greetings[randi() % greetings.size()])
	elif dist > FACE_RANGE:
		_greeted = false

	# Idle: breathing and a little sway; gestures while talking.
	_model.scale.y = 1.0 + sin(_t * 2.2) * 0.008
	_head.rotation.x = sin(_t * 0.7) * 0.04
	if _say_left > 0.0:
		_say_left -= delta
		_arm_r.rotation.x = -0.6 + sin(_t * 6.0) * 0.35
		_head.rotation.x += sin(_t * 9.0) * 0.05
		if _say_left <= 0.0:
			_bubble.visible = false
	else:
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, sin(_t * 1.3) * 0.05, delta * 4.0)
	_arm_l.rotation.x = sin(_t * 1.3 + 1.0) * 0.05
