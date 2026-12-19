## Entry point. Builds the whole game in code: input map, lighting, the voxel
## world, fossils, surface camp, player and HUD. It also routes station
## interactions and handles quick save (F5) / quick load (F9).
extends Node3D

const SAVE_PATH := "user://dino_digger_save.json"
const WORLD_SEED := 1337

var world: VoxelWorld
var spawner: FossilSpawner
var hub: SurfaceHub
var player: PlayerController
var hud: HudController


func _enter_tree() -> void:
	_setup_input()


func _ready() -> void:
	_setup_environment()

	world = VoxelWorld.new()
	world.name = "VoxelWorld"
	add_child(world)
	world.generate(WORLD_SEED)
	world.build_chunks(true)

	spawner = FossilSpawner.new()
	spawner.name = "FossilSpawner"
	add_child(spawner)
	spawner.spawn_all(world, WORLD_SEED)

	hub = SurfaceHub.new()
	hub.name = "SurfaceHub"
	hub.world = world
	add_child(hub)
	hub.build()

	player = PlayerController.new()
	player.name = "Player"
	player.world = world
	player.spawner = spawner
	player.hub = hub
	add_child(player)
	player.global_transform = hub.spawn_transform()
	player.station_used.connect(_on_station)

	hud = HudController.new()
	hud.name = "HUD"
	hud.player = player
	hud.world = world
	add_child(hud)
	player.hud = hud
	hud.show_title()   # title screen; "New Expedition" opens the help window


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("quick_save"):
		save_game()
	elif event.is_action_pressed("quick_load"):
		load_game()


# ---------------------------------------------------------------- stations

func _on_station(tag: String) -> void:
	if tag == "sifter":
		if GameData.tank_total() < 0.5:
			GameData.notify("Dirt Tank is empty. Hold Left Mouse while digging to collect dirt.", Color.ORANGE)
			Sfx.play("error")
			return
		Sfx.play("sifter")
		var found := GameData.sift()
		if found.is_empty():
			GameData.notify("Sifted... nothing but dirt this time.", Color.LIGHT_GRAY)
			return
		var counts := {}
		for id in found:
			counts[id] = counts.get(id, 0) + 1
		var parts: PackedStringArray = []
		for id in counts:
			parts.append("%dx %s" % [counts[id], GameData.item_name(id)])
		GameData.notify("Sifted: " + ", ".join(parts), Color.LIGHT_GREEN)
		Sfx.play("pickup")
	elif tag == "sell":
		hud.open_modal("sell")
	elif tag == "workbench":
		hud.open_modal("workbench")
	elif tag.begins_with("museum:"):
		var sid := tag.split(":")[1]
		if GameData.mount_species(sid) == 0:
			var s := GameData.species_by_id(sid)
			if GameData.species_complete(sid):
				GameData.notify("%s is already complete." % s.name, Color.GOLD)
			else:
				GameData.notify("No new %s bones in your backpack." % s.name, Color.ORANGE)


# ---------------------------------------------------------------- save/load

func save_game() -> void:
	var data := {
		"version": 1,
		"game": GameData.to_dict(),
		"world": world.to_dict(),
		"items": spawner.to_list(),
		"player": {
			"pos": [player.global_position.x, player.global_position.y, player.global_position.z],
			"yaw": player.rotation.y, "pitch": player.head.rotation.x,
		},
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		GameData.notify("Save failed: %s" % error_string(FileAccess.get_open_error()), Color.RED)
		return
	f.store_string(JSON.stringify(data))
	f.close()
	GameData.notify("Game saved (F9 to load)", Color.SKY_BLUE)


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		GameData.notify("No save file yet. Press F5 to save.", Color.ORANGE)
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		GameData.notify("Save file is damaged.", Color.RED)
		return
	var data: Dictionary = parsed
	world.from_dict(data.get("world", {}))
	spawner.from_list(data.get("items", []), world)
	GameData.from_dict(data.get("game", {}))
	var p: Dictionary = data.get("player", {})
	if p.has("pos"):
		var pos: Array = p["pos"]
		player.global_position = Vector3(pos[0], pos[1], pos[2])
		player.rotation.y = float(p.get("yaw", 0.0))
		player.head.rotation.x = float(p.get("pitch", 0.0))
		player.velocity = Vector3.ZERO
	GameData.notify("Game loaded", Color.SKY_BLUE)


# ---------------------------------------------------------------- setup

func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.35, 0.55, 0.85)
	sky_mat.sky_horizon_color = Color(0.75, 0.82, 0.9)
	sky_mat.ground_horizon_color = Color(0.6, 0.6, 0.55)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.7)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120
	add_child(sun)


func _setup_input() -> void:
	_key("move_forward", KEY_W)
	_key("move_back", KEY_S)
	_key("move_left", KEY_A)
	_key("move_right", KEY_D)
	_key("jump", KEY_SPACE)
	_key("sprint", KEY_SHIFT)
	_key("interact", KEY_E)
	_key("return_to_surface", KEY_R)
	_key("headlamp", KEY_F)
	_key("scanner", KEY_Q)
	_key("museum_guide", KEY_M)
	_key("museum_guide", KEY_TAB)
	_key("help", KEY_H)
	_key("quick_save", KEY_F5)
	_key("quick_load", KEY_F9)


func _key(action: String, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	InputMap.action_add_event(action, ev)
