## HUD and menus, all built in code, in a "field journal" style (parchment
## cards, ink text, hand-drawn icons from scripts/ui/hud_icon.gd).
##
## Screens, from the player's point of view:
##   Title screen  -> New / Continue / Settings / Quit (world pans behind it)
##   Playing       -> journal cards (cash, depth, tool, museum, tank, jetpack,
##                    scanner, backpack), hover prompt, sliding toasts
##   Station window-> Upgrade Workbench, Sell Box, Museum Guide, Help
##   Pause (Esc)   -> Resume / Settings / Save / Load / Help / Title / Quit
## While the pause menu is open the scene tree is paused; this node keeps
## running (PROCESS_MODE_ALWAYS) so menus, toasts and saving still work.
## Mouse look also lives here so the Settings sensitivity slider applies.
class_name HudController
extends CanvasLayer

## Set before reloading the scene for "New Expedition" from an earlier run,
## so the fresh scene skips the title and starts right away.
static var _skip_title_once := false

var player: PlayerController
var world: VoxelWorld

var state := "play"          # "title", "play" or "pause"
var modal_open := false
var _modal: PanelContainer
var _modal_title: Label
var _modal_body: VBoxContainer
var _modal_kind := ""

var title_screen: TitleScreen
var pause_menu: PauseMenu
var settings_panel: SettingsPanel

var _hud: Control
var _cash: Label
var _depth: Label
var _layer_dot: HudIcon
var _tool_icon: HudIcon
var _tool: Label
var _museum: Label
var _clock: Label
var _clock_icon: HudIcon
var _tank_bar: ProgressBar
var _tank_label: Label
var _jet_bar: ProgressBar
var _scan_row: Control
var _scan_bar: ProgressBar
var _scan_label: Label
var _pack_count: Label
var _pack_list: VBoxContainer
var _prompt_box: PanelContainer
var _prompt: Label
var _toast_root: Control
var _toasts: Array[Control] = []
var _click_hint: Label


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameSettings.load_settings()
	if player:
		GameSettings.camera = player.camera
		GameSettings.apply()

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = JournalTheme.make()
	add_child(root)

	_hud = Control.new()
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hud)
	_build_left_card()
	_build_backpack_card()
	_build_center()
	_build_footer()

	_toast_root = Control.new()
	_toast_root.anchor_left = 0.5
	_toast_root.anchor_right = 0.5
	_toast_root.offset_top = 18
	_toast_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toast_root)

	_build_modal(root)

	pause_menu = PauseMenu.new()
	pause_menu.chosen.connect(_on_pause_choice)
	root.add_child(pause_menu)
	title_screen = TitleScreen.new()
	title_screen.chosen.connect(_on_title_choice)
	root.add_child(title_screen)
	settings_panel = SettingsPanel.new()
	settings_panel.closed.connect(_on_settings_closed)
	root.add_child(settings_panel)

	GameData.changed.connect(_on_changed)
	GameData.toast.connect(show_toast)
	_on_changed()


func _main() -> Node:
	return get_parent()


# ---------------------------------------------------------------- building

func _card(parent: Control) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", JournalTheme.panel(JournalTheme.PAPER, JournalTheme.LEATHER, 6, 12))
	parent.add_child(p)
	return p


## One HUD line: an icon followed by an ink label.
func _row(parent: Control, icon: String, size := 18) -> Array:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(h)
	var i := HudIcon.make(icon)
	h.add_child(i)
	var l := _ink(h, "", size)
	return [h, l, i]


func _ink(parent: Control, t: String, size := 17, color := JournalTheme.INK) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _bar(parent: Control, c: Color, w := 210.0) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(w, 12)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = c
	fill.set_corner_radius_all(3)
	b.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.78, 0.7, 0.53)
	bg.border_color = Color(0.35, 0.23, 0.11)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(3)
	b.add_theme_stylebox_override("background", bg)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(b)
	return b


