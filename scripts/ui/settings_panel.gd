## Settings page of the journal: mouse sensitivity, master and ambience
## volume, field of view. Changes apply live; they are written to disk when
## the panel closes. Opened from the title screen and the pause menu.
class_name SettingsPanel
extends Control

signal closed

const ROWS := [
	["mouse_sensitivity", "Mouse sensitivity", 0.2, 3.0, 0.05],
	["fov", "Field of view", 60.0, 100.0, 1.0],
	["master_volume", "Master volume", 0.0, 1.0, 0.01],
	["ambience_volume", "Ambience volume", 0.0, 1.0, 0.01],
]

var sliders := {}    # key -> HSlider
var _values := {}    # key -> Label


func _init() -> void:
	name = "SettingsPanel"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.03, 0.02, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", JournalTheme.panel(JournalTheme.PAPER, JournalTheme.LEATHER, 8, 26))
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.custom_minimum_size = Vector2(620, 0)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)
	v.add_child(JournalTheme.heading("Settings", 30))
	v.add_child(HSeparator.new())
	for r in ROWS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		v.add_child(row)
		var l := Label.new()
		l.text = r[1]
		l.custom_minimum_size = Vector2(190, 0)
		row.add_child(l)
		var s := HSlider.new()
		s.min_value = r[2]
		s.max_value = r[3]
		s.step = r[4]
		s.custom_minimum_size = Vector2(260, 24)
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(s)
		var val := Label.new()
		val.custom_minimum_size = Vector2(70, 0)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(val)
		sliders[r[0]] = s
		_values[r[0]] = val
		s.value_changed.connect(_on_slider.bind(r[0]))
	v.add_child(HSeparator.new())
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 12)
	v.add_child(buttons)
	var reset := JournalTheme.button("Defaults", 140)
	reset.pressed.connect(_reset)
	buttons.add_child(reset)
	var back := JournalTheme.button("Back", 140)
	back.name = "Back"
	back.pressed.connect(close)
	buttons.add_child(back)


func open() -> void:
	for k in sliders:
		sliders[k].set_value_no_signal(GameSettings.get_value(k))
		_show_value(k)
	visible = true
	Sfx.play("ui_open", 1.1, -6.0)


func close() -> void:
	if not visible:
		return
	visible = false
	GameSettings.save_settings()
	closed.emit()


func _reset() -> void:
	for k in GameSettings.DEFAULTS:
		GameSettings.values[k] = GameSettings.DEFAULTS[k]
	GameSettings.apply()
	open()


func _on_slider(v: float, key: String) -> void:
	GameSettings.set_value(key, v)
	_show_value(key)


func _show_value(key: String) -> void:
	var v := GameSettings.get_value(key)
	match key:
		"fov": _values[key].text = "%d°" % int(v)
		"mouse_sensitivity": _values[key].text = "%.2fx" % v
		_: _values[key].text = "%d%%" % int(round(v * 100.0))
