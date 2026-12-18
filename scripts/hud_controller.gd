## HUD and menus, all built in code.
## Live HUD: cash, depth/layer, tool stats, Dirt Tank and Jetpack bars,
## scanner bar, museum count, backpack list, hover prompt and toasts.
## Modal windows: Upgrade Workbench, Sell Box, Museum Guide and Help.
## While a window is open the mouse is freed and the player can't move.
class_name HudController
extends CanvasLayer

var player: PlayerController
var world: VoxelWorld

var modal_open := false
var _modal: PanelContainer
var _modal_title: Label
var _modal_body: VBoxContainer
var _modal_kind := ""

var _stats: Label
var _tank_bar: ProgressBar
var _tank_label: Label
var _jet_bar: ProgressBar
var _scan_bar: ProgressBar
var _scan_label: Label
var _backpack: Label
var _prompt: Label
var _toasts: VBoxContainer
var _click_hint: Label


func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# --- top-left stats panel
	var left := _panel(root, Vector2(16, 16), Vector2(330, 0))
	var lv := VBoxContainer.new()
	left.add_child(lv)
	_stats = _text(lv, "", 18)
	_tank_label = _text(lv, "Dirt Tank", 15)
	_tank_bar = _bar(lv, Color(0.6, 0.42, 0.25))
	_text(lv, "Jetpack", 15)
	_jet_bar = _bar(lv, Color(0.3, 0.7, 1.0))
	_scan_label = _text(lv, "Scanner: not owned", 15)
	_scan_bar = _bar(lv, Color(0.4, 1.0, 0.5))

	# --- top-right backpack panel
	var right := _panel(root, Vector2(0, 16), Vector2(300, 0))
	right.anchor_left = 1.0
	right.anchor_right = 1.0
	right.offset_left = -316
	right.offset_right = -16
	_backpack = _text(right, "", 15)

	# --- crosshair + hover prompt
	var cross := _text(root, "+", 26)
	_center(cross, 40, 40, 0)
	cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cross.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt = _text(root, "", 20)
	_prompt.anchor_left = 0.5
	_prompt.anchor_right = 0.5
	_prompt.anchor_top = 0.5
	_prompt.anchor_bottom = 0.5
	_prompt.offset_left = -400
	_prompt.offset_right = 400
	_prompt.offset_top = 40
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	# --- toasts (top centre)
	_toasts = VBoxContainer.new()
	_toasts.anchor_left = 0.5
	_toasts.anchor_right = 0.5
	_toasts.offset_left = -360
	_toasts.offset_right = 360
	_toasts.offset_top = 16
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toasts)

	# --- bottom controls line
	var help := _text(root, "WASD move · Shift sprint · Space jump/jetpack · Left mouse dig (hold to keep digging) · E interact · Q scan · F headlamp · R return to camp · M museum guide · H help · F5 save · F9 load · Esc mouse", 13)
	help.anchor_top = 1.0
	help.anchor_bottom = 1.0
	help.anchor_right = 1.0
	help.offset_top = -28
	help.offset_left = 16
	help.modulate = Color(1, 1, 1, 0.75)

	_click_hint = _text(root, "Click to play", 28)
	_center(_click_hint, 400, 40, 90)
	_click_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	# --- modal window
	_modal = PanelContainer.new()
	_modal.set_anchors_preset(Control.PRESET_CENTER)
	_modal.custom_minimum_size = Vector2(760, 520)
	_modal.offset_left = -380
	_modal.offset_top = -260
	_modal.offset_right = 380
	_modal.offset_bottom = 260
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.08, 0.06, 0.95)
	sb.border_color = Color(0.85, 0.65, 0.35)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(18)
	_modal.add_theme_stylebox_override("panel", sb)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 10)
	_modal.add_child(mv)
	var head := HBoxContainer.new()
	mv.add_child(head)
	_modal_title = _text(head, "", 26)
	_modal_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var close := Button.new()
	close.text = "Close [Esc]"
	close.pressed.connect(close_modal)
	head.add_child(close)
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

	GameData.changed.connect(_on_changed)
	GameData.toast.connect(show_toast)
	_on_changed()


