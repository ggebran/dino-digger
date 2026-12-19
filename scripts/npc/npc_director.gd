## Spawns the camp NPCs and decides what they say.
##   Dr. Ada Marsh (curator)  - museum; reacts when a new bone is mounted.
##   Rosa (shopkeeper)        - trading post; reacts to sales.
##   Gus (mechanic)           - workshop; reacts to upgrades.
## Reactions only fire right after the player used that NPC's station, so
## loading a save (which also changes cash and the museum) stays quiet.
## Example: mount a Velociraptor skull and Dr. Marsh says
## "A Velociraptor Skull! 1 of 5. Lovely work."
class_name NpcDirector
extends Node

const REACT_WINDOW := 4.0     # seconds after a station use that a change counts

## Positions are at ground level (y is added by SurfaceHub). Guessed names
## and lines; easy to edit here.
const ROSTER := [
	{"id": "curator", "name": "Dr. Ada Marsh", "role": "Museum Curator", "outfit": "curator",
		"pos": Vector3(23.4, 0, 44.3), "shirt": Color(0.85, 0.82, 0.72), "pants": Color(0.45, 0.38, 0.25),
		"skin": Color(0.78, 0.58, 0.42),
		"greetings": ["Welcome to the museum! Mind the pedestals.", "Found anything old today?",
			"Every bone has a story. Bring me more!"]},
	{"id": "shopkeeper", "name": "Rosa", "role": "Trading Post", "outfit": "shopkeeper",
		"pos": Vector3(-4.5, 0, 45.7), "shirt": Color(0.3, 0.45, 0.35), "pants": Color(0.3, 0.25, 0.2),
		"skin": Color(0.62, 0.43, 0.3),
		"greetings": ["Hola, digger! Got something shiny?", "Gems, fragments, spare bones: I buy it all.",
			"Back again? Let's see that backpack."]},
	{"id": "mechanic", "name": "Gus", "role": "Workshop Mechanic", "outfit": "mechanic",
		"pos": Vector3(5.3, 0, 45.3), "shirt": Color(0.7, 0.6, 0.5), "pants": Color(0.25, 0.35, 0.5),
		"skin": Color(0.9, 0.72, 0.58),
		"greetings": ["Careful with that shovel, it's held together with hope.", "Need more oomph? I can tune that.",
			"Hey there! Tank full of dirt again?"]},
]

var npcs := {}                # id -> CampNpc
var _player: PlayerController
var _last_station := ""
var _station_time := -100.0
var _clock := 0.0
var _cash := 0
var _levels := 0
var _level_map := {}
var _museum := {}
var _museum_events := 0


func build(parent: Node3D, ground_y: float) -> void:
	for spec in ROSTER:
		var n := CampNpc.create(spec)
		n.position = spec.pos + Vector3(0, ground_y, 0)
		parent.add_child(n)
		npcs[spec.id] = n
	GameData.changed.connect(_on_changed)
	GameData.museum_changed.connect(_on_museum_changed)
	_snapshot()


func _process(delta: float) -> void:
	_clock += delta
	if _player == null:
		# The player is created after the camp; hook its station signal once it exists.
		var main := get_parent().get_parent() if get_parent() else null
		if main and main.get("player") is PlayerController:
			_player = main.player
			_player.station_used.connect(_on_station_used)


## Example: _recent("sell", 60) is true for a minute after opening the Sell
## Box, long enough to browse the window before pressing "Sell All".
func _recent(tag_prefix: String, window := REACT_WINDOW) -> bool:
	return _last_station.begins_with(tag_prefix) and _clock - _station_time < window


func _snapshot() -> void:
	_cash = GameData.cash
	_levels = 0
	for k in GameData.levels:
		_levels += int(GameData.levels[k])
	_museum = GameData.museum.duplicate(true)
	_level_map = GameData.levels.duplicate()


# ---------------------------------------------------------------- events

func _on_station_used(tag: String) -> void:
	_last_station = tag
	_station_time = _clock
	if tag.begins_with("npc:"):
		talk(tag.substr(4))


## GameData signals fire inside main's station handler, before our own
## station_used handler runs, so the reaction is decided a moment later
## (call_deferred) once we know which station was used.
func _on_changed() -> void:
	var lv := 0
	var which := ""
	for k in GameData.levels:
		lv += int(GameData.levels[k])
		if int(GameData.levels[k]) > int(_level_map.get(k, 0)):
			which = k
	var gain := GameData.cash - _cash
	var upgraded := lv > _levels
	_cash = GameData.cash
	_levels = lv
	_level_map = GameData.levels.duplicate()
	if gain > 0 or upgraded:
		_react_changed.call_deferred(gain, which if upgraded else "")


