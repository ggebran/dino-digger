## Headless smoke test: run with
##   godot --headless --path . res://tests/smoke_test.tscn
## It plays the core loop in code and prints PASS/FAIL lines.
extends Node

var main: Node
var fails := 0


func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	print("startup ms: ", Time.get_ticks_msec() - t0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var w: VoxelWorld = main.world
	var tris := 0
	for c in w.chunks:
		if c.mesh:
			tris += c.mesh.get_faces().size() / 3
	check(tris > 1000, "terrain meshed (%d triangles)" % tris)
	check(w.sample_density(Vector3(0, -10, 0)) > 0.0, "underground is solid")
	check(w.sample_density(Vector3(0, -3, 20)) <= 0.0, "quarry is open air")

	# Player lands on the ground.
	for i in 60:
		await get_tree().physics_frame
	var p: PlayerController = main.player
	check(p.is_on_floor(), "player standing on ground at %s" % p.global_position)

	# Menus: title at launch, pause / settings / resume, quit to title.
	var hud: HudController = main.hud
	var old_settings := GameSettings.values.duplicate()
	check(hud.state == "title" and hud.title_screen.visible and not p.input_enabled, "title screen shown at launch, player frozen")
	hud._on_title_choice("new")
	check(hud.state == "play" and not hud.title_screen.visible and hud.modal_open, "New Expedition starts play with help window")
	hud.close_modal()
	hud.open_pause()
	check(get_tree().paused and hud.pause_menu.visible and hud.state == "pause", "pause menu pauses the game")
	hud._on_pause_choice("settings")
	check(hud.settings_panel.visible, "settings panel opens from pause menu")
	hud.settings_panel.sliders["fov"].value = 90.0
	check(is_equal_approx(p.camera.fov, 90.0), "FOV slider changes camera (%.0f)" % p.camera.fov)
	hud.settings_panel.sliders["master_volume"].value = 0.5
	check(absf(AudioServer.get_bus_volume_db(0) - linear_to_db(0.5)) < 0.01, "volume slider changes master bus")
	hud.settings_panel.sliders["mouse_sensitivity"].value = 2.0
	check(is_equal_approx(GameSettings.look_speed(), 2.0 * GameSettings.BASE_MOUSE_SENS), "sensitivity slider changes look speed")
	hud.settings_panel.close()
	check(not hud.settings_panel.visible and FileAccess.file_exists(GameSettings.PATH), "settings close and save")
	hud._on_pause_choice("resume")
	check(not get_tree().paused and hud.state == "play" and not hud.pause_menu.visible, "resume unpauses")
	hud.open_pause()
	hud._on_pause_choice("title")
	check(hud.state == "title" and hud.title_screen.visible and not get_tree().paused, "quit to title")
	hud.close_modal()
	check(hud.state == "play" and p.input_enabled, "back to play")
	GameSettings.values = old_settings
	GameSettings.apply()
	GameSettings.save_settings()

	# One left click (the real input path) digs AND fills the Dirt Tank.
	main.hud.close_modal()
	p.global_position = Vector3(8, 0.35, 8)
	p.rotation.y = 0.0
	p.head.rotation.x = deg_to_rad(-80)
	await get_tree().physics_frame
	var hit: Dictionary = p._dig_hit()
	check(not hit.is_empty(), "player aims at the ground")
	var probe: Vector3 = hit.position - hit.normal * 0.3
	var d0 := w.sample_density(probe)
	p._dig_once()
	var one_click := GameData.tank_total()
	check(one_click > 0.0 and w.sample_density(probe) < d0, "single click digs and fills tank (%.2f)" % one_click)
	# Full tank: a click removes nothing and adds nothing.
	GameData.dirt[1] = GameData.tank_capacity()
	var d1 := w.sample_density(probe)
	p._dig_once()
	check(is_equal_approx(w.sample_density(probe), d1) and is_equal_approx(GameData.tank_total(), GameData.tank_capacity()),
		"full tank: click removes no dirt")
	# Partly full: the swing removes exactly the room left, nothing is lost.
	GameData.dirt = {1: GameData.tank_capacity() - 0.5, 2: 0.0, 3: 0.0}
	var capped := w.dig(Vector3(-8, -1.5, 8), 1.6, 2.0, false, 0.5)
	GameData.add_dirt(capped.by_layer)
	check(absf(capped.removed - 0.5) < 0.0001 and capped.capped and GameData.tank_full(),
		"dig stops exactly at tank room (removed %.4f)" % capped.removed)
	GameData.dirt = {1: 0.0, 2: 0.0, 3: 0.0}
	GameData.changed.emit()

	# Dig with collect.
	var before := GameData.tank_total()
	var t1 := Time.get_ticks_msec()
	var res := w.dig(Vector3(5, -1, 5), 1.3, 1.0, false)
	print("dig ms: ", Time.get_ticks_msec() - t1)
	GameData.add_dirt(res.by_layer)
	check(res.removed > 0.0 and GameData.tank_total() > before, "dig removed %.2f dirt" % res.removed)
	for i in 60:   # tunnel forward like a player would
		GameData.add_dirt(w.dig(Vector3(5, -2, 5 - i * 0.3), 1.3, 1.0, false).by_layer)
	check(GameData.tank_full(), "tank fills up (%.1f)" % GameData.tank_total())

	# Hard gate: solid rock without pickaxe.
	var rock := w.dig(Vector3(0, -38, 0), 1.3, 1.0, false)
	check(rock.removed == 0.0 and rock.blocked, "solid rock blocked without pickaxe")
	var edge := w.dig(Vector3(VoxelWorld.MIN.x, -20, 0), 1.3, 9.0, true)
	check(edge.blocked, "bedrock edge blocked")
	var soft := w.dig(Vector3(0, -20, -10), 1.3, 1.0, false)
	var top := w.dig(Vector3(10, -5, -10), 1.3, 1.0, false)
	check(soft.removed < top.removed, "rocky layer slower (%.2f vs %.2f)" % [soft.removed, top.removed])

	# Starter skull: expose it and collect it.
	var sp: FossilSpawner = main.spawner
	var skull: BuriedItem = sp.items[0]
	check(skull.item_id == "fossil:raptor:0", "starter skull spawned")
	print("starter skull exposed: ", skull.exposed_ratio)
	for i in 6:
		w.dig(skull.global_position + Vector3(0, 0, -0.6), 1.3, 1.0, false)
	skull.check_exposure()
	check(skull.collectable, "skull exposed after digging (%.2f)" % skull.exposed_ratio)

	# Sift, sell, buy, mount.
	var found := GameData.sift()
	check(GameData.tank_total() == 0.0, "sifting empties tank, found %d items" % found.size())
	GameData.backpack.clear()
	GameData.add_to_backpack("fossil:raptor:0")
	GameData.add_to_backpack("fossil:raptor:0")
	GameData.add_to_backpack("gem:ruby")
	var sold := GameData.sell_all()
	check(sold == 180 and GameData.backpack == ["fossil:raptor:0"], "sell keeps needed bone, sells dupes ($%d)" % sold)
	check(GameData.mount_species("raptor") == 1 and GameData.museum["raptor"][0], "mount skull")
	GameData.cash = 10000
	check(GameData.try_buy("pickaxe") and GameData.can_break_rock(), "pickaxe unlocks rock")
	var rock2 := w.dig(Vector3(0, -38, 0), 1.3, 1.0, true)
	check(rock2.removed > 0.0, "rock diggable with pickaxe")
	GameData.try_buy("scanner")
	var scan := sp.query_scanner(Vector3(0, -10, 0), GameData.scanner_range())
	check(not scan.is_empty(), "scanner finds something: %s" % str(scan.get("distance")))
	check(sp.items.size() > 80, "items spawned: %d" % sp.items.size())

	# Save / load round trip.
	main.save_game()
	var d_before := w.sample_density(Vector3(5, -2, 5))
	w.dig(Vector3(20, -3, -20), 2.0, 5.0, true)
	GameData.cash = 1
	main.load_game()
	check(GameData.cash == 10000 - 450 - 150, "cash restored ($%d)" % GameData.cash)
	check(absf(w.sample_density(Vector3(5, -2, 5)) - d_before) < 0.001, "terrain restored")
	check(GameData.museum["raptor"][0], "museum restored")

	# Camp buildings, NPCs and atmosphere.
	var hub: SurfaceHub = main.hub
	for b in ["SiftingShed", "TradingPost", "Workshop", "Museum"]:
		check(hub.has_node(b), "building %s built" % b)
	var npcs: Dictionary = hub.npc_director.npcs
	check(npcs.size() == 3, "3 camp NPCs spawned")
	var curator: CampNpc = npcs["curator"]
	p.global_position = curator.global_position + Vector3(3.0, 0.9, -1.0)
	p.velocity = Vector3.ZERO
	for i in 40:
		await get_tree().process_frame
	var to_player := p.camera.global_position - curator.global_position
	to_player.y = 0.0
	var facing := -curator.global_transform.basis.z
	check(facing.dot(to_player.normalized()) > 0.9, "curator turns to face the player")
	GameData.backpack.clear()
	GameData.add_to_backpack("fossil:raptor:1")
	p.station_used.emit("museum:raptor")
	await get_tree().process_frame
	check(curator.is_speaking() and curator.last_line.contains("Velociraptor"), "curator reacts to mounted bone: \"%s\"" % curator.last_line)
	p.station_used.emit("npc:mechanic")
	check(npcs["mechanic"].is_speaking(), "talking to the mechanic: \"%s\"" % npcs["mechanic"].last_line)
	var atmo: Atmosphere = hub.atmosphere
	var t_before := atmo.time_of_day
	var fog_surface := atmo._env.fog_density
	p.global_position = Vector3(-9, -12.4, -5)
	w.dig(Vector3(-9, -12, -5), 2.5, 9.0, true)
	for i in 60:
		await get_tree().process_frame
	check(atmo.underground > 0.5 and atmo._env.fog_density > fog_surface * 4.0, "cave fog underground (%.3f vs %.3f)" % [atmo._env.fog_density, fog_surface])
	check(atmo.time_of_day > t_before, "day/night clock advances (%s)" % atmo.clock_text())
	atmo.time_of_day = 0.0
	await get_tree().process_frame
	check(atmo.is_night() and atmo._sun.light_energy < 0.3, "midnight is dark")
	p.global_position = Vector3(0, 0.6, 37)

	await _collision_checks(p, w, hub)
	await _no_dig_checks(p, w, hub)
	await _living_world_checks(p, w, hub)
	p.global_position = Vector3(0, 0.6, 37)

	# HUD modals.
	main.hud.open_modal("workbench")
	await get_tree().process_frame
	main.hud.open_modal("sell")
	await get_tree().process_frame
	main.hud.open_modal("museum")
	await get_tree().process_frame
	main.hud.close_modal()
	main._on_station("sifter")
	main._on_station("museum:trex")
	for i in 30:
		await get_tree().process_frame
	print("RESULT: %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit(fails)


# ---------------------------------------------------------------- collision

## True if a solid, non-terrain body overlaps the point.
func _solid_at(pos: Vector3) -> bool:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = pos
	q.collision_mask = 1
	for hit in main.get_world_3d().direct_space_state.intersect_point(q, 8):
		if not (hit.collider.get_parent() is VoxelChunk):
			return true
	return false


func _walk(p: PlayerController, from: Vector3, yaw: float, frames: int) -> void:
	p.global_position = from
	p.velocity = Vector3.ZERO
	p.rotation.y = yaw
	p.head.rotation.x = 0.0
	Input.action_press("move_forward")
	for i in frames:
		await get_tree().physics_frame
	Input.action_release("move_forward")
	await get_tree().physics_frame


func _collision_checks(p: PlayerController, w: VoxelWorld, hub: SurfaceHub) -> void:
	var g := SurfaceHub.GROUND_Y
	var nat: Nature = hub.nature
	var props := {
		"Trading Post wall": CampBuildings.TRADING + Vector3(-2.95, g + 1.0, 0),
		"Workshop barrels": CampBuildings.WORKSHOP + Vector3(-2.3, g + 0.4, -0.1),
		"tent": Vector3(-20.0, g + 0.8, 45.5),
		"campfire ring": Vector3(-19.5, g + 0.2, 40.5),
		"lantern post": SurfaceHub.LANTERNS[0] + Vector3(0, g + 1.0, 0),
		"sifter station": CampBuildings.SHED + Vector3(0, g + 0.6, -1.3),
		"museum skeleton": Vector3(SurfaceHub.PEDESTAL_X[0], g + 1.6, SurfaceHub.PEDESTAL_Z),
		"curator NPC": hub.npc_director.npcs["curator"].global_position + Vector3(0, 0.9, 0),
		"tree trunk": nat.trees[0] + Vector3(0, 1.0, 0),
		"boulder": nat.rocks[0] + Vector3(0, 0.3, 0),
		"truck": Landmarks.TRUCK + Vector3(0, g + 1.0, 0),
		"signpost": Landmarks.SIGNPOST + Vector3(0, g + 1.0, 0),
		"boundary fence": Vector3(Landmarks.FENCE, g + 0.8, 10.0),
	}
	var missing: PackedStringArray = []
	for k in props:
		if not _solid_at(props[k]):
			missing.append(k)
	check(missing.is_empty(), "props are solid (%d checked, missing: %s)" % [props.size(), ", ".join(missing)])
	# Walk straight at the Trading Post's west wall for a second: the player stops at it.
	var wall_x: float = CampBuildings.TRADING.x - 2.95
	await _walk(p, Vector3(wall_x - 3.0, 0.4, CampBuildings.TRADING.z), -PI * 0.5, 60)
	check(p.global_position.x < wall_x - 0.3, "walking into a wall stops at it (x %.2f, wall %.2f)" % [p.global_position.x, wall_x])
	# ...and at a tree trunk.
	var tree := nat.trees[0]
	await _walk(p, tree + Vector3(0, 0.9, 3.0), 0.0, 60)
	check(p.global_position.z > tree.z + 0.4, "walking into a tree stops at its trunk (%.2f m away)" % (p.global_position.z - tree.z))


# ---------------------------------------------------------------- no-dig zones

func _no_dig_checks(p: PlayerController, w: VoxelWorld, hub: SurfaceHub) -> void:
	GameData.dirt = {1: 0.0, 2: 0.0, 3: 0.0}
	for spot in [["Camp path", Vector3(0, -0.8, 36)], ["Dino Museum", Vector3(22, -0.8, 47)], ["Expedition road", Vector3(-50, -0.8, Landmarks.ROAD_Z)],
			["Tree roots", Vector3(roundf(hub.nature.trees[0].x), -1.0, roundf(hub.nature.trees[0].z))]]:
		var at: Vector3 = spot[1]
		var d0 := w.sample_density(at)
		var res := w.dig(at, 1.2, 5.0, true)
		var whole: bool = spot[0] != "Tree roots"   # the brush is wider than a tree's roots
		check(w.zone_at(at) == spot[0] and res.protected and is_equal_approx(w.sample_density(at), d0) and (res.removed == 0.0 or not whole),
			"no digging in protected zone: %s" % spot[0])
	# A tunnel dug toward the Workshop from below stops under its edge.
	var under := CampBuildings.WORKSHOP + Vector3(0, -6.0, 0)
	var d_under := w.sample_density(under)
	for i in 12:
		w.dig(CampBuildings.WORKSHOP + Vector3(0, -6.0, -9.0 + i * 0.6), 1.6, 6.0, true)
	check(is_equal_approx(w.sample_density(under), d_under), "tunnels can't undermine a building")
	# The rest of the map is diggable, far from the old 64 m dig site too.
	var open := 0
	for at in [Vector3(70, -1, -70), Vector3(-60, -1, 60), Vector3(10, -1, 30), Vector3(85, -1, 85)]:
		if w.zone_at(at) == "" and w.dig(at, 1.4, 2.0, false).removed > 0.0:
			open += 1
	check(open == 4, "surface digs anywhere outside zones (%d / 4)" % open)
	# HUD feedback: blue brush, "No digging" prompt and a warning on click.
	var toasts: Array[String] = []
	var grab := func(t: String, _c: Color) -> void: toasts.append(t)
	GameData.toast.connect(grab)
	GameData.dirt = {1: 0.0, 2: 0.0, 3: 0.0}
	p.global_position = Vector3(0, 0.35, 37)
	p.velocity = Vector3.ZERO
	p.rotation.y = 0.0
	p.head.rotation.x = deg_to_rad(-80)
	await get_tree().physics_frame
	await get_tree().physics_frame
	p._warn_cd = 0.0
	p._update_hover()
	var tint := p.brush_color(p._dig_hit())
	check(tint.b > 0.9 and tint.r < 0.5, "brush turns blue on protected ground")
	check(main.hud._prompt.text == "No digging: Camp path", "HUD prompt names the zone: \"%s\"" % main.hud._prompt.text)
	p._dig_once()
	check(GameData.tank_total() == 0.0 and toasts.size() > 0 and toasts[-1].contains("Protected ground: Camp path"),
		"click on a path warns and digs nothing: \"%s\"" % (toasts[-1] if toasts.size() > 0 else ""))
	GameData.toast.disconnect(grab)


# ---------------------------------------------------------------- living world

func _living_world_checks(p: PlayerController, w: VoxelWorld, hub: SurfaceHub) -> void:
	var nat: Nature = hub.nature
	check(nat.trees.size() >= 60 and nat.rocks.size() >= 30, "trees (%d) and boulders (%d) placed" % [nat.trees.size(), nat.rocks.size()])
	check(hub.has_node("Nature/PondWater") and hub.has_node("Landmarks/Truck") and hub.has_node("Landmarks/Signpost"), "pond, truck and signpost built")
	# Grass over dug ground disappears.
	var tuft: Vector3 = nat._cover_all[0][2].origin
	var hidden0 := nat.cover_hidden
	w.dig(tuft + Vector3(0, -0.3, 0), 1.6, 8.0, true)
	check(nat.cover_hidden > hidden0, "ground cover removed where dug (%d hidden)" % nat.cover_hidden)
	# Wildlife and weather.
	var wl: Wildlife = hub.wildlife
	check(wl.rabbits.size() == Wildlife.RABBITS and wl.birds.size() > 0 and wl.ducks.size() == 3 and wl.butterflies.size() > 0,
		"wildlife spawned (%d rabbits, %d birds, %d butterflies, 3 ducks)" % [wl.rabbits.size(), wl.birds.size(), wl.butterflies.size()])
	var rabbit: Node3D = wl.rabbits[0].node
	var start := rabbit.position
	p.global_position = start + Vector3(1.5, 0.9, 0)
	p.velocity = Vector3.ZERO
	var fled := false
	for i in 90:
		await get_tree().process_frame
		fled = fled or wl.is_any_rabbit_fleeing()
	check(fled and rabbit.position.distance_to(start) > 1.0, "rabbit bolts from the player (moved %.1f m)" % rabbit.position.distance_to(start))
	var wx: Weather = hub.weather
	wx.gust()
	for i in 20:
		wx._update_wind(0.2)
	check(wx.wind > 1.8 and float(nat.foliage_mats[0].get_shader_parameter("wind")) > 1.8, "wind gust sways the trees (%.1f)" % wx.wind)
