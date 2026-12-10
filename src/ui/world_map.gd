class_name WorldMap
extends CanvasLayer
## The expedition map at the balloon station: a hand-drawn parchment with
## the homestead in the middle and the four destinations around it.
## Known places show their name and how often you've been; mysterious ones
## are drifting clouds with a hint. Keyboard: arrows/Tab pick, Enter flies,
## C toggles taking the creature along, Esc closes. `fly` goes through the
## host in LAN play.

signal fly(dest: String, bring: bool)

var collection: Collection
var can_bring := false
var bring_name := ""
var bring_why := ""
var allow_travel := true
var _root: Control
var _canvas: Control
var _buttons := {}
var _bring: CheckButton
var _info: Label
var _sel := ""
var _t := 0.0


func build(c: Collection) -> void:
	name = "WorldMap"
	layer = 16
	collection = c
	visible = false
	_root = CenterContainer.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.96, 0.9, 0.76, 0.98)
	st.set_corner_radius_all(22)
	st.border_color = Color(0.62, 0.45, 0.3)
	st.set_border_width_all(3)
	st.content_margin_left = 22
	st.content_margin_right = 22
	st.content_margin_top = 16
	st.content_margin_bottom = 16
	st.shadow_color = Color(0.25, 0.15, 0.1, 0.3)
	st.shadow_size = 16
	panel.add_theme_stylebox_override("panel", st)
	_root.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)
	var title := Label.new()
	title.text = "Expedition map"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.42, 0.26, 0.18))
	vb.add_child(title)
	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(760, 400)
	_canvas.draw.connect(_draw_map)
	vb.add_child(_canvas)
	for id: String in Destinations.IDS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(170, 40)
		b.focus_entered.connect(_select.bind(id))
		b.mouse_entered.connect(_select.bind(id))
		b.pressed.connect(_go.bind(id))
		_canvas.add_child(b)
		_buttons[id] = b
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(760, 54)
	_info.add_theme_font_size_override("font_size", 14)
	_info.add_theme_color_override("font_color", Color(0.38, 0.28, 0.2))
	vb.add_child(_info)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	vb.add_child(row)
	_bring = CheckButton.new()
	_bring.add_theme_color_override("font_color", Color(0.38, 0.28, 0.2))
	row.add_child(_bring)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	var close_btn := Button.new()
	close_btn.text = "Close (Esc)"
	close_btn.pressed.connect(close)
	row.add_child(close_btn)


func open() -> void:
	visible = true
	refresh()
	var first := ""
	for id: String in Destinations.IDS:
		if collection.is_unlocked(id):
			first = id
			break
	if first != "":
		(_buttons[first] as Button).grab_focus.call_deferred()


func close() -> void:
	visible = false


func refresh() -> void:
	var sz := _canvas.custom_minimum_size
	for id: String in Destinations.IDS:
		var b: Button = _buttons[id]
		var known := collection.is_unlocked(id)
		var info := Destinations.info(id)
		var v := int(collection.visited.get(id, 0))
		b.text = (str(info["name"]) + ("\n%d visit%s" % [v, "" if v == 1 else "s"] if v > 0 else "\nnot yet visited")) if known else "? ? ?\nmysterious"
		b.disabled = not known
		var mp: Vector2 = info["map"]
		b.position = Vector2(mp.x * sz.x, mp.y * sz.y + 30.0) - Vector2(85, 20)
		b.custom_minimum_size = Vector2(170, 46)
	_bring.text = ("Bring %s along (C)" % bring_name) if can_bring else bring_why
	_bring.disabled = not can_bring
	if not can_bring:
		_bring.button_pressed = false
	_select(_sel if _sel != "" else "woods")
	_canvas.queue_redraw()


func _select(id: String) -> void:
	_sel = id
	var info := Destinations.info(id)
	if collection.is_unlocked(id):
		_info.text = "%s — %s%s" % [info["name"], info["blurb"], "" if allow_travel else "\n(The balloon can only leave while nothing urgent is happening at home.)"]
	else:
		_info.text = "Somewhere mysterious. %s %s" % [info["hint"], info["unlock"]]
	_canvas.queue_redraw()


