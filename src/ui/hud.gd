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
# Milestone 002: egg and creature cards, queued messages, guidance
var egg: Egg
var creature: Creature
var hints_enabled := true
var _egg_card: VBoxContainer
var _inc_bar: ProgressBar
var _inc_label: Label
var _egg_icons := {}
var _egg_reason: Label
var _creature_card: PanelContainer
var _c_title: Label
var _c_sub: Label
var _c_growth: ProgressBar
var _need_icons := {}
var _hint: Label
var _hint_time := 0.0
var _queue: Array = []
var _status: VBoxContainer
var _status_lines := {}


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
		["Walk / push the egg", "W A S D", "Arrow keys"],
		["Use / interact", "E", "Enter"],
		["Put down / throw", "Q", "Right Shift"],
		["Pet / listen", "F", "Space"],
		["Come · Stay · Bed", "1 · 2 · 3", "1 · 2 · 3"],
		["Rotate camera", "Right-drag", ",  ."],
		["Tilt / zoom", "Right-drag / wheel", "PgUp PgDn / Z X"],
		["Call the egg back", "R", "R"],
		["Map · bag & errands · fly home", "M · B · G G", "M · B · G G"],
		["Menu · help · interface", "Esc · H · U", "Esc · H · U"],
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
	_build_cards(root)
	# --- status column, top right: coins, connection, playtest speed, weather
	_status = VBoxContainer.new()
	_status.anchor_left = 1.0
	_status.anchor_right = 1.0
	_status.offset_right = -22
	_status.offset_top = 18
	_status.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_status.add_theme_constant_override("separation", 6)
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_status)


func _small(text: String, size := 12, col := Color(0.45, 0.4, 0.38)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _bar(col: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(150, 8)
	b.max_value = 1.0
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.85, 0.8, 0.74, 0.8)
	bg.set_corner_radius_all(4)
	var fg := StyleBoxFlat.new()
	fg.bg_color = col
	fg.set_corner_radius_all(4)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	return b


func _build_cards(root: Control) -> void:
	# egg card, inside the temperature pill
	var pill_box: HBoxContainer = _pill.get_child(0)
	_egg_card = VBoxContainer.new()
	_egg_card.add_theme_constant_override("separation", 2)
	var sep := VSeparator.new()
	pill_box.add_child(sep)
	pill_box.add_child(_egg_card)
	_egg_card.add_child(_small("INCUBATION", 11, Color(0.55, 0.45, 0.38)))
	_inc_bar = _bar(Color(0.98, 0.72, 0.45))
	_egg_card.add_child(_inc_bar)
	_inc_label = _small("", 13, Color(0.3, 0.24, 0.22))
	_egg_card.add_child(_inc_label)
	var icons := HBoxContainer.new()
	icons.add_theme_constant_override("separation", 4)
	_egg_card.add_child(icons)
	for k in [["nutrition", "Nourishment: tuck veg or a meal against the shell"], ["comfort", "Comfort: the nest, company and listening help"]]:
		var ic := NeedIcon.new(k[0], k[1])
		ic.custom_minimum_size = Vector2(30, 30)
		icons.add_child(ic)
		_egg_icons[k[0]] = ic
	_egg_reason = _small("", 12, Color(0.62, 0.38, 0.3))
	icons.add_child(_egg_reason)
	# creature card
	_creature_card = PanelContainer.new()
	_creature_card.add_theme_stylebox_override("panel", _panel_style(Color(0.99, 0.96, 0.9, 0.82), 22))
	_creature_card.position = Vector2(22, 20)
	_creature_card.visible = false
	root.add_child(_creature_card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 3)
	_creature_card.add_child(cv)
	_c_title = _small("", 20, Color(0.3, 0.24, 0.22))
	cv.add_child(_c_title)
	_c_sub = _small("", 12)
	cv.add_child(_c_sub)
	_c_growth = _bar(Color(0.55, 0.78, 0.5))
	_c_growth.custom_minimum_size = Vector2(250, 7)
	cv.add_child(_c_growth)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	cv.add_child(row)
	var tips := {"hunger": "Food: harvest veg, cook, fill the bowl", "thirst": "Water: draw water at the well, fill the trough", "rest": "Rest: a clean bed helps (3 = Bed)", "clean": "Clean: brush or wash it", "happy": "Happiness: play, pet, keep needs met", "trust": "Trust: gentle care and affection, over time"}
	var icon_names := {"hunger": "hunger", "thirst": "thirst", "rest": "rest", "clean": "clean", "happy": "happy", "trust": "trust"}
	for n in CreatureNeeds.NAMES:
		var ic := NeedIcon.new(icon_names[n], tips[n])
		row.add_child(ic)
		_need_icons[n] = ic
	# guidance hint, top centre
	_hint = Label.new()
	_hint.anchor_left = 0.5
	_hint.anchor_right = 0.5
	_hint.offset_top = 22
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 14)
	_hint.add_theme_color_override("font_color", Color(1, 0.98, 0.92))
	_hint.add_theme_color_override("font_shadow_color", Color(0.2, 0.12, 0.1, 0.6))
	_hint.add_theme_constant_override("shadow_offset_y", 1)
	_hint.modulate.a = 0.0
	root.add_child(_hint)


