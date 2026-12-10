class_name TravelCurtain
extends CanvasLayer
## A soft sky-coloured fade with a drifting balloon while the next place is
## built (and while flying home). Purely cosmetic.

var _rect: ColorRect
var _label: Label
var _balloon: Control
var _t := 0.0
var _tw: Tween


func build() -> void:
	name = "TravelCurtain"
	layer = 30
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.color = Color(0.72, 0.84, 0.9, 0.0)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	_balloon = Control.new()
	_balloon.set_anchors_preset(Control.PRESET_FULL_RECT)
	_balloon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_balloon.draw.connect(_draw_balloon)
	add_child(_balloon)
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_CENTER)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 30)
	_label.add_theme_color_override("font_color", Color(0.35, 0.25, 0.2))
	_label.position = Vector2(-400, 120)
	_label.custom_minimum_size = Vector2(800, 0)
	_label.modulate.a = 0.0
	_rect.add_child(_label)
	visible = false


func show_text(text: String) -> void:
	visible = true
	_label.text = text
	if _tw:
		_tw.kill()
	_tw = create_tween().set_parallel(true)
	_tw.tween_property(_rect, "color:a", 1.0, 0.7)
	_tw.tween_property(_label, "modulate:a", 1.0, 0.7)


func lift() -> void:
	if _tw:
		_tw.kill()
	_tw = create_tween().set_parallel(true)
	_tw.tween_property(_rect, "color:a", 0.0, 1.0).set_delay(0.3)
	_tw.tween_property(_label, "modulate:a", 0.0, 0.6)
	_tw.chain().tween_callback(func() -> void: visible = false)


func _process(delta: float) -> void:
	if visible:
		_t += delta
		_balloon.queue_redraw()


func _draw_balloon() -> void:
	var a := _rect.color.a
	if a <= 0.01:
		return
	var sz := _balloon.size
	var p := Vector2(sz.x * (0.3 + fposmod(_t * 0.08, 0.4)), sz.y * 0.42 + sin(_t * 2.0) * 10.0)
	_balloon.draw_circle(p, 46.0, Color(0.95, 0.55, 0.42, a))
	_balloon.draw_circle(p + Vector2(-12, -14), 14.0, Color(1, 0.8, 0.7, a * 0.6))
	_balloon.draw_line(p + Vector2(-28, 34), p + Vector2(-12, 74), Color(0.4, 0.3, 0.2, a), 2.0)
	_balloon.draw_line(p + Vector2(28, 34), p + Vector2(12, 74), Color(0.4, 0.3, 0.2, a), 2.0)
	_balloon.draw_rect(Rect2(p + Vector2(-16, 72), Vector2(32, 20)), Color(0.6, 0.42, 0.26, a))
	for i in 5:
		var cp := Vector2(fposmod(i * 263.0 - _t * 40.0, sz.x + 200.0) - 100.0, sz.y * (0.2 + 0.13 * i))
		for k in 3:
			_balloon.draw_circle(cp + Vector2(k * 26.0, sin(k) * 6.0), 22.0 + k * 4.0, Color(1, 1, 1, a * 0.7))
