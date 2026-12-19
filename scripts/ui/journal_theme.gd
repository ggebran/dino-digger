## "Field journal" look shared by the HUD and every menu: parchment panels,
## dark-ink text, leather-brown borders and a serif heading font.
## Fonts come from the player's own system (SystemFont), so nothing is
## shipped; if no serif font is installed Godot falls back to its default.
## Example: `root.theme = JournalTheme.make()` styles every Label and Button
## under `root`; `JournalTheme.panel()` gives a parchment StyleBox.
class_name JournalTheme
extends RefCounted

const PAPER := Color(0.94, 0.88, 0.74, 0.94)
const PAPER_DARK := Color(0.86, 0.78, 0.6, 0.96)
const INK := Color(0.2, 0.13, 0.07)
const INK_SOFT := Color(0.38, 0.28, 0.17)
const LEATHER := Color(0.42, 0.27, 0.13)
const ACCENT := Color(0.66, 0.3, 0.12)       # rust red: warnings, highlights
const GOOD := Color(0.22, 0.45, 0.2)          # field green
const GOLD := Color(0.75, 0.55, 0.12)

static var _serif: Font
static var _body: Font


static func serif() -> Font:
	if _serif == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Book Antiqua", "DejaVu Serif", "Liberation Serif", "serif"])
		f.font_weight = 700
		_serif = f
	return _serif


static func body() -> Font:
	if _body == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Segoe UI", "Helvetica Neue", "DejaVu Sans", "Noto Sans", "Liberation Sans", "sans-serif"])
		_body = f
	return _body


static func panel(bg := PAPER, border := LEATHER, radius := 6, margin := 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(2, 3)
	return sb


static func make() -> Theme:
	var t := Theme.new()
	t.default_font = body()
	t.default_font_size = 17
	t.set_color("font_color", "Label", INK)
	# Buttons look like stamped leather tabs.
	var normal := panel(Color(0.5, 0.33, 0.17), Color(0.3, 0.18, 0.08), 5, 8)
	normal.shadow_size = 2
	var hover := normal.duplicate()
	hover.bg_color = Color(0.62, 0.42, 0.2)
	var pressed := normal.duplicate()
	pressed.bg_color = Color(0.38, 0.24, 0.11)
	var disabled := normal.duplicate()
	disabled.bg_color = Color(0.55, 0.5, 0.42, 0.8)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = GOLD
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(5)
	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("disabled", "Button", disabled)
	t.set_stylebox("focus", "Button", focus)
	t.set_color("font_color", "Button", Color(1, 0.95, 0.85))
	t.set_color("font_hover_color", "Button", Color(1, 1, 0.9))
	t.set_color("font_pressed_color", "Button", Color(0.95, 0.88, 0.7))
	t.set_color("font_disabled_color", "Button", Color(0.3, 0.26, 0.2))
	t.set_color("font_focus_color", "Button", Color(1, 1, 0.9))
	t.set_font_size("font_size", "Button", 18)
	t.set_stylebox("panel", "PanelContainer", panel())
	# Sliders: ink line with a brass knob.
	var groove := StyleBoxFlat.new()
	groove.bg_color = Color(0.55, 0.45, 0.3)
	groove.content_margin_top = 3
	groove.content_margin_bottom = 3
	groove.set_corner_radius_all(3)
	var filled := groove.duplicate()
	filled.bg_color = LEATHER
	t.set_stylebox("slider", "HSlider", groove)
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)
	t.set_icon("grabber", "HSlider", _knob(GOLD))
	t.set_icon("grabber_highlight", "HSlider", _knob(Color(0.9, 0.7, 0.2)))
	var sep := StyleBoxLine.new()
	sep.color = Color(0.45, 0.32, 0.18, 0.5)
	sep.thickness = 1
	t.set_stylebox("separator", "HSeparator", sep)
	return t


static func heading(text: String, size := 26, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", serif())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func _knob(c: Color) -> ImageTexture:
	var img := Image.create(18, 18, false, Image.FORMAT_RGBA8)
	for y in 18:
		for x in 18:
			var d := Vector2(x - 8.5, y - 8.5).length()
			if d <= 8.5:
				img.set_pixel(x, y, c.darkened(0.35) if d > 6.5 else c)
	return ImageTexture.create_from_image(img)


## Button that plays the journal UI sounds.
static func button(text: String, min_w := 240.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 42)
	b.mouse_entered.connect(func(): Sfx.play("ui_hover", 1.0, -10.0))
	b.pressed.connect(func(): Sfx.play("ui_click", 1.0, -4.0))
	return b
