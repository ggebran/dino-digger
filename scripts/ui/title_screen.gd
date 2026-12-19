## Title screen shown over the live camp at launch. The 3D world keeps
## running behind it (the HUD slowly pans the camera for a panorama), so the
## first thing the player sees is the dig site itself, not a black screen.
## Emits `chosen` with "new", "continue", "settings" or "quit".
class_name TitleScreen
extends Control

signal chosen(action: String)

var buttons := {}


func _init() -> void:
	name = "TitleScreen"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	# Warm vignette so the camp reads as a backdrop and the text pops.
	var grad := Gradient.new()
	grad.set_color(0, Color(0.1, 0.06, 0.02, 0.05))
	grad.set_color(1, Color(0.08, 0.04, 0.01, 0.85))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.45)
	tex.fill_to = Vector2(1.15, 1.1)
	var vig := TextureRect.new()
	vig.texture = tex
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vig)

	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 8)
	add_child(col)

	var title := JournalTheme.heading("DINO DIGGER", 88, Color(0.98, 0.9, 0.7))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_outline_color", Color(0.25, 0.13, 0.04))
	title.add_theme_constant_override("outline_size", 14)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	title.add_theme_constant_override("shadow_offset_y", 6)
	col.add_child(title)
	var sub := JournalTheme.heading("~  Field Journal of a Fossil Expedition  ~", 24, Color(0.95, 0.85, 0.65))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0.03))
	sub.add_theme_constant_override("outline_size", 6)
	col.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 26)
	col.add_child(gap)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", JournalTheme.panel(JournalTheme.PAPER, JournalTheme.LEATHER, 8, 22))
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)
	for it in [["new", "New Expedition"], ["continue", "Continue Expedition"],
			["settings", "Settings"], ["quit", "Quit"]]:
		var b := JournalTheme.button(it[1], 300)
		b.pressed.connect(func(): chosen.emit(it[0]))
		v.add_child(b)
		buttons[it[0]] = b

	var foot := Label.new()
	foot.text = "Dig carefully. Every bone tells a story."
	foot.add_theme_color_override("font_color", Color(0.95, 0.88, 0.72, 0.8))
	foot.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02))
	foot.add_theme_constant_override("outline_size", 4)
	foot.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	foot.grow_horizontal = Control.GROW_DIRECTION_BOTH
	foot.offset_top = -48
	foot.offset_bottom = -20
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(foot)


func open(save_exists: bool) -> void:
	buttons["continue"].disabled = not save_exists
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.6)
	(buttons["continue"] if save_exists else buttons["new"]).grab_focus()