func _build_left_card() -> void:
	var card := _card(_hud)
	card.position = Vector2(16, 16)
	card.custom_minimum_size = Vector2(320, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	card.add_child(v)
	var r := _row(v, "coin", 24)
	_cash = r[1]
	_cash.add_theme_font_override("font", JournalTheme.serif())
	r = _row(v, "depth")
	_depth = r[1]
	_layer_dot = HudIcon.make("dot", 14)
	r[0].add_child(_layer_dot)
	r = _row(v, "sun")
	_clock = r[1]
	_clock_icon = r[2]
	r = _row(v, "shovel")
	_tool = r[1]
	_tool_icon = r[2]
	r = _row(v, "bone")
	_museum = r[1]
	v.add_child(HSeparator.new())
	r = _row(v, "tank", 15)
	_tank_bar = _bar(r[0], Color(0.55, 0.36, 0.18))
	r[0].move_child(_tank_bar, 1)
	_tank_label = r[1]
	r = _row(v, "jet", 15)
	_jet_bar = _bar(r[0], Color(0.85, 0.5, 0.15))
	r = _row(v, "radar", 15)
	_scan_row = r[0]
	_scan_bar = _bar(r[0], Color(0.3, 0.55, 0.3), 90)
	r[0].move_child(_scan_bar, 1)
	_scan_label = r[1]


func _build_backpack_card() -> void:
	var card := _card(_hud)
	card.anchor_left = 1.0
	card.anchor_right = 1.0
	card.offset_left = -276
	card.offset_right = -16
	card.offset_top = 16
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	card.add_child(v)
	var r := _row(v, "pack", 18)
	_pack_count = r[1]
	_pack_count.add_theme_font_override("font", JournalTheme.serif())
	_pack_list = VBoxContainer.new()
	_pack_list.add_theme_constant_override("separation", 2)
	_pack_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_pack_list)


func _build_center() -> void:
	var cross := HudIcon.make("cross", 16)
	_center(cross, 16, 16, 0)
	_hud.add_child(cross)
	_prompt_box = PanelContainer.new()
	_prompt_box.add_theme_stylebox_override("panel", JournalTheme.panel(JournalTheme.PAPER, JournalTheme.LEATHER, 4, 8))
	_prompt_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_box.anchor_left = 0.5
	_prompt_box.anchor_right = 0.5
	_prompt_box.anchor_top = 0.5
	_prompt_box.anchor_bottom = 0.5
	_prompt_box.offset_top = 34
	_prompt_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt_box.visible = false
	_hud.add_child(_prompt_box)
	_prompt = _ink(_prompt_box, "", 18)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _build_footer() -> void:
	var chip := _card(_hud)
	chip.add_theme_stylebox_override("panel", JournalTheme.panel(Color(0.94, 0.88, 0.74, 0.7), Color(0.42, 0.27, 0.13, 0.6), 4, 6))
	chip.anchor_top = 1.0
	chip.anchor_bottom = 1.0
	chip.offset_left = 16
	chip.offset_top = -44
	chip.offset_bottom = -14
	_ink(chip, "LMB dig   E use   Q scan   F lamp   R camp   M museum   H help   Esc menu", 14, JournalTheme.INK_SOFT)
	_click_hint = Label.new()
	_click_hint.text = "Click to keep digging"
	_click_hint.add_theme_font_size_override("font_size", 26)
	_click_hint.add_theme_color_override("font_color", Color(1, 0.95, 0.82))
	_click_hint.add_theme_color_override("font_outline_color", Color(0.15, 0.08, 0.02))
	_click_hint.add_theme_constant_override("outline_size", 8)
	_click_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_click_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center(_click_hint, 400, 40, 90)
	_hud.add_child(_click_hint)


