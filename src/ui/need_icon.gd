class_name NeedIcon
extends Control
## A small round icon with a ring that shows how full a need is. The ring
## turns amber, then red, and the icon gently pulses when it gets low.

var icon := "heart"
var value := 1.0
var label := ""
var _shown := 1.0
var _t := 0.0
var _tex: Texture2D


func _init(icon_name := "heart", tip := "") -> void:
	icon = icon_name
	label = tip
	tooltip_text = tip
	custom_minimum_size = Vector2(40, 40)
	_tex = Icons.get_icon(icon)
	mouse_filter = Control.MOUSE_FILTER_PASS


func _process(delta: float) -> void:
	_t += delta
	_shown = lerpf(_shown, value, clampf(delta * 5.0, 0.0, 1.0))
	queue_redraw()


func ring_color(v: float) -> Color:
	if v < Balance.NEED_CRITICAL:
		return Color(0.93, 0.36, 0.3)
	if v < Balance.NEED_LOW:
		return Color(0.98, 0.7, 0.3)
	return Color(0.45, 0.75, 0.45)


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 2.0
	draw_circle(c, r, Color(1, 1, 1, 0.55))
	draw_arc(c, r - 1.5, 0, TAU, 32, Color(0.82, 0.78, 0.72, 0.8), 3.0, true)
	var col := ring_color(_shown)
	draw_arc(c, r - 1.5, -PI * 0.5, -PI * 0.5 + TAU * clampf(_shown, 0.0, 1.0), 32, col, 3.5, true)
	var s := (r - 6.0) * 2.0
	if _shown < Balance.NEED_LOW:
		s *= 1.0 + sin(_t * 6.0) * 0.06
	if _tex:
		draw_texture_rect(_tex, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false, Color(1, 1, 1, 0.55 + 0.45 * clampf(_shown * 2.0, 0.0, 1.0)))
