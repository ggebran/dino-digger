## GameData (autoload): all persistent player state and the game's data tables.
## Other scripts read and change state only through this node, and listen to
## `changed` to refresh the HUD.
extends Node

signal changed
signal toast(text: String, color: Color)
signal museum_changed(species_id: String)

# ---------------------------------------------------------------- data tables

## Soil materials stored per voxel (material_id byte).
const MAT_AIR := 0
const MAT_TOPSOIL := 1
const MAT_ROCKY := 2
const MAT_ROCK := 3
const MAT_BEDROCK := 4

const MATERIALS := {
	1: {"name": "Topsoil", "layer": 1, "hardness": 1.0, "color": Color(0.47, 0.33, 0.20)},
	2: {"name": "Rocks & Dirt", "layer": 2, "hardness": 4.0, "color": Color(0.42, 0.38, 0.33)},
	3: {"name": "Solid Rock", "layer": 3, "hardness": 7.0, "color": Color(0.36, 0.36, 0.40)},
	4: {"name": "Bedrock", "layer": 4, "hardness": INF, "color": Color(0.13, 0.12, 0.14)},
}

## Hard gate: solid rock needs a pickaxe OR this much dig strength.
const ROCK_STRENGTH_GATE := 3.5

const SPECIES := [
	{"id": "raptor", "name": "Velociraptor", "rarity": "Common", "value": 40,
		"parts": ["Skull", "Ribcage", "Claws/Forelimbs", "Legs", "Tail"],
		"y_min": -14.0, "y_max": -2.0, "copies": 2},
	{"id": "stego", "name": "Stegosaurus", "rarity": "Uncommon", "value": 70,
		"parts": ["Skull", "Torso/Ribs", "Dorsal Plates", "Legs", "Spiked Tail"],
		"y_min": -24.0, "y_max": -6.0, "copies": 2},
	{"id": "trike", "name": "Triceratops", "rarity": "Rare", "value": 120,
		"parts": ["Horned Skull/Frill", "Ribcage", "Front Legs", "Hind Legs", "Tail"],
		"y_min": -29.0, "y_max": -16.0, "copies": 2},
	{"id": "ptero", "name": "Pterodactyl", "rarity": "Rare", "value": 120,
		"parts": ["Crested Skull", "Torso", "Left Wing", "Right Wing", "Legs/Tail"],
		"y_min": -30.0, "y_max": -18.0, "copies": 2},
	{"id": "trex", "name": "T-Rex", "rarity": "Legendary", "value": 250,
		"parts": ["Massive Jaw/Skull", "Ribcage", "Tiny Arms", "Heavy Legs", "Tail"],
		"y_min": -44.0, "y_max": -28.0, "copies": 1},
]

const GEMS := {
	"quartz": {"name": "Quartz Cluster", "value": 25, "color": Color(0.85, 0.9, 1.0)},
	"amber": {"name": "Amber Chunk", "value": 60, "color": Color(1.0, 0.6, 0.1)},
	"ruby": {"name": "Ruby Cluster", "value": 140, "color": Color(0.9, 0.1, 0.2)},
}
const FRAGMENT_VALUE := 12

## Upgrade definitions. value(level) = base + step * level.
const UPGRADES := {
	"dig_strength": {"name": "Dig Strength", "desc": "Dig faster, push through rocky soil.",
		"max": 6, "cost": 60, "growth": 1.7, "base": 1.0, "step": 0.5},
	"dig_radius": {"name": "Dig Radius", "desc": "Bigger digging brush.",
		"max": 5, "cost": 80, "growth": 1.7, "base": 1.3, "step": 0.3},
	"tank": {"name": "Dirt Tank Capacity", "desc": "Carry more dirt to the sifter.",
		"max": 6, "cost": 50, "growth": 1.6, "base": 30.0, "step": 20.0},
	"backpack": {"name": "Item Backpack Slots", "desc": "Carry more bones and gems.",
		"max": 5, "cost": 70, "growth": 1.7, "base": 6.0, "step": 3.0},
	"jetpack": {"name": "Jetpack / Thruster", "desc": "More fuel time and thrust.",
		"max": 4, "cost": 100, "growth": 1.8, "base": 1.0, "step": 0.8},
	"pickaxe": {"name": "Pickaxe (Tool Tier)", "desc": "Break Solid Rock (Layer 3).",
		"max": 1, "cost": 450, "growth": 1.0, "base": 0.0, "step": 1.0},
	"scanner": {"name": "Scanner / Radar", "desc": "Ping nearby buried items. Level 1 unlocks [Q].",
		"max": 3, "cost": 150, "growth": 2.0, "base": 0.0, "step": 9.0},
}