func _build_modal(root: Control) -> void:
	_modal = PanelContainer.new()
	_modal.set_anchors_preset(Control.PRESET_CENTER)
	_modal.custom_minimum_size = Vector2(780, 540)
	_modal.offset_left = -390
	_modal.offset_top = -270
	_modal.offset_right = 390
	_modal.offset_bottom = 270
	_modal.add_theme_stylebox_override("panel", JournalTheme.panel(JournalTheme.PAPER, JournalTheme.LEATHER, 8, 22))
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 10)
	_modal.add_child(mv)
	var head := HBoxContainer.new()
	mv.add_child(head)
	_modal_title = JournalTheme.heading("", 28)
	_modal_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_modal_title)
	var close := JournalTheme.button("Close  [Esc]", 150)
	close.pressed.connect(close_modal)
	head.add_child(close)
	mv.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mv.add_child(scroll)
	_modal_body = VBoxContainer.new()
	_modal_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_body.add_theme_constant_override("separation", 6)
	scroll.add_child(_modal_body)
	_modal.visible = false
	root.add_child(_modal)


## Pins a control to the screen centre, w x h pixels, shifted down by dy.
func _center(c: Control, w: float, h: float, dy: float) -> void:
	c.anchor_left = 0.5
	c.anchor_right = 0.5
	c.anchor_top = 0.5
	c.anchor_bottom = 0.5
	c.offset_left = -w * 0.5
	c.offset_right = w * 0.5
	c.offset_top = -h * 0.5 + dy
	c.offset_bottom = h * 0.5 + dy


# ---------------------------------------------------------------- live HUD

func _process(delta: float) -> void:
	_click_hint.visible = state == "play" and not modal_open and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
	if player == null:
		return
	if state == "title":
		player.rotate_y(delta * 0.05)     # slow panorama of the camp behind the title
		return
	var y := player.global_position.y - 0.85
	var layer_name := "Surface camp"
	var layer_col := Color(0.36, 0.55, 0.25)
	if y < -1.0 and world != null:
		var m := world.material_at(player.global_position + Vector3(0, -1.2, 0))
		if m == GameData.MAT_AIR:
			m = world.material_at(player.global_position + Vector3(0, -2.2, 0))
		if GameData.MATERIALS.has(m):
			layer_name = "Layer %d · %s" % [GameData.MATERIALS[m].layer, GameData.MATERIALS[m].name]
			layer_col = GameData.MATERIALS[m].color
	_cash.text = "$%d" % GameData.cash
	_depth.text = "%.1f m  ·  %s" % [maxf(-y, 0.0), layer_name]
	_layer_dot.tint = layer_col
	_tool_icon.kind = "pickaxe" if GameData.tool_tier() >= 1 else "shovel"
	_tool.text = "%s  ·  power %.1f  ·  reach %.1f" % ["Pickaxe" if GameData.tool_tier() >= 1 else "Shovel",
		GameData.dig_strength(), GameData.dig_radius()]
	_museum.text = "%d/5 skeletons  ·  %d/25 bones" % [GameData.museum_count(), GameData.parts_mounted()]
	_jet_bar.value = 100.0 * GameData.jet_fuel / GameData.jet_capacity()
	var atmo: Atmosphere = player.hub.atmosphere if player.hub else null
	if atmo:
		_clock.text = atmo.clock_text()
		_clock_icon.kind = "moon" if atmo.is_night() else "sun"
	var r := player.scanner_reading
	_scan_row.visible = GameData.levels["scanner"] > 0
	if r.is_empty():
		_scan_label.text = "[Q] ping · %dm" % int(GameData.scanner_range())
		_scan_bar.value = 0
	else:
		var fade := clampf(1.0 - (r.age - 4.0) / 2.0, 0.0, 1.0)
		_scan_label.text = String(r.text)
		_scan_bar.value = 100.0 * r.strength * fade


