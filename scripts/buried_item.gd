## A fossil part, gem or bone fragment hidden in the terrain.
## It checks how much of it is uncovered: the 8 corners of its bounding box
## are tested against the voxel density, and once at least 60% of them are in
## air (5 of 8 corners) it glows and can be collected with [E].
## Example: a skull half sticking out of a wall has 4/8 = 50% exposed; one more
## dig next to it frees a 5th corner and it lights up.
class_name BuriedItem
extends Node3D

const EXPOSE_THRESHOLD := 0.60
const CHECK_INTERVAL := 0.25

var item_id := ""
var world: VoxelWorld
var exposed_ratio := 0.0
var collectable := false

var _mat: StandardMaterial3D
var _area: Area3D
var _corners: Array[Vector3] = []
var _timer := 0.0


func setup(p_world: VoxelWorld, p_id: String) -> void:
	world = p_world
	item_id = p_id
	_mat = FossilMeshBuilder.bone_material(GameData.item_color(item_id))
	if item_id.begins_with("gem:"):
		_mat.metallic = 0.3
		_mat.roughness = 0.2
	add_child(FossilMeshBuilder.build_item(item_id, _mat))


func _ready() -> void:
	# Bounding box of every mesh, in this node's local space.
	var aabb := AABB()
	var first := true
	for mi in find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var local: Transform3D = global_transform.affine_inverse() * m.global_transform
		var box := local * m.get_aabb()
		aabb = box if first else aabb.merge(box)
		first = false
	aabb = aabb.grow(0.02)
	for i in 8:
		# Pull corners 15% toward the centre so thin parts don't count as
		# exposed just because their box tip pokes out.
		_corners.append(aabb.get_center().lerp(aabb.get_endpoint(i), 0.85))
	_area = Area3D.new()
	_area.collision_layer = 4
	_area.collision_mask = 0
	_area.monitoring = false
	_area.set_meta("buried_item", self)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = aabb.size
	cs.shape = shape
	cs.position = aabb.get_center()
	_area.add_child(cs)
	add_child(_area)
	_timer = randf() * CHECK_INTERVAL
	check_exposure()


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = CHECK_INTERVAL
		check_exposure()


func check_exposure() -> void:
	var air := 0
	for c in _corners:
		if world.sample_density(global_transform * c) <= 0.0:
			air += 1
	exposed_ratio = air / 8.0
	var now := exposed_ratio >= EXPOSE_THRESHOLD
	if now != collectable:
		collectable = now
		_mat.emission_enabled = now
		_mat.emission = Color(1.0, 0.85, 0.4)
		_mat.emission_energy_multiplier = 0.6


func display_name() -> String:
	return GameData.item_name(item_id)