## Sifting loot tables, per soil layer: [item, weight]. "fossil" picks a part
## from a species that lives in that layer.
const SIFT_TABLES := {
	1: [["", 55], ["fragment", 30], ["gem:quartz", 12], ["fossil", 3]],
	2: [["", 45], ["fragment", 25], ["gem:quartz", 12], ["gem:amber", 12], ["fossil", 6]],
	3: [["", 40], ["fragment", 15], ["gem:amber", 15], ["gem:ruby", 22], ["fossil", 8]],
}
const SIFT_SPECIES := {1: ["raptor", "stego"], 2: ["stego", "trike", "ptero"], 3: ["trex"]}
const DIRT_PER_ROLL := 3.0

# --------------------------------------------------------------------- state

var cash: int = 0
var levels: Dictionary = {}
var dirt: Dictionary = {1: 0.0, 2: 0.0, 3: 0.0}   # layer -> volume
var backpack: Array[String] = []
var museum: Dictionary = {}                        # species id -> Array[bool] (5)
var jet_fuel: float = 1.0                          # seconds of thrust left

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	reset()


func reset() -> void:
	cash = 0
	levels.clear()
	for k in UPGRADES:
		levels[k] = 0
	dirt = {1: 0.0, 2: 0.0, 3: 0.0}
	backpack.clear()
	museum.clear()
	for s in SPECIES:
		museum[s.id] = [false, false, false, false, false]
	jet_fuel = jet_capacity()
	changed.emit()


func notify(text: String, color := Color.WHITE) -> void:
	toast.emit(text, color)

# ---------------------------------------------------------------- upgrades

func upgrade_value(key: String) -> float:
	var u: Dictionary = UPGRADES[key]
	return u.base + u.step * levels[key]


func upgrade_cost(key: String) -> int:
	var u: Dictionary = UPGRADES[key]
	return int(round(u.cost * pow(u.growth, levels[key])))


func is_maxed(key: String) -> bool:
	return levels[key] >= UPGRADES[key].max


func try_buy(key: String) -> bool:
	if is_maxed(key):
		return false
	var c := upgrade_cost(key)
	if cash < c:
		notify("Not enough cash ($%d needed)" % c, Color.ORANGE_RED)
		return false
	cash -= c
	levels[key] += 1
	if key == "jetpack":
		jet_fuel = jet_capacity()
	notify("%s upgraded to level %d" % [UPGRADES[key].name, levels[key]], Color.LIGHT_GREEN)
	Sfx.play("upgrade")
	changed.emit()
	return true


func dig_strength() -> float: return upgrade_value("dig_strength")
func dig_radius() -> float: return upgrade_value("dig_radius")
func tank_capacity() -> float: return upgrade_value("tank")
func backpack_slots() -> int: return int(upgrade_value("backpack"))
func jet_capacity() -> float: return upgrade_value("jetpack")
func jet_thrust() -> float: return 15.0 + 2.5 * levels["jetpack"]
func tool_tier() -> int: return levels["pickaxe"]
func scanner_range() -> float: return upgrade_value("scanner")


func can_break_rock() -> bool:
	return tool_tier() >= 1 or dig_strength() >= ROCK_STRENGTH_GATE

# ---------------------------------------------------------------- dirt tank

func tank_total() -> float:
	return dirt[1] + dirt[2] + dirt[3]


func tank_full() -> bool:
	return tank_total() >= tank_capacity() - 0.001


## Adds dug volume per layer; returns how much actually fit.
func add_dirt(by_layer: Dictionary) -> float:
	var added := 0.0
	for layer in by_layer:
		var room := tank_capacity() - tank_total()
		if room <= 0.0:
			break
		var amount: float = min(by_layer[layer], room)
		dirt[layer] = dirt.get(layer, 0.0) + amount
		added += amount
	if added > 0.0:
		changed.emit()
	return added

# ---------------------------------------------------------------- backpack

func backpack_full() -> bool:
	return backpack.size() >= backpack_slots()


func add_to_backpack(item_id: String) -> bool:
	if backpack_full():
		return false
	backpack.append(item_id)
	changed.emit()
	return true


func species_index(id: String) -> int:
	for i in SPECIES.size():
		if SPECIES[i].id == id:
			return i
	return -1


func species_by_id(id: String) -> Dictionary:
	var i := species_index(id)
	return SPECIES[i] if i >= 0 else {}


## Item ids: "fossil:<species>:<part>", "gem:<kind>", "fragment".
func item_name(item_id: String) -> String:
	var p := item_id.split(":")
	match p[0]:
		"fossil":
			var s := species_by_id(p[1])
			return "%s %s" % [s.name, s.parts[int(p[2])]]
		"gem":
			return GEMS[p[1]].name
		"fragment":
			return "Bone Fragment"
	return item_id


func item_value(item_id: String) -> int:
	var p := item_id.split(":")
	match p[0]:
		"fossil":
			return species_by_id(p[1]).value
		"gem":
			return GEMS[p[1]].value
		"fragment":
			return FRAGMENT_VALUE
	return 0


