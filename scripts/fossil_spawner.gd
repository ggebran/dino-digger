## Scatters fossil parts, gems and bone fragments through the whole 3D
## volume (X, Y and Z), not only straight down, so players must tunnel
## sideways to find everything. Each species has its own depth band.
## Example: Velociraptor parts land between y = -2 and -14 (Topsoil), T-Rex
## parts between -28 and -44 (deep Rocky soil to the Solid Rock edge).
class_name FossilSpawner
extends Node3D

const XZ_LIMIT := 29.0
const GEM_BANDS := {
	"quartz": [-20.0, -2.0, 18],
	"amber": [-30.0, -12.0, 14],
	"ruby": [-45.0, -29.0, 10],
}
const FRAGMENTS := 30
const STARTER_SKULL_POS := Vector3(0.0, -2.6, 14.55)

var world: VoxelWorld
var items: Array[BuriedItem] = []
var _rng := RandomNumberGenerator.new()


func spawn_all(p_world: VoxelWorld, p_seed: int) -> void:
	world = p_world
	clear()
	_rng.seed = p_seed
	# Starter Velociraptor skull sticking out of the quarry's north wall.
	_spawn("fossil:raptor:0", STARTER_SKULL_POS, -PI * 0.5)
	for s in GameData.SPECIES:
		for part in 5:
			for c in s.copies:
				if s.id == "raptor" and part == 0 and c == 0:
					continue   # the starter skull is the first copy
				_spawn("fossil:%s:%d" % [s.id, part], _random_pos(s.y_min, s.y_max), _rng.randf() * TAU)
	for g in GEM_BANDS:
		var band: Array = GEM_BANDS[g]
		for i in band[2]:
			_spawn("gem:" + g, _random_pos(band[0], band[1]), _rng.randf() * TAU)
	for i in FRAGMENTS:
		_spawn("fragment", _random_pos(-40.0, -2.0), _rng.randf() * TAU)


func clear() -> void:
	for it in items:
		it.queue_free()
	items.clear()


func _random_pos(y_min: float, y_max: float) -> Vector3:
	for attempt in 20:
		var p := Vector3(_rng.randf_range(-XZ_LIMIT, XZ_LIMIT), _rng.randf_range(y_min, y_max),
			_rng.randf_range(-XZ_LIMIT, XZ_LIMIT))
		if world.sample_density(p) > 0.5:   # fully buried, not floating in the quarry
			return p
	return Vector3(0, y_min, 0)


func _spawn(id: String, pos: Vector3, rot_y: float) -> BuriedItem:
	var it := BuriedItem.new()
	it.setup(world, id)
	it.position = pos
	it.rotation.y = rot_y
	add_child(it)
	items.append(it)
	return it


func remove_item(it: BuriedItem) -> void:
	items.erase(it)
	it.queue_free()


## Scanner/Radar: nearest buried item within `range_m`.
## Returns {} if nothing is in range, else {"distance", "direction", "item"}.
func query_scanner(from: Vector3, range_m: float) -> Dictionary:
	var best: BuriedItem = null
	var best_d := range_m
	for it in items:
		var d := from.distance_to(it.global_position)
		if d < best_d:
			best_d = d
			best = it
	if best == null:
		return {}
	return {"distance": best_d, "direction": (best.global_position - from).normalized(), "item": best}


func to_list() -> Array:
	var out := []
	for it in items:
		out.append({"id": it.item_id, "p": [it.position.x, it.position.y, it.position.z], "r": it.rotation.y})
	return out


func from_list(list: Array, p_world: VoxelWorld) -> void:
	world = p_world
	clear()
	for e in list:
		var p: Array = e["p"]
		_spawn(String(e["id"]), Vector3(p[0], p[1], p[2]), float(e["r"]))
