class_name Hud
extends CanvasLayer
## Unobtrusive interface: a small egg-temperature pill (top left), a
## collapsible controls overview (bottom left) and short contextual hints.

var temperature: EggTemperature
var _pill: PanelContainer
var _thermo: Control
var _temp_label: Label
var _state_label: Label
var _help: PanelContainer
var _help_hint: Label
var _toast: Label
var _toast_time := 0.0
var _shown_temp := 18.0
var _help_auto_hide := 14.0


func build() -> void:
	name = "Hud"
	layer = 5
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	# --- temperature pill
	_pill = PanelContainer.new()
	_pill.add_theme_stylebox_override("panel", _panel_style(Color(0.99, 0.96, 0.9, 0.82), 22))
	_pill.position = Vector2(22, 20)
	root.add_child(_pill)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	_pill.add_child(hb)
	_thermo = Control.new()
	_thermo.custom_minimum_size = Vector2(22, 46)
	_thermo.draw.connect(_draw_thermo)
	hb.add_child(_thermo)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", -2)
	hb.add_child(vb)
	var title := Label.new()
	title.text = "EGG"
	title.add_theme_font_size_override("font_size", 11)
	title.add_theme_color_override("font_color", Color(0.55, 0.45, 0.38))
	vb.add_child(title)
	_temp_label = Label.new()
	_temp_label.add_theme_font_size_override("font_size", 24)
	_temp_label.add_theme_color_override("font_color", Color(0.3, 0.24, 0.22))
	vb.add_child(_temp_label)
	_state_label = Label.new()
	_state_label.add_theme_font_size_override("font_size", 12)
	_state_label.add_theme_color_override("font_color", Color(0.45, 0.4, 0.38))
	vb.add_child(_state_label)
	# --- controls overview
	_help = PanelContainer.new()
	_help.add_theme_stylebox_override("panel", _panel_style(Color(0.99, 0.96, 0.9, 0.85), 16))
	_help.anchor_top = 1.0
	_help.anchor_bottom = 1.0
	_help.offset_left = 22
	_help.offset_bottom = -20
	_help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(_help)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 6)
	_help.add_child(hv)
	var ht := Label.new()
	ht.text = "Controls"
	ht.add_theme_font_size_override("font_size", 15)
	ht.add_theme_color_override("font_color", Color(0.38, 0.3, 0.26))
	hv.add_child(ht)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 3)
	hv.add_child(grid)
	var rows := [
		["", "Keyboard + mouse", "Keyboard only"],
		["Walk", "W A S D", "Arrow keys"],
		["Push the egg", "walk into it", "walk into it"],
		["Rotate camera", "Right-drag / Q E", "Q  E"],
		["Tilt camera", "Right-drag", "PgUp  PgDn"],
		["Zoom", "Mouse wheel", "Z  X  (+ -)"],
		["Listen to the egg", "F", "Space"],
		["Call the egg back", "R", "R"],
		["Hide this / interface", "H  /  U", "H  /  U"],
	]
	for r in rows.size():
		for c in 3:
			var lb := Label.new()
			lb.text = rows[r][c]
			lb.add_theme_font_size_override("font_size", 12 if r > 0 else 11)
			var col := Color(0.35, 0.3, 0.28) if c > 0 else Color(0.5, 0.42, 0.36)
			if r == 0:
				col = Color(0.6, 0.5, 0.42)
			lb.add_theme_color_override("font_color", col)
			grid.add_child(lb)
	_help_hint = Label.new()
	_help_hint.text = "H  controls"
	_help_hint.add_theme_font_size_override("font_size", 12)
	_help_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	_help_hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
	_help_hint.anchor_top = 1.0
	_help_hint.anchor_bottom = 1.0
	_help_hint.offset_left = 24
	_help_hint.offset_top = -40
	_help_hint.visible = false
	root.add_child(_help_hint)
	# --- toast (small contextual messages)
	_toast = Label.new()
	_toast.anchor_left = 0.5
	_toast.anchor_right = 0.5
	_toast.anchor_top = 1.0
	_toast.anchor_bottom = 1.0
	_toast.offset_top = -70
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 16)
	_toast.add_theme_color_override("font_color", Color(1, 0.98, 0.94))
	_toast.add_theme_color_override("font_shadow_color", Color(0.2, 0.12, 0.1, 0.55))
	_toast.add_theme_constant_override("shadow_offset_x", 1)
	_toast.add_theme_constant_override("shadow_offset_y", 2)
	_toast.modulate.a = 0.0
	root.add_child(_toast)


func _panel_style(c: Color, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14
	s.content_margin_right = 16
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	s.shadow_color = Color(0.25, 0.15, 0.1, 0.18)
	s.shadow_size = 6
	s.shadow_offset = Vector2(0, 2)
	return s


static func temp_color(t: float) -> Color:
	var stops := [[0.0, Color(0.45, 0.68, 0.95)], [10.0, Color(0.55, 0.82, 0.9)], [18.0, Color(0.55, 0.78, 0.45)], [28.0, Color(0.98, 0.72, 0.3)], [38.0, Color(0.95, 0.38, 0.25)]]
	if t <= stops[0][0]:
		return stops[0][1]
	for i in stops.size() - 1:
		var a: float = stops[i][0]
		var b: float = stops[i + 1][0]
		if t <= b:
			return (stops[i][1] as Color).lerp(stops[i + 1][1], (t - a) / (b - a))
	return stops[-1][1]


func _draw_thermo() -> void:
	var c := _thermo
	var col := temp_color(_shown_temp)
	var w := 8.0
	var x := c.size.x * 0.5
	var top := 4.0
	var bulb_y := c.size.y - 10.0
	c.draw_line(Vector2(x, top), Vector2(x, bulb_y), Color(0.85, 0.8, 0.74), w + 4, true)
	c.draw_circle(Vector2(x, bulb_y), 8.0, Color(0.85, 0.8, 0.74))
	var frac := clampf((_shown_temp + 2.0) / 42.0, 0.05, 1.0)
	var fill_top := lerpf(bulb_y, top, frac)
	c.draw_line(Vector2(x, bulb_y), Vector2(x, fill_top), col, w, true)
	c.draw_circle(Vector2(x, bulb_y), 6.0, col)


func toast(text: String, seconds := 2.5) -> void:
	_toast.text = text
	_toast_time = seconds


func toggle_help() -> void:
	_help.visible = not _help.visible
	_help_hint.visible = not _help.visible
	_help_auto_hide = -1.0


func toggle_all() -> void:
	visible = not visible


func _process(delta: float) -> void:
	if temperature:
		_shown_temp = lerpf(_shown_temp, temperature.temperature, clampf(delta * 6.0, 0.0, 1.0))
		_temp_label.text = "%.1f °C" % _shown_temp
		var arrow := ""
		if temperature.trend > 0.02:
			arrow = "↑ warming"
		elif temperature.trend < -0.02:
			arrow = "↓ cooling"
		else:
			arrow = "steady"
		var where: String = temperature.influence if temperature.influence != "" else "Open air"
		_state_label.text = "%s · %s · %s" % [temperature.comfort_label(), arrow, where]
		_thermo.queue_redraw()
	if _help_auto_hide > 0.0:
		_help_auto_hide -= delta
		if _help_auto_hide <= 0.0 and _help.visible:
			_help.visible = false
			_help_hint.visible = true
	_toast_time -= delta
	_toast.modulate.a = move_toward(_toast.modulate.a, 1.0 if _toast_time > 0.0 else 0.0, delta * 3.0)