func _react_changed(gain: int, upgrade: String) -> void:
	if gain > 0 and _recent("sell", 60.0):
		npcs.shopkeeper.say(_pick(["That's $%d. Pleasure doing business!", "$%d, cash on the counter. Come again!",
			"Ooh, nice haul. $%d for you."]) % gain)
	if upgrade != "" and _recent("workbench", 60.0):
		npcs.mechanic.say(_upgrade_line(upgrade))


func _upgrade_line(key: String) -> String:
	if key == "pickaxe":
		return "One Pickaxe, fresh off the anvil. Solid rock is yours now!"
	if key == "scanner" and GameData.levels["scanner"] == 1:
		return "Scanner's hooked up. Press Q and listen for the ping."
	var nice: String = GameData.UPGRADES[key].name if key != "" else "Gear"
	return _pick(["%s, tightened every bolt. Try it out!", "%s installed! She'll dig like a dream.",
		"%s done. Don't tell anyone I used duct tape."]) % nice


func _on_museum_changed(species_id: String) -> void:
	var before: Array = _museum.get(species_id, [])
	var now: Array = GameData.museum[species_id].duplicate()
	_museum[species_id] = now
	# A load (or new game) refreshes every species at once: that's not a
	# mount, so forget the last station and stay quiet.
	_museum_events += 1
	if _museum_events == 1:
		set_deferred("_museum_events", 0)
	if _museum_events >= GameData.SPECIES.size():
		_last_station = ""
	_react_museum.call_deferred(species_id, before, now)


func _react_museum(species_id: String, before: Array, now: Array) -> void:
	if _recent("museum:") and not before.is_empty():
		var s := GameData.species_by_id(species_id)
		var new_parts: PackedStringArray = []
		for p in 5:
			if now[p] and not before[p]:
				new_parts.append(s.parts[p])
		if new_parts.is_empty():
			return
		if GameData.species_complete(species_id):
			npcs.curator.say("The %s is complete! Magnificent. This is museum history!" % s.name, 6.0)
		elif new_parts.size() == 1:
			npcs.curator.say("A %s %s! %d of 5. Lovely work." % [s.name, new_parts[0], now.count(true)])
		elif new_parts.size() > 1:
			npcs.curator.say("%d %s bones at once! %d of 5 now." % [new_parts.size(), s.name, now.count(true)])


# ---------------------------------------------------------------- talking

## [E] on an NPC: a useful, context-aware line.
func talk(id: String) -> void:
	if not npcs.has(id):
		return
	var n: CampNpc = npcs[id]
	match id:
		"curator":
			n.say(_curator_hint())
		"shopkeeper":
			n.say(_shop_hint())
		"mechanic":
			n.say(_mechanic_hint())


func _curator_hint() -> String:
	for s in GameData.SPECIES:
		for p in 5:
			if not GameData.museum[s.id][p]:
				if GameData.backpack.has("fossil:%s:%d" % [s.id, p]):
					return "Is that a %s %s in your pack? Mount it on its pedestal!" % [s.name, s.parts[p]]
	for s in GameData.SPECIES:
		if not GameData.species_complete(s.id):
			var missing: int = 5 - GameData.museum[s.id].count(true)
			return "We still need %d %s bone%s. Try %d to %d m down." % [missing, s.name,
				"s" if missing > 1 else "", int(-s.y_max), int(-s.y_min)]
	return "All five skeletons! You've made this the finest museum in the valley."


func _shop_hint() -> String:
	var sellable := GameData.sellable_indices().size()
	if sellable > 0:
		return "You've got %d thing%s I can buy. Open the box on the counter!" % [sellable, "s" if sellable > 1 else ""]
	return _pick(["Rubies fetch $140, amber $60, quartz $25. Rubies hide in solid rock.",
		"Spare bones sell well. The ones the museum needs, I won't touch.",
		"Sift your dirt at the shed. Lots of little gems in there."])


func _mechanic_hint() -> String:
	if GameData.tank_full():
		return "Tank's full! Empty it at the sifting shed, then come see me for a bigger one."
	if not GameData.can_break_rock():
		var cost := GameData.upgrade_cost("pickaxe")
		if GameData.cash >= cost:
			return "You can afford the Pickaxe now ($%d). Solid rock won't stop you." % cost
		return "Solid rock at 30 m? You'll want my Pickaxe. $%d." % cost
	if GameData.levels["scanner"] == 0:
		return "A Scanner would point you to buried bones. $%d, press Q to ping." % GameData.upgrade_cost("scanner")
	return _pick(["Jetpack runs on vibes and kerosene. Mostly kerosene.", "Bigger dig radius means fewer swings. Just saying."])


func _pick(options: Array) -> String:
	return options[randi() % options.size()]
