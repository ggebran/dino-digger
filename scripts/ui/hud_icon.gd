## Small ink-drawn HUD icons, drawn with Control._draw so no image files are
## needed. Example: HudIcon.make("coin") gives a 24 px gold coin; set
## `kind = "pickaxe"` later to swap the picture.
class_name HudIcon
extends Control

var kind := "coin":
	set(v):
		kind = v
		queue_redraw()
var tint := Color.WHITE:
	set(v):
		tint = v
		queue_redraw()

const INK := Color(0.2, 0.13, 0.07)


static func make(k: String, px := 24.0) -> HudIcon:
	var i := HudIcon.new()
	i.kind = k
	i.custom_minimum_size = Vector2(px, px)
	i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return i


func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := size * 0.5
	var w := maxf(s * 0.08, 1.5)
	match kind:
		"coin":
			draw_circle(c, s * 0.44, INK)
			draw_circle(c, s * 0.38, Color(0.93, 0.72, 0.2))
			draw_circle(c, s * 0.26, Color(0.82, 0.58, 0.12))
			draw_line(c + Vector2(0, -s * 0.18), c + Vector2(0, s * 0.18), INK, w)
		"depth":
			draw_line(c + Vector2(-s * 0.4, -s * 0.3), c + Vector2(s * 0.4, -s * 0.3), Color(0.3, 0.5, 0.2), w * 1.5)
			draw_line(c + Vector2(0, -s * 0.2), c + Vector2(0, s * 0.3), INK, w)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.2, s * 0.15), c + Vector2(s * 0.2, s * 0.15), c + Vector2(0, s * 0.42)]), INK)
		"shovel":
			draw_line(c + Vector2(-s * 0.35, -s * 0.35), c + Vector2(s * 0.1, s * 0.1), Color(0.5, 0.33, 0.15), w * 1.4)
			draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.02, s * 0.12), c + Vector2(s * 0.12, s * 0.02), c + Vector2(s * 0.42, s * 0.3), c + Vector2(s * 0.3, s * 0.42)]), Color(0.45, 0.47, 0.5))
		"pickaxe":
			draw_line(c + Vector2(-s * 0.3, s * 0.4), c + Vector2(s * 0.15, -s * 0.2), Color(0.5, 0.33, 0.15), w * 1.4)
			draw_polyline(PackedVector2Array([c + Vector2(-s * 0.25, -s * 0.3), c + Vector2(s * 0.12, -s * 0.28), c + Vector2(s * 0.42, s * 0.05)]), Color(0.42, 0.44, 0.48), w * 1.8)
		"bone":
			var bone := Color(0.97, 0.93, 0.8)
			var a := c + Vector2(-s * 0.28, s * 0.28)
			var b := c + Vector2(s * 0.28, -s * 0.28)
			draw_line(a, b, INK, w * 3.2)
			for p in [a, b]:
				for o in [Vector2(-s * 0.08, -s * 0.08), Vector2(s * 0.08, s * 0.08)]:
					draw_circle(p + Vector2(o.x, -o.y), s * 0.12, INK)
					draw_circle(p + Vector2(o.x, -o.y), s * 0.08, bone)
			draw_line(a, b, bone, w * 1.8)
		"tank":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.36, -s * 0.3), c + Vector2(s * 0.36, -s * 0.3), c + Vector2(s * 0.26, s * 0.4), c + Vector2(-s * 0.26, s * 0.4)]), INK)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.28, -s * 0.05), c + Vector2(s * 0.28, -s * 0.05), c + Vector2(s * 0.21, s * 0.32), c + Vector2(-s * 0.21, s * 0.32)]), Color(0.55, 0.38, 0.22))
			draw_arc(c + Vector2(0, -s * 0.3), s * 0.3, PI, TAU, 12, INK, w)
		"jet":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 0.45), c + Vector2(s * 0.28, s * 0.1), c + Vector2(0, s * 0.45), c + Vector2(-s * 0.28, s * 0.1)]), Color(0.9, 0.45, 0.1))
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 0.15), c + Vector2(s * 0.13, s * 0.15), c + Vector2(0, s * 0.35), c + Vector2(-s * 0.13, s * 0.15)]), Color(1, 0.85, 0.35))
		"radar":
			draw_arc(c, s * 0.42, 0, TAU, 24, INK, w)
			draw_arc(c, s * 0.25, 0, TAU, 18, INK, w * 0.7)
			draw_line(c, c + Vector2(s * 0.3, -s * 0.3), Color(0.2, 0.55, 0.25), w * 1.3)
			draw_circle(c + Vector2(-s * 0.12, s * 0.18), s * 0.06, Color(0.2, 0.55, 0.25))
		"pack":
			draw_rect(Rect2(c + Vector2(-s * 0.32, -s * 0.22), Vector2(s * 0.64, s * 0.62)), Color(0.5, 0.36, 0.18))
			draw_rect(Rect2(c + Vector2(-s * 0.32, -s * 0.22), Vector2(s * 0.64, s * 0.62)), INK, false, w)
			draw_rect(Rect2(c + Vector2(-s * 0.32, -s * 0.22), Vector2(s * 0.64, s * 0.22)), Color(0.4, 0.27, 0.12))
			draw_arc(c + Vector2(0, -s * 0.22), s * 0.16, PI, TAU, 10, INK, w)
		"dot":
			draw_circle(c, s * 0.36, INK)
			draw_circle(c, s * 0.28, tint)
		"sun":
			for i in 8:
				var a := TAU * i / 8.0
				draw_line(c + Vector2(cos(a), sin(a)) * s * 0.3, c + Vector2(cos(a), sin(a)) * s * 0.45, Color(0.85, 0.55, 0.1), w)
			draw_circle(c, s * 0.24, Color(0.95, 0.7, 0.15))
		"moon":
			draw_circle(c, s * 0.36, Color(0.3, 0.35, 0.55))
			draw_circle(c + Vector2(s * 0.14, -s * 0.1), s * 0.3, JournalTheme.PAPER)
		"cross":
			draw_circle(c, 3.0, Color(0, 0, 0, 0.6))
			draw_circle(c, 1.8, Color(1, 0.97, 0.88))