# ---------------------------------------------------------------- widgets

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

func _panel(parent: Control, pos: Vector2, min_size: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.position = pos
	p.custom_minimum_size = min_size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.45)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p


func _text(parent: Control, t: String, size: int) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _bar(parent: Control, c: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(300, 14)
	b.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = c
	b.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.15, 0.15, 0.15, 0.8)
	b.add_theme_stylebox_override("background", bg)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(b)
	return b


# ---------------------------------------------------------------- live HUD

func _process(_delta: float) -> void:
	_click_hint.visible = not modal_open and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
	if player == null:
		return
	var y := player.global_position.y - 0.85
	var layer_name := "Surface"
	if y < -1.0 and world != null:
		var m := world.material_at(player.global_position + Vector3(0, -1.2, 0))
		if m == GameData.MAT_AIR:
			m = world.material_at(player.global_position + Vector3(0, -2.2, 0))
		if GameData.MATERIALS.has(m):
			layer_name = "Layer %d · %s" % [GameData.MATERIALS[m].layer, GameData.MATERIALS[m].name]
	var tool := "Pickaxe" if GameData.tool_tier() >= 1 else "Shovel"
	_stats.text = "$%d\nDepth: %.1f m  (%s)\nTool: %s · Strength %.1f · Radius %.1f\nMuseum: %d/5 skeletons · %d/25 bones" % [
		GameData.cash, maxf(-y, 0.0), layer_name, tool, GameData.dig_strength(), GameData.dig_radius(),
		GameData.museum_count(), GameData.parts_mounted()]
	_jet_bar.value = 100.0 * GameData.jet_fuel / GameData.jet_capacity()
	var r := player.scanner_reading
	if GameData.levels["scanner"] <= 0:
		_scan_label.text = "Scanner: not owned"
		_scan_bar.value = 0
	elif r.is_empty():
		_scan_label.text = "Scanner: press [Q] to ping (%dm)" % int(GameData.scanner_range())
		_scan_bar.value = 0
	else:
		var fade := clampf(1.0 - (r.age - 4.0) / 2.0, 0.0, 1.0)
		_scan_label.text = "Scanner: " + String(r.text)
		_scan_bar.value = 100.0 * r.strength * fade


func _on_changed() -> void:
	var cap := GameData.tank_capacity()
	_tank_bar.max_value = cap
	_tank_bar.value = GameData.tank_total()
	_tank_label.text = "Dirt Tank  %.0f / %.0f%s" % [GameData.tank_total(), cap,
		"  FULL: sift it at camp" if GameData.tank_full() else ""]
	var lines: PackedStringArray = ["Backpack  %d / %d" % [GameData.backpack.size(), GameData.backpack_slots()]]
	var counts := {}
	for id in GameData.backpack:
		counts[id] = counts.get(id, 0) + 1
	for id in counts:
		var n: int = counts[id]
		lines.append("• %s%s" % [GameData.item_name(id), " x%d" % n if n > 1 else ""])
	if GameData.backpack.is_empty():
		lines.append("(empty)")
	_backpack.text = "\n".join(lines)
	if modal_open:
		_rebuild_modal()


func set_prompt(text: String) -> void:
	_prompt.text = text


func show_toast(text: String, color := Color.WHITE) -> void:
	var l := _text(_toasts, text, 20)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.modulate = color
	while _toasts.get_child_count() > 5:
		_toasts.get_child(0).free()
	var tw := create_tween()
	tw.tween_interval(2.5)
	tw.tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)


# ---------------------------------------------------------------- modals

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if modal_open:
			close_modal()
		else:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_viewport().set_input_as_handled()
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


func open_modal(kind: String) -> void:
	_modal_kind = kind
	modal_open = true
	_modal.visible = true
	if player:
		player.input_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_rebuild_modal()


