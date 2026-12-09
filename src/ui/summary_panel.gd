class_name SummaryPanel
extends CanvasLayer
## Shown after the farewell: how the upbringing went, points earned, rank,
## and the always-available way to get another egg.

signal new_egg_requested

var _box: VBoxContainer
var _panel: PanelContainer


func build() -> void:
	name = "SummaryPanel"
	layer = 15
	visible = false
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel = PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.99, 0.96, 0.9, 0.95)
	st.set_corner_radius_all(26)
	st.content_margin_left = 34
	st.content_margin_right = 34
	st.content_margin_top = 24
	st.content_margin_bottom = 24
	st.shadow_color = Color(0.25, 0.15, 0.1, 0.25)
	st.shadow_size = 14
	_panel.add_theme_stylebox_override("panel", st)
	_panel.custom_minimum_size = Vector2(500, 0)
	center.add_child(_panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 6)
	_panel.add_child(_box)


func _label(text: String, size: int, col: Color, center := false) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(l)
	return l


func show_result(r: Dictionary) -> void:
	for ch in _box.get_children():
		ch.queue_free()
	_label("%s the %s" % [r["name"], r["species_name"]], 30, Color(0.42, 0.28, 0.22), true)
	_label("floated away to new adventures.", 15, Color(0.55, 0.45, 0.4), true)
	var stars := int(r["stars"])
	_label("★".repeat(stars) + "☆".repeat(5 - stars), 34, Color(0.96, 0.7, 0.3), true)
	_label("Upbringing score: %d / 100" % int(r["total"]), 18, Color(0.4, 0.3, 0.26), true)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 4)
	_box.add_child(grid)
	for b in r["breakdown"]:
		var l := Label.new()
		l.text = b["label"]
		l.add_theme_font_size_override("font_size", 14)
		l.add_theme_color_override("font_color", Color(0.48, 0.38, 0.33))
		grid.add_child(l)
		var bar := ProgressBar.new()
		bar.max_value = 1.0
		bar.value = b["value"]
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(170, 10)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.86, 0.8, 0.74)
		bg.set_corner_radius_all(5)
		var fg := StyleBoxFlat.new()
		fg.bg_color = Color(0.55, 0.78, 0.5).lerp(Color(0.98, 0.7, 0.35), 1.0 - float(b["value"]))
		fg.set_corner_radius_all(5)
		bar.add_theme_stylebox_override("background", bg)
		bar.add_theme_stylebox_override("fill", fg)
		grid.add_child(bar)
		var p := Label.new()
		p.text = "+%d" % int(b["points"])
		p.add_theme_font_size_override("font_size", 14)
		p.add_theme_color_override("font_color", Color(0.4, 0.3, 0.26))
		grid.add_child(p)
	if int(r["falls"]) > 0:
		_label("Tumbles off the edge: %d  (−%d)" % [int(r["falls"]), int(r["fall_penalty"])], 14, Color(0.62, 0.4, 0.34))
	var rank_line := "Keeper points: %d (+%d)  ·  %s" % [int(r["points"]), int(r["gained"]), r["rank"]]
	_label(rank_line, 15, Color(0.4, 0.3, 0.26), true)
	if r.get("rank_up", false):
		_label("New rank! Rarer egg patterns will appear.", 14, Color(0.75, 0.45, 0.3), true)
	if r.has("acorns_gained"):
		_label("+%d acorns for the homestead  ·  purse: %d" % [int(r["acorns_gained"]), int(r.get("acorns", 0))], 15, Color(0.62, 0.42, 0.2), true)
	_label("Pasted into the scrapbook by the cottage door.", 13, Color(0.55, 0.45, 0.4), true)
	_label(_closing_line(int(r["total"]), r["name"]), 14, Color(0.55, 0.45, 0.4), true)
	var b2 := Button.new()
	b2.text = "Continue · a new egg waits at the cart by the gate"
	b2.custom_minimum_size = Vector2(0, 46)
	b2.add_theme_font_size_override("font_size", 18)
	var n := StyleBoxFlat.new()
	n.bg_color = Color(0.98, 0.76, 0.55)
	n.set_corner_radius_all(14)
	var f := n.duplicate() as StyleBoxFlat
	f.border_color = Color(0.85, 0.5, 0.35)
	f.set_border_width_all(3)
	b2.add_theme_stylebox_override("normal", n)
	b2.add_theme_stylebox_override("hover", f)
	b2.add_theme_stylebox_override("focus", f)
	b2.add_theme_stylebox_override("pressed", f)
	b2.add_theme_color_override("font_color", Color(0.35, 0.22, 0.18))
	b2.add_theme_color_override("font_focus_color", Color(0.3, 0.18, 0.14))
	b2.add_theme_color_override("font_hover_color", Color(0.3, 0.18, 0.14))
	b2.pressed.connect(func() -> void:
		visible = false
		new_egg_requested.emit())
	_box.add_child(b2)
	visible = true
	b2.grab_focus.call_deferred()


func _closing_line(total: int, nm: String) -> String:
	if total >= 85:
		return "%s will tell everyone about the best keeper in the world." % nm
	if total >= 65:
		return "%s grew up happy and loved." % nm
	if total >= 40:
		return "A bumpy, funny, lovely time together."
	return "Every keeper learns. The next egg is waiting."
