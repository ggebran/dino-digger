## Renders a few views to user://shots/ (needs a GPU or software GL, not --headless).
extends Node

var main: Node


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://shots"))
	await _frames(10)
	await _frames(40)
	_save("0_title")
	main.hud._on_title_choice("new")
	await _frames(10)
	_save("0_help")
	main.hud.close_modal()
	GameData.notify("Collected Velociraptor Skull", Color.LIGHT_GREEN)
	GameData.notify("Dirt Tank full! Sift it at camp", Color.ORANGE)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var p: PlayerController = main.player
	await _shot("1_spawn", Vector3(0, 0.35, 37), 0.0, -0.25)
	await _shot("2_camp", Vector3(-3, 0.35, 34), PI + 0.35, -0.05)
	await _shot("2b_camp_east", Vector3(14, 0.35, 34), PI - 0.2, -0.02)
	for sid in ["raptor", "stego", "trike", "ptero", "trex"]:
		for i in 5:
			if sid != "trex" or i < 3:
				GameData.museum[sid][i] = true
		GameData.museum_changed.emit(sid)
	await _shot("3_museum", Vector3(21, 0.35, 41), PI, -0.1)
	await _shot("3b_museum_inside", Vector3(13, 0.35, 44.5), PI - 0.9, -0.05)
	var npcs: Dictionary = main.hub.npc_director.npcs
	npcs["shopkeeper"].say("Hola, digger! Got something shiny?", 30.0)
	await _shot("6_trading_post", Vector3(-4.0, 0.35, 41.5), PI + 0.05, -0.02)
	npcs["curator"].say("A Velociraptor Skull! 1 of 5. Lovely work.", 30.0)
	await _shot("7_curator", Vector3(22.5, 0.35, 41.0), PI + 0.15, 0.02)
	npcs["mechanic"].say("Need more oomph? I can tune that.", 30.0)
	await _shot("8_workshop", Vector3(4.5, 0.35, 41.5), PI - 0.15, -0.02)
	main.hub.atmosphere.time_of_day = 0.9
	await _shot("9_camp_night", Vector3(-3, 0.35, 34), PI + 0.35, -0.05)
	main.hub.atmosphere.time_of_day = 0.4
	await _shot("4_quarry", Vector3(0, 0.35, 27), 0.0, -0.45)
	# The wider world: signpost, road + truck, pond, meadows, groves.
	await _shot("10_signpost", Vector3(-1.5, 0.35, 36.5), -0.35, -0.1)
	await _shot("11_road_truck", Vector3(-30, 0.35, 32), PI * 0.5 + 0.25, -0.08)
	await _shot("12_pond", Vector3(-30, 0.35, 16), PI * 0.5 - 0.3, -0.12)
	await _shot("13_meadow", Vector3(40, 0.35, -10), -0.6, -0.02)
	main.hub.weather.gust()
	await _shot("15_fence", Vector3(60, 0.35, 80), 0.3, -0.02)
	# Dig next to the Workshop: the hole stops at the protected edge.
	p.global_position = Vector3(10, 0.35, 34)
	for i in 8:
		main.world.dig(Vector3(4.0 + i * 0.5, -1.0, 41.6 - 3.5), 1.6, 6.0, true)
	await _shot("16_protected_edge", Vector3(4.5, 0.35, 33.5), PI, -0.35)
	# Tunnel: dig a corridor and stand in it.
	var w: VoxelWorld = main.world
	for i in 30:
		w.dig(Vector3(-10 + i * 0.4, -12, -5), 2.2, 6.0, true)
	for i in 10:
		w.dig(Vector3(-10 + i * 0.4, -15, -5 - i * 0.5), 2.0, 6.0, true)
	await _shot("5_tunnel", Vector3(-9, -12.4, -5), -PI * 0.5, -0.1)
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String, pos: Vector3, yaw: float, pitch: float) -> void:
	var p: PlayerController = main.player
	p.global_position = pos
	p.velocity = Vector3.ZERO
	p.rotation.y = yaw
	p.head.rotation.x = pitch
	await _frames(20)
	_save(name)


func _save(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png("user://shots/%s.png" % name)
	print("saved ", name)