func close_modal() -> void:
	modal_open = false
	_modal.visible = false
	_modal_kind = ""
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
	_modal_title.text = "Upgrade Workbench  ·  $%d" % GameData.cash
	for key in GameData.UPGRADES:
		var u: Dictionary = GameData.UPGRADES[key]
		var row := HBoxContainer.new()
		_modal_body.add_child(row)
		var lvl: int = GameData.levels[key]
		var info := "%s  (Lv %d/%d)\n%s  Now: %s" % [u.name, lvl, u.max, u.desc, _fmt(key, GameData.upgrade_value(key))]
		if not GameData.is_maxed(key):
			info += " → %s" % _fmt(key, u.base + u.step * (lvl + 1))
		var l := _text(row, info, 16)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b := Button.new()
		b.custom_minimum_size = Vector2(150, 0)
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
	_modal_title.text = "Sell Box  ·  $%d" % GameData.cash
	var idx := GameData.sellable_indices()
	var total := 0
	for i in idx:
		var id: String = GameData.backpack[i]
		total += GameData.item_value(id)
		_text(_modal_body, "• %s  ·  $%d" % [GameData.item_name(id), GameData.item_value(id)], 16)
	if idx.is_empty():
		_text(_modal_body, "Nothing to sell right now.", 16)
	var kept := GameData.backpack.size() - idx.size()
	if kept > 0:
		_text(_modal_body, "\nKept: %d fossil part(s) your museum still needs. Mount them at a pedestal." % kept, 15).modulate = Color(0.8, 0.9, 1.0)
	var b := Button.new()
	b.text = "Sell All ($%d)" % total
	b.disabled = idx.is_empty()
	b.custom_minimum_size = Vector2(220, 40)
	b.pressed.connect(func(): GameData.sell_all())
	_modal_body.add_child(b)


func _build_museum() -> void:
	_modal_title.text = "Museum Guide  ·  %d/5 skeletons" % GameData.museum_count()
	for s in GameData.SPECIES:
		var depth := "%.0f to %.0f m deep" % [-s.y_max, -s.y_min]
		var head := _text(_modal_body, "%s  (%s · %s · $%d per spare bone)" % [s.name, s.rarity, depth, s.value], 18)
		head.modulate = Color.GOLD if GameData.species_complete(s.id) else Color.WHITE
		var parts := []
		for p in 5:
			var mark := "✔" if GameData.museum[s.id][p] else "□"
			var have := GameData.backpack.has("fossil:%s:%d" % [s.id, p])
			parts.append("%s %s%s" % [mark, s.parts[p], " (in pack)" if have and not GameData.museum[s.id][p] else ""])
		_text(_modal_body, "    " + "   ".join(PackedStringArray(parts)), 15)
	_text(_modal_body, "\nTip: Layer 3 (Solid Rock, ~30 m+) needs the Pickaxe or Dig Strength 3.5. The T-Rex lives near that edge.", 14).modulate = Color(0.8, 0.9, 1.0)


func _build_help() -> void:
	_modal_title.text = "Dino Digger · How to play"
	var t := """Dig under the camp, find buried dinosaur bones, and rebuild 5 skeletons in your museum.

• Click or hold Left Mouse to dig. Every bit of dirt you dig goes into your Dirt Tank.
  When the tank is full you can't dig until you sift it at camp.
• Bones and gems are hidden in all directions, not only straight down. Tunnel sideways!
• Uncover at least 60% of an item until it glows, then press [E] to collect it.
• Return to camp ([R] teleports you): sift dirt for loot, sell spares, buy upgrades.
• Topsoil is soft. Rocks & Dirt (about 14 m down) is slow until you upgrade Dig Strength.
  Solid Rock (about 30 m down) needs the Pickaxe or Dig Strength 3.5.
• A Velociraptor skull is already sticking out of the quarry wall in front of you.

Press [Esc] or Close to start. [H] shows this again."""
	_text(_modal_body, t, 17).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
