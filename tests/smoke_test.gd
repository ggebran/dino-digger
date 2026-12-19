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
	var edge := w.dig(Vector3(-32, -20, 0), 1.3, 9.0, true)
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
