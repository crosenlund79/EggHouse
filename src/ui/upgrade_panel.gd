class_name UpgradePanel
extends CanvasLayer
## The homestead notice board: every upgrade with its level, what the next
## level does and what it costs. Keyboard: arrows/Tab + Enter, Esc closes.
## Buying goes through `buy` (the host performs it in LAN play).

signal buy(id: String)

var eco: Economy
var _root: Control
var _rows: VBoxContainer
var _purse: Label
var _first: Button


func build(economy: Economy) -> void:
	name = "UpgradePanel"
	layer = 15
	eco = economy
	visible = false
	_root = CenterContainer.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.99, 0.96, 0.9, 0.97)
	st.set_corner_radius_all(24)
	st.content_margin_left = 28
	st.content_margin_right = 28
	st.content_margin_top = 20
	st.content_margin_bottom = 20
	st.shadow_color = Color(0.25, 0.15, 0.1, 0.25)
	st.shadow_size = 14
	panel.add_theme_stylebox_override("panel", st)
	panel.custom_minimum_size = Vector2(720, 0)
	_root.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)
	var title := Label.new()
	title.text = "Homestead upgrades"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.4, 0.25, 0.2))
	vb.add_child(title)
	_purse = Label.new()
	_purse.add_theme_font_size_override("font_size", 15)
	_purse.add_theme_color_override("font_color", Color(0.45, 0.35, 0.25))
	vb.add_child(_purse)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	vb.add_child(_rows)
	var close_btn := Button.new()
	close_btn.text = "Close (Esc)"
	close_btn.pressed.connect(close)
	vb.add_child(close_btn)
	eco.changed.connect(func() -> void:
		if visible:
			refresh())


func open() -> void:
	visible = true
	refresh()
	if _first:
		_first.grab_focus.call_deferred()


func close() -> void:
	visible = false


func refresh() -> void:
	for ch in _rows.get_children():
		ch.queue_free()
	_first = null
	_purse.text = "Purse: %d acorns  ·  earned by caring for and releasing your creatures" % eco.acorns
	for id: String in Economy.NAMES:
		var lv := int(eco.levels.get(id, 0))
		var mx := eco.max_level(id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_rows.add_child(row)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 0)
		row.add_child(info)
		var name_l := Label.new()
		name_l.text = "%s   %s" % [Economy.NAMES[id], "●".repeat(lv) + "○".repeat(mx - lv)]
		name_l.add_theme_font_size_override("font_size", 16)
		name_l.add_theme_color_override("font_color", Color(0.35, 0.24, 0.2))
		info.add_child(name_l)
		var eff := Label.new()
		var effects: Array = Economy.EFFECTS[id]
		eff.text = ("Next: " + str(effects[lv])) if lv < mx else "Fully upgraded: " + str(effects[mx - 1])
		eff.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		eff.custom_minimum_size = Vector2(470, 0)
		eff.add_theme_font_size_override("font_size", 12)
		eff.add_theme_color_override("font_color", Color(0.5, 0.42, 0.36))
		info.add_child(eff)
		var b := Button.new()
		b.custom_minimum_size = Vector2(150, 38)
		var price := eco.next_price(id)
		if price < 0:
			b.text = "Complete"
			b.disabled = true
		else:
			b.text = "Build · %d" % price
			b.disabled = eco.acorns < price
			if b.disabled:
				b.tooltip_text = "Needs %d more acorns" % (price - eco.acorns)
		var bid := id
		b.pressed.connect(func() -> void: buy.emit(bid))
		row.add_child(b)
		if _first == null and not b.disabled:
			_first = b


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("menu") or event.is_action_pressed("ui_cancel")):
		close()
		get_viewport().set_input_as_handled()