func item_color(item_id: String) -> Color:
	var p := item_id.split(":")
	match p[0]:
		"fossil":
			return Color(0.93, 0.89, 0.76)
		"gem":
			return GEMS[p[1]].color
	return Color(0.8, 0.75, 0.62)


func is_mounted(species_id: String, part: int) -> bool:
	return museum[species_id][part]

# ---------------------------------------------------------------- selling

## Items that are safe to sell: everything except the first copy of a fossil
## part the museum still needs.
func sellable_indices() -> Array[int]:
	var result: Array[int] = []
	var kept := {}
	for i in backpack.size():
		var id := backpack[i]
		if id.begins_with("fossil:"):
			var p := id.split(":")
			if not is_mounted(p[1], int(p[2])) and not kept.has(id):
				kept[id] = true
				continue
		result.append(i)
	return result


func sell_all() -> int:
	var idx := sellable_indices()
	if idx.is_empty():
		notify("Nothing to sell. Bones the museum needs are kept.", Color.ORANGE)
		return 0
	var total := 0
	idx.reverse()
	for i in idx:
		total += item_value(backpack[i])
		backpack.remove_at(i)
	cash += total
	notify("Sold %d items for $%d" % [idx.size(), total], Color.GOLD)
	Sfx.play("cash")
	changed.emit()
	return total

# ---------------------------------------------------------------- museum

func mount_species(species_id: String) -> int:
	var count := 0
	for i in range(backpack.size() - 1, -1, -1):
		var p := backpack[i].split(":")
		if p[0] == "fossil" and p[1] == species_id and not is_mounted(p[1], int(p[2])):
			museum[species_id][int(p[2])] = true
			backpack.remove_at(i)
			count += 1
	if count > 0:
		Sfx.play("mount")
		museum_changed.emit(species_id)
		var s := species_by_id(species_id)
		if species_complete(species_id):
			notify("%s skeleton complete!" % s.name, Color.GOLD)
		else:
			notify("Mounted %d %s bone(s)" % [count, s.name], Color.LIGHT_GREEN)
		changed.emit()
	return count


func species_complete(species_id: String) -> bool:
	return not museum[species_id].has(false)


func museum_count() -> int:
	var n := 0
	for s in SPECIES:
		if species_complete(s.id):
			n += 1
	return n


func parts_mounted() -> int:
	var n := 0
	for s in SPECIES:
		n += museum[s.id].count(true)
	return n

# ---------------------------------------------------------------- sifting

## Turns the dirt tank into random loot. Kept separate from the sifter
## station so an interactive minigame can call this later.
func sift() -> Array[String]:
	var found: Array[String] = []
	for layer in [1, 2, 3]:
		var vol: float = dirt[layer]
		var rolls := int(vol / DIRT_PER_ROLL)
		if _rng.randf() < fmod(vol, DIRT_PER_ROLL) / DIRT_PER_ROLL:
			rolls += 1
		for r in rolls:
			var item := _roll(layer)
			if item != "":
				found.append(item)
		dirt[layer] = 0.0
	var overflow := 0
	for item in found:
		if not add_to_backpack(item):
			overflow += item_value(item) / 2
	if overflow > 0:
		cash += overflow
		notify("Backpack full: extra finds auto-sold for $%d" % overflow, Color.ORANGE)
	changed.emit()
	return found


func _roll(layer: int) -> String:
	var table: Array = SIFT_TABLES[layer]
	var total := 0
	for e in table:
		total += e[1]
	var pick := _rng.randi_range(1, total)
	for e in table:
		pick -= e[1]
		if pick <= 0:
			if e[0] == "fossil":
				var options: Array = SIFT_SPECIES[layer]
				var sid: String = options[_rng.randi_range(0, options.size() - 1)]
				return "fossil:%s:%d" % [sid, _rng.randi_range(0, 4)]
			return e[0]
	return ""

# ---------------------------------------------------------------- save/load

func to_dict() -> Dictionary:
	return {
		"cash": cash, "levels": levels.duplicate(),
		"dirt": {"1": dirt[1], "2": dirt[2], "3": dirt[3]},
		"backpack": Array(backpack), "museum": museum.duplicate(true),
	}


func from_dict(d: Dictionary) -> void:
	reset()
	cash = int(d.get("cash", 0))
	var lv: Dictionary = d.get("levels", {})
	for k in lv:
		if levels.has(k):
			levels[k] = int(lv[k])
	var dd: Dictionary = d.get("dirt", {})
	for k in dd:
		dirt[int(k)] = float(dd[k])
	for id in d.get("backpack", []):
		backpack.append(String(id))
	var m: Dictionary = d.get("museum", {})
	for sid in m:
		if museum.has(sid):
			for i in 5:
				museum[sid][i] = bool(m[sid][i])
	jet_fuel = jet_capacity()
	for s in SPECIES:
		museum_changed.emit(s.id)
	changed.emit()
