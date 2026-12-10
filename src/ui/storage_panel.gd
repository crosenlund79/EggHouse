class_name StoragePanel
extends CanvasLayer
## The egg shelf up close: every resting egg with what it is (never what's
## inside) and how it likes to be kept. Choosing one wakes it in the nest
## area; an egg already incubating is put to rest on the shelf instead, so
## nothing is ever lost or doubled. Keyboard: arrows/Tab + Enter, Esc.

signal chosen(index: int)

var collection: Collection
var block_reason := Callable()
var _root: Control
var _rows: VBoxContainer
var _note: Label
var _first: Button


func build(c: Collection) -> void:
	name = "StoragePanel"
	layer = 15
	collection = c
	visible = false
	_root = CenterContainer.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.99, 0.96, 0.9, 0.97)
	st.set_corner_radius_all(22)
	st.content_margin_left = 26
	st.content_margin_right = 26
	st.content_margin_top = 18
	st.content_margin_bottom = 18
	st.shadow_color = Color(0.25, 0.15, 0.1, 0.25)
	st.shadow_size = 14
	panel.add_theme_stylebox_override("panel", st)
	panel.custom_minimum_size = Vector2(640, 0)
	_root.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)
	var title := Label.new()
	title.text = "The egg shelf"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.4, 0.25, 0.2))
	vb.add_child(title)
	_note = Label.new()
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size = Vector2(600, 0)
	_note.add_theme_font_size_override("font_size", 13)
	_note.add_theme_color_override("font_color", Color(0.5, 0.4, 0.32))
	vb.add_child(_note)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	vb.add_child(_rows)
	var close_btn := Button.new()
	close_btn.text = "Close (Esc)"
	close_btn.pressed.connect(close)
	vb.add_child(close_btn)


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
	var why: String = block_reason.call() if block_reason.is_valid() else ""
	_note.text = why if why != "" else "Dormant eggs keep safely here. Choose one to wake it; an egg in the nest area would take its place on the shelf."
	for i in collection.eggs.size():
		var rec: Dictionary = collection.eggs[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_rows.add_child(row)
		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(22, 30)
		var g := SpecialEggs.glow_of(rec)
		swatch.color = g if g.a > 0.0 else Color.from_hsv(fposmod(0.08 + float(rec.get("hue", 0.0)), 1.0), 0.3, 0.95)
		row.add_child(swatch)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var nm := Label.new()
		var from := str(rec.get("from", ""))
		var where := ""
		if Destinations.DATA.has(from):
			where = " · found in %s" % Destinations.display_name(from)
		elif from == "quest":
			where = " · a gift"
		elif from == "home":
			where = " · resting, half-way grown" if not (rec.get("state", {}) as Dictionary).is_empty() else ""
		nm.text = SpecialEggs.record_label(rec) + where
		nm.add_theme_font_size_override("font_size", 16)
		nm.add_theme_color_override("font_color", Color(0.35, 0.24, 0.2))
		info.add_child(nm)
		var hint := Label.new()
		hint.text = SpecialEggs.care_hint(rec)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.custom_minimum_size = Vector2(420, 0)
		hint.add_theme_font_size_override("font_size", 12)
		hint.add_theme_color_override("font_color", Color(0.5, 0.42, 0.36))
		info.add_child(hint)
		var b := Button.new()
		b.text = "Wake this egg"
		b.custom_minimum_size = Vector2(150, 38)
		b.disabled = why != ""
		var idx := i
		b.pressed.connect(func() -> void:
			close()
			chosen.emit(idx))
		row.add_child(b)
		if _first == null and not b.disabled:
			_first = b
	if collection.eggs.is_empty():
		var l := Label.new()
		l.text = "No eggs are resting here yet."
		_rows.add_child(l)


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("menu") or event.is_action_pressed("ui_cancel")):
		close()
		get_viewport().set_input_as_handled()