func _on_changed() -> void:
	var cap := GameData.tank_capacity()
	_tank_bar.max_value = cap
	_tank_bar.value = GameData.tank_total()
	var full := GameData.tank_full()
	_tank_label.text = "FULL · sift at camp" if full else "%.0f / %.0f" % [GameData.tank_total(), cap]
	_tank_label.add_theme_color_override("font_color", JournalTheme.ACCENT if full else JournalTheme.INK)
	(_tank_bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = JournalTheme.ACCENT if full else Color(0.55, 0.36, 0.18)
	_pack_count.text = "Backpack  %d / %d" % [GameData.backpack.size(), GameData.backpack_slots()]
	for c in _pack_list.get_children():
		c.queue_free()
	var counts := {}
	for id in GameData.backpack:
		counts[id] = counts.get(id, 0) + 1
	for id in counts:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		_pack_list.add_child(h)
		var dot := HudIcon.make("bone" if id.begins_with("fossil") else "dot", 16)
		dot.tint = GameData.item_color(id)
		h.add_child(dot)
		var n: int = counts[id]
		_ink(h, "%s%s" % [GameData.item_name(id), "  x%d" % n if n > 1 else ""], 14)
	if GameData.backpack.is_empty():
		_ink(_pack_list, "(empty)", 14, JournalTheme.INK_SOFT)
	if modal_open:
		_rebuild_modal()


func set_prompt(text: String) -> void:
	if _prompt.text == text:
		return
	_prompt.text = text
	_prompt_box.visible = text != "" and state == "play" and not modal_open
	_prompt_box.reset_size()
	_prompt_box.offset_left = -_prompt_box.get_combined_minimum_size().x * 0.5
	_prompt_box.offset_right = _prompt_box.get_combined_minimum_size().x * 0.5


## Toasts are paper slips that slide down into a stack at the top centre,
## then fade out; the rest of the stack slides up to fill the gap.
func show_toast(text: String, color := Color.WHITE) -> void:
	var slip := PanelContainer.new()
	var sb := JournalTheme.panel(JournalTheme.PAPER, color.darkened(0.25), 4, 8)
	sb.border_width_left = 6
	slip.add_theme_stylebox_override("panel", sb)
	slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink(slip, text, 18)
	_toast_root.add_child(slip)
	var w := slip.get_combined_minimum_size().x
	slip.position = Vector2(-w * 0.5, -40)
	slip.modulate.a = 0.0
	_toasts.append(slip)
	while _toasts.size() > 5:
		var old: Control = _toasts.pop_front()
		old.queue_free()
	_layout_toasts()
	var tw := slip.create_tween()
	tw.tween_property(slip, "modulate:a", 1.0, 0.2)
	tw.tween_interval(2.8)
	tw.tween_property(slip, "modulate:a", 0.0, 0.6)
	tw.tween_callback(func():
		_toasts.erase(slip)
		slip.queue_free()
		_layout_toasts())


func _layout_toasts() -> void:
	var y := 0.0
	for t in _toasts:
		if not is_instance_valid(t):
			continue
		var target := Vector2(-t.get_combined_minimum_size().x * 0.5, y)
		t.create_tween().tween_property(t, "position", target, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		y += t.get_combined_minimum_size().y + 6


# ---------------------------------------------------------------- input

## Mouse look runs here (before the player sees the event) so the Settings
## sensitivity applies. Example: sensitivity 2.0 turns twice as far per pixel.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and state == "play" and player and player.input_enabled \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var k := GameSettings.look_speed()
		player.rotate_y(-event.relative.x * k)
		player.head.rotate_x(-event.relative.y * k)
		player.head.rotation.x = clampf(player.head.rotation.x, deg_to_rad(-89), deg_to_rad(89))
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if settings_panel.visible:
			settings_panel.close()
		elif state == "pause":
			resume()
		elif state == "play":
			if modal_open:
				close_modal()
			else:
				open_pause()
		get_viewport().set_input_as_handled()
	elif state != "play":
		return
	elif event.is_action_pressed("museum_guide"):
		if modal_open and _modal_kind == "museum":
			close_modal()
		else:
			open_modal("museum")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("help"):
		if modal_open and _modal_kind == "help":
			close_modal()
		else:
			open_modal("help")
		get_viewport().set_input_as_handled()
	elif not modal_open and event is InputEventMouseButton and event.pressed \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- screens

func _save_exists() -> bool:
	return FileAccess.file_exists("user://dino_digger_save.json")


func show_title() -> void:
	if _skip_title_once:
		_skip_title_once = false
		_start_play(true)
		return
	state = "title"
	get_tree().paused = false
	pause_menu.visible = false
	_modal.visible = false
	modal_open = false
	_hud.visible = false
	if player:
		player.input_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	title_screen.open(_save_exists())


func _on_title_choice(action: String) -> void:
	match action:
		"new":
			if player and player.global_position.distance_to(SurfaceHub.SPAWN) > 0.5 \
					or GameData.cash > 0 or GameData.parts_mounted() > 0:
				# Returning from a game in progress: start over from a fresh world.
				_skip_title_once = true
				GameData.reset()
				get_tree().reload_current_scene()
				return
			_start_play(true)
		"continue":
			_start_play(false)
			if _main().has_method("load_game"):
				_main().load_game()
		"settings":
			settings_panel.open()
		"quit":
			get_tree().quit()


func _start_play(show_help: bool) -> void:
	title_screen.visible = false
	state = "play"
	_hud.visible = true
	if player:
		player.global_transform = player.hub.spawn_transform() if player.hub else player.global_transform
		player.head.rotation = Vector3.ZERO
		player.input_enabled = true
	if show_help:
		open_modal("help")
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func open_pause() -> void:
	if state != "play":
		return
	state = "pause"
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_prompt_box.visible = false
	pause_menu.open()


func resume() -> void:
	if state != "pause":
		return
	pause_menu.visible = false
	settings_panel.visible = false
	get_tree().paused = false
	state = "play"
	if not modal_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_pause_choice(action: String) -> void:
	match action:
		"resume":
			resume()
		"settings":
			settings_panel.open()
		"save":
			if _main().has_method("save_game"):
				_main().save_game()
			pause_menu.open()
		"load":
			resume()
			if _main().has_method("load_game"):
				_main().load_game()
		"help":
			resume()
			open_modal("help")
		"title":
			resume()
			show_title()
		"quit":
			get_tree().quit()


func _on_settings_closed() -> void:
	if state == "pause":
		pause_menu.buttons["settings"].grab_focus()
	elif state == "title":
		title_screen.buttons["settings"].grab_focus()


# ---------------------------------------------------------------- modals

func open_modal(kind: String) -> void:
	_modal_kind = kind
	modal_open = true
	_modal.visible = true
	_prompt_box.visible = false
	if player:
		player.input_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.play("ui_open", 1.0, -8.0)
	_rebuild_modal()


func close_modal() -> void:
	modal_open = false
	_modal.visible = false
	_modal_kind = ""
	if state == "title":
		# Old callers (tests) close the first window to start playing.
		title_screen.visible = false
		_hud.visible = true
		state = "play"
	if player:
		player.input_enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _rebuild_modal() -> void:
	for c in _modal_body.get_children():
		c.queue_free()
	match _modal_kind:
		"workbench":
			_build_workbench()
		"sell":
			_build_sell()
		"museum":
			_build_museum()
		"help":
			_build_help()


func _build_workbench() -> void:
	_modal_title.text = "Gus's Workshop  ·  $%d" % GameData.cash
	for key in GameData.UPGRADES:
		var u: Dictionary = GameData.UPGRADES[key]
		var row := HBoxContainer.new()
		_modal_body.add_child(row)
		var lvl: int = GameData.levels[key]
		var info := "%s  (Lv %d/%d)\n%s  Now: %s" % [u.name, lvl, u.max, u.desc, _fmt(key, GameData.upgrade_value(key))]
		if not GameData.is_maxed(key):
			info += " → %s" % _fmt(key, u.base + u.step * (lvl + 1))
		var l := _ink(row, info, 16)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b := JournalTheme.button("", 150)
		if GameData.is_maxed(key):
			b.text = "MAXED"
			b.disabled = true
		else:
			var cost := GameData.upgrade_cost(key)
			b.text = "Buy $%d" % cost
			b.disabled = GameData.cash < cost
			b.pressed.connect(GameData.try_buy.bind(key))
		row.add_child(b)
		_modal_body.add_child(HSeparator.new())


func _fmt(key: String, v: float) -> String:
	match key:
		"tank": return "%.0f units" % v
		"backpack": return "%d slots" % int(v)
		"jetpack": return "%.1fs fuel" % v
		"pickaxe": return "Pickaxe" if v >= 1.0 else "Shovel"
		"scanner": return "off" if v <= 0.0 else "%dm range" % int(v)
	return "%.1f" % v


func _build_sell() -> void:
	_modal_title.text = "Trading Post  ·  $%d" % GameData.cash
	var idx := GameData.sellable_indices()
	var total := 0
	for i in idx:
		var id: String = GameData.backpack[i]
		total += GameData.item_value(id)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		_modal_body.add_child(h)
		var dot := HudIcon.make("bone" if id.begins_with("fossil") else "dot", 18)
		dot.tint = GameData.item_color(id)
		h.add_child(dot)
		_ink(h, "%s  ·  $%d" % [GameData.item_name(id), GameData.item_value(id)], 16)
	if idx.is_empty():
		_ink(_modal_body, "Nothing to sell right now.", 16)
	var kept := GameData.backpack.size() - idx.size()
	if kept > 0:
		_ink(_modal_body, "\nKept: %d fossil part(s) your museum still needs. Mount them at a pedestal." % kept, 15, JournalTheme.GOOD)
	var b := JournalTheme.button("Sell All ($%d)" % total, 220)
	b.disabled = idx.is_empty()
	b.pressed.connect(func(): GameData.sell_all())
	_modal_body.add_child(b)


func _build_museum() -> void:
	_modal_title.text = "Museum Guide  ·  %d/5 skeletons" % GameData.museum_count()
	for s in GameData.SPECIES:
		var depth := "%.0f to %.0f m deep" % [-s.y_max, -s.y_min]
		var head := JournalTheme.heading("%s" % s.name, 20,
			JournalTheme.GOLD if GameData.species_complete(s.id) else JournalTheme.INK)
		_modal_body.add_child(head)
		_ink(_modal_body, "%s  ·  %s  ·  $%d per spare bone" % [s.rarity, depth, s.value], 14, JournalTheme.INK_SOFT)
		var parts := []
		for p in 5:
			var mark := "✔" if GameData.museum[s.id][p] else "□"
			var have := GameData.backpack.has("fossil:%s:%d" % [s.id, p])
			parts.append("%s %s%s" % [mark, s.parts[p], " (in pack)" if have and not GameData.museum[s.id][p] else ""])
		_ink(_modal_body, "    " + "   ".join(PackedStringArray(parts)), 15)
	_ink(_modal_body, "\nTip: Layer 3 (Solid Rock, ~30 m+) needs the Pickaxe or Dig Strength 3.5. The T-Rex lives near that edge.", 14, JournalTheme.GOOD)


func _build_help() -> void:
	_modal_title.text = "Field Notes · How to play"
	var t := """Dig under the camp, find buried dinosaur bones, and rebuild 5 skeletons in the museum.

• Click or hold Left Mouse to dig. Every bit of dirt you dig goes into your Dirt Tank.
  When the tank is full you can't dig until you sift it at the Sifting Shed.
• Bones and gems are hidden in all directions, not only straight down. Tunnel sideways!
• Uncover at least 60% of an item until it glows, then press [E] to collect it.
• Back at camp ([R] teleports you): sift dirt, sell spares to Rosa at the Trading Post,
  buy upgrades from Gus at the Workshop, and mount bones for Dr. Marsh in the Museum.
• Topsoil is soft. Rocks & Dirt (about 14 m down) is slow until you upgrade Dig Strength.
  Solid Rock (about 30 m down) needs the Pickaxe or Dig Strength 3.5.
• A Velociraptor skull is already sticking out of the quarry wall in front of you.

Controls: WASD move · Shift sprint · Space jump / jetpack · E use / talk · Q scan
F headlamp · R return to camp · M museum guide · H help · Esc menu · F5 save · F9 load"""
	_ink(_modal_body, t, 17).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