func _go(id: String) -> void:
	if not collection.is_unlocked(id) or not allow_travel:
		return
	close()
	fly.emit(id, _bring.button_pressed and can_bring)


func _process(delta: float) -> void:
	if visible:
		_t += delta
		_canvas.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("menu") or event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_C and can_bring:
		_bring.button_pressed = not _bring.button_pressed
		get_viewport().set_input_as_handled()


func _draw_map() -> void:
	var c := _canvas
	var sz := c.custom_minimum_size
	# parchment sea and soft border
	c.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.78, 0.86, 0.84))
	for i in 40:
		var y := fposmod(i * 37.0 + _t * 3.0, sz.y)
		c.draw_line(Vector2(fposmod(i * 91.0, sz.x), y), Vector2(fposmod(i * 91.0, sz.x) + 18.0, y), Color(1, 1, 1, 0.35), 1.5)
	var home := Vector2(0.5, 0.62) * sz
	for id: String in Destinations.IDS:
		var info := Destinations.info(id)
		var p: Vector2 = (info["map"] as Vector2) * sz + Vector2(0, 30)
		var known := collection.is_unlocked(id)
		# dotted balloon route
		var n := 18
		for k in n:
			if k % 2 == 0:
				var a := home.lerp(p, float(k) / n)
				var b := home.lerp(p, float(k + 1) / n)
				var lift := Vector2(0, -sin(float(k) / n * PI) * 30.0)
				var lift2 := Vector2(0, -sin(float(k + 1) / n * PI) * 30.0)
				c.draw_line(a + lift, b + lift2, Color(0.5, 0.36, 0.26, 0.7 if known else 0.25), 2.0)
		var col: Color = info["icon"]
		_blob(p, 62.0, col.lightened(0.2) if known else Color(0.85, 0.85, 0.85), 0.0)
		_blob(p + Vector2(0, 6), 50.0, col if known else Color(0.75, 0.76, 0.78), 1.0)
		if not known:
			for k in 6:
				var a := TAU * k / 6.0 + _t * 0.2
				c.draw_circle(p + Vector2(cos(a) * 42.0, sin(a) * 22.0 - 6.0), 22.0, Color(1, 1, 1, 0.75))
		if id == _sel:
			c.draw_arc(p + Vector2(0, 4), 70.0 + sin(_t * 3.0) * 3.0, 0, TAU, 40, Color(0.85, 0.55, 0.2, 0.9), 3.0)
	# the homestead with its little balloon
	_blob(home, 52.0, Color(0.55, 0.72, 0.38), 2.0)
	c.draw_rect(Rect2(home + Vector2(-12, -12), Vector2(24, 16)), Color(0.95, 0.88, 0.75))
	c.draw_colored_polygon(PackedVector2Array([home + Vector2(-16, -12), home + Vector2(0, -26), home + Vector2(16, -12)]), Color(0.78, 0.36, 0.28))
	var bp := home + Vector2(34, -40 + sin(_t * 1.5) * 4.0)
	c.draw_circle(bp, 13.0, Color(0.95, 0.55, 0.4))
	c.draw_line(bp + Vector2(-8, 8), bp + Vector2(-4, 22), Color(0.4, 0.3, 0.2), 1.5)
	c.draw_line(bp + Vector2(8, 8), bp + Vector2(4, 22), Color(0.4, 0.3, 0.2), 1.5)
	c.draw_rect(Rect2(bp + Vector2(-6, 21), Vector2(12, 8)), Color(0.6, 0.42, 0.26))
	c.draw_string(ThemeDB.fallback_font, home + Vector2(-40, 66), "Homestead", HORIZONTAL_ALIGNMENT_CENTER, 80, 14, Color(0.35, 0.25, 0.18))


func _blob(p: Vector2, r: float, col: Color, seed_v: float) -> void:
	var pts := PackedVector2Array()
	for k in 24:
		var a := TAU * k / 24.0
		var rr := r * (1.0 + 0.12 * sin(a * 3.0 + seed_v * 2.0) + 0.06 * sin(a * 5.0 + seed_v))
		pts.append(p + Vector2(cos(a) * rr, sin(a) * rr * 0.62))
	_canvas.draw_colored_polygon(pts, col)