## A gentle tip at the top of the screen.
func hint(text: String, seconds := 7.0) -> void:
	if not hints_enabled:
		return
	_hint.text = text
	_hint_time = seconds


static func format_eta(sec: float) -> String:
	if sec < 0.0:
		return "paused"
	if sec < 60.0:
		return "any moment now"
	var m := int(round(sec / 60.0))
	return "about %d min" % m


func _update_cards() -> void:
	var has_egg := egg != null and is_instance_valid(egg)
	_pill.visible = has_egg
	if has_egg:
		var inc := egg.incubation
		_inc_bar.value = inc.progress
		var e := inc.eta_seconds()
		_inc_label.text = "%d%%  ·  hatching %s" % [int(inc.progress * 100.0), format_eta(e)]
		(_egg_icons["nutrition"] as NeedIcon).value = inc.nutrition
		(_egg_icons["comfort"] as NeedIcon).value = inc.comfort
		var why := inc.limiting_reason(egg.temperature.temperature)
		_egg_reason.text = why
	var has_c := creature != null and is_instance_valid(creature)
	_creature_card.visible = has_c
	if has_c:
		var c := creature
		_c_title.text = "%s the %s" % [c.creature_name, Species.display_name(c.species_id)]
		_c_sub.text = "%s  ·  %s  ·  manners %d%%" % [c.stage_name(), c.mind.trait_name.capitalize(), int(c.mind.manners() * 100.0)]
		_c_growth.value = c.growth
		for n in CreatureNeeds.NAMES:
			(_need_icons[n] as NeedIcon).value = c.needs.get_need(n)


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
	if _toast_time > 0.8 and _toast.text != text:
		if _queue.size() < 3 and not _queue.has(text):
			_queue.append([text, seconds])
		return
	_toast.text = text
	_toast_time = seconds


func toggle_help() -> void:
	_help.visible = not _help.visible
	_help_hint.visible = not _help.visible
	_help_auto_hide = -1.0


func toggle_all() -> void:
	visible = not visible


func _process(delta: float) -> void:
	_update_cards()
	if _toast_time <= 0.3 and not _queue.is_empty():
		var q: Array = _queue.pop_front()
		_toast.text = q[0]
		_toast_time = q[1]
	if _hint_time > 0.0:
		_hint_time -= delta
	_hint.modulate.a = move_toward(_hint.modulate.a, 1.0 if _hint_time > 0.0 else 0.0, delta * 2.0)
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


## One small pill in the top-right status column ("" hides it). Lines keep
## the order in which they were first created.
func set_status_line(key: String, text: String, col := Color(0.32, 0.25, 0.22), bg := Color(0.99, 0.96, 0.9, 0.82)) -> void:
	var pill: PanelContainer = _status_lines.get(key)
	if pill == null:
		if text == "":
			return
		pill = PanelContainer.new()
		pill.size_flags_horizontal = Control.SIZE_SHRINK_END
		var lb := Label.new()
		lb.add_theme_font_size_override("font_size", 14)
		pill.add_child(lb)
		_status.add_child(pill)
		_status_lines[key] = pill
	var l := pill.get_child(0) as Label
	pill.visible = text != ""
	l.text = text
	l.add_theme_color_override("font_color", col)
	pill.add_theme_stylebox_override("panel", _status_style(bg))


func _status_style(bg: Color) -> StyleBoxFlat:
	var st := _panel_style(bg, 14)
	st.content_margin_left = 12
	st.content_margin_right = 12
	st.content_margin_top = 4
	st.content_margin_bottom = 4
	return st


func set_net_status(text: String) -> void:
	var col := Color(0.25, 0.45, 0.3)
	if text.begins_with("Reconnecting") or text.begins_with("Could not") or text.begins_with("Host lost"):
		col = Color(0.7, 0.35, 0.25)
	set_status_line("net", ("LAN · " + text) if text != "" else "", col)


## A brief golden "+n" on the purse when acorns come in.
func flash_acorns(n: int) -> void:
	var pill: PanelContainer = _status_lines.get("acorns")
	if pill == null or n <= 0:
		return
	var plus := Label.new()
	plus.text = "+%d" % n
	plus.add_theme_font_size_override("font_size", 18)
	plus.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	plus.add_theme_color_override("font_shadow_color", Color(0.3, 0.18, 0.1, 0.7))
	plus.add_theme_constant_override("shadow_offset_y", 1)
	plus.position = Vector2(-36, 4)
	pill.add_child(plus)
	plus.top_level = true
	plus.global_position = pill.global_position + Vector2(-40, 2)
	var tw := plus.create_tween()
	tw.tween_property(plus, "global_position:y", plus.global_position.y - 18, 1.4)
	tw.parallel().tween_property(plus, "modulate:a", 0.0, 1.4)
	tw.tween_callback(plus.queue_free)
