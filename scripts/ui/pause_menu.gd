## Pause menu (Esc while playing). The HUD pauses the scene tree while it is
## open and reacts to `chosen`. Example: pressing "Save Game" emits
## chosen("save"); the HUD calls main.save_game(), same as F5.
class_name PauseMenu
extends Control

signal chosen(action: String)

const ITEMS := [
	["resume", "Resume"],
	["settings", "Settings"],
	["save", "Save Game  (F5)"],
	["load", "Load Game  (F9)"],
	["help", "How to Play"],
	["title", "Quit to Title"],
	["quit", "Quit to Desktop"],
]

var buttons := {}
var _subtitle: Label


func _init() -> void:
	name = "PauseMenu"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.03, 0.02, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", JournalTheme.panel(JournalTheme.PAPER, JournalTheme.LEATHER, 8, 28))
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)
	var h := JournalTheme.heading("Expedition Paused", 30)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(h)
	_subtitle = Label.new()
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.add_theme_color_override("font_color", JournalTheme.INK_SOFT)
	v.add_child(_subtitle)
	v.add_child(HSeparator.new())
	for it in ITEMS:
		var b := JournalTheme.button(it[1], 280)
		b.pressed.connect(func(): chosen.emit(it[0]))
		v.add_child(b)
		buttons[it[0]] = b


func open() -> void:
	_subtitle.text = "$%d in the cash box  ·  %d / 25 bones mounted" % [GameData.cash, GameData.parts_mounted()]
	buttons["load"].disabled = not FileAccess.file_exists("user://dino_digger_save.json")
	visible = true
	buttons["resume"].grab_focus()
	Sfx.play("ui_open", 1.0, -6.0)
