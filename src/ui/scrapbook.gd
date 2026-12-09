class_name Scrapbook
extends CanvasLayer
## The scrapbook on the lectern by the cottage door: one page per released
## creature (portrait, name, species, personality and the quirks the keepers
## discovered, size, age, score and a few memorable moments). The first
## page belongs to the creature currently in care and is where it can be
## (re)named. Portraits are drawn live from the species and seed, so pages
## store no images. Keyboard: Left/Right turn pages, Esc closes.
## The host owns the entries; the guest sees a mirror (NetSync id "scrap").

signal rename_requested(new_name: String)

const PAPER := Color(0.98, 0.94, 0.84, 0.98)
const INK := Color(0.38, 0.25, 0.2)
const INK_SOFT := Color(0.55, 0.43, 0.36)

var entries: Array = []
var life: LifeCycle
var resolver: AssetResolver
var _page_snd: AudioStreamPlayer
var _page := 0
var _root: Control
var _left: VBoxContainer
var _right: VBoxContainer
var _page_label: Label
var _vp: SubViewport
var _pivot: Node3D
var _model: CreatureModel
var _model_key := ""
var _name_edit: LineEdit
var _prev: Button
var _next: Button


func build(lc: LifeCycle) -> void:
	name = "Scrapbook"
	layer = 15
	life = lc
	visible = false
	_build_portrait_stage()
	_root = CenterContainer.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var book := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.55, 0.36, 0.26, 0.98)
	st.set_corner_radius_all(18)
	st.set_content_margin_all(12)
	st.shadow_color = Color(0.2, 0.12, 0.08, 0.3)
	st.shadow_size = 16
	book.add_theme_stylebox_override("panel", st)
	_root.add_child(book)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	book.add_child(outer)
	var spread := HBoxContainer.new()
	spread.add_theme_constant_override("separation", 4)
	outer.add_child(spread)
	_left = _page_box(spread)
	_right = _page_box(spread)
	var nav := HBoxContainer.new()
	nav.alignment = BoxContainer.ALIGNMENT_CENTER
	nav.add_theme_constant_override("separation", 14)
	outer.add_child(nav)
	_prev = _nav_button(nav, "◀ Previous", func() -> void: turn(-1))
	_page_label = Label.new()
	_page_label.add_theme_color_override("font_color", Color(1, 0.94, 0.82))
	_page_label.add_theme_font_size_override("font_size", 14)
	nav.add_child(_page_label)
	_next = _nav_button(nav, "Next ▶", func() -> void: turn(1))
	_nav_button(nav, "Close (Esc)", close)
	_page_snd = AudioStreamPlayer.new()
	_page_snd.volume_db = -6.0
	add_child(_page_snd)
	NetSync.reg(self, "scrap")


func _page_box(parent: Control) -> VBoxContainer:
	var pc := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = PAPER
	st.set_corner_radius_all(8)
	st.content_margin_left = 22
	st.content_margin_right = 22
	st.content_margin_top = 18
	st.content_margin_bottom = 18
	pc.add_theme_stylebox_override("panel", st)
	pc.custom_minimum_size = Vector2(360, 430)
	parent.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	pc.add_child(vb)
	return vb


func _nav_button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 15)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


## A tiny private stage for the portrait (own world, one light).
func _build_portrait_stage() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(300, 260)
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.93, 0.85)
	env.ambient_light_energy = 0.75
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.2
	sun.light_color = Color(1.0, 0.92, 0.8)
	sun.rotation = Vector3(deg_to_rad(-35.0), deg_to_rad(-30.0), 0.0)
	_vp.add_child(sun)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.7, 2.75)
	cam.rotation.x = deg_to_rad(-6.0)
	cam.fov = 34.0
	_vp.add_child(cam)
	_pivot = Node3D.new()
	_vp.add_child(_pivot)


func _show_model(species: String, seed_value: int, size: float, pose: String) -> void:
	var key := "%s:%d" % [species, seed_value]
	if key != _model_key:
		_model_key = key
		if _model:
			_model.queue_free()
		_model = CreatureModel.new()
		_model.build(species, seed_value)
		_pivot.add_child(_model)
	# proportions follow the size; the frame always fits the creature
	_model.size = size
	_model.pose = pose
	_model.mood = 0.8
	_model.rotation.y = deg_to_rad(-25.0)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS


# --- entries --------------------------------------------------------------------------
func add_entry(e: Dictionary) -> void:
	entries.append(e.duplicate(true))


func to_save() -> Array:
	return entries.duplicate(true)


func from_save(a: Array) -> void:
	entries = a.duplicate(true)


func net_state() -> Dictionary:
	return {"e": entries}


func net_apply(d: Dictionary) -> void:
	var e: Array = d.get("e", [])
	entries = e.duplicate(true)
	if visible:
		_render()


# --- browsing -------------------------------------------------------------------------
func open() -> void:
	visible = true
	# start at the current creature (if any), else the newest page
	_page = 0 if _has_current() else maxi(0, _pages() - 1)
	_rustle()
	_render()


func close() -> void:
	visible = false
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _name_edit and _name_edit.has_focus():
		_name_edit.release_focus()


func turn(step: int) -> void:
	var before := _page
	_page = clampi(_page + step, 0, maxi(0, _pages() - 1))
	if _page != before:
		_rustle()
	_render()


func _rustle() -> void:
	if _page_snd.stream == null and resolver:
		_page_snd.stream = resolver.get_audio("page_turn")
	if _page_snd.stream:
		_page_snd.pitch_scale = randf_range(0.92, 1.08)
		_page_snd.play()


func _has_current() -> bool:
	return life != null and life.creature != null and is_instance_valid(life.creature)


func _pages() -> int:
	return entries.size() + (1 if _has_current() else 0)


func _process(delta: float) -> void:
	if visible and _model:
		_model.animate(delta, 0.0)
		_model.rotation.y = deg_to_rad(-25.0) + sin(Time.get_ticks_msec() / 1400.0) * 0.25


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("menu"):
		close()
		get_viewport().set_input_as_handled()
	elif _name_edit and _name_edit.has_focus():
		return
	elif event.is_action_pressed("ui_left"):
		turn(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		turn(1)
		get_viewport().set_input_as_handled()


func _render() -> void:
	for box in [_left, _right]:
		for ch in box.get_children():
			ch.queue_free()
	_name_edit = null
	var n := _pages()
	_prev.disabled = _page <= 0
	_next.disabled = _page >= n - 1
	_page_label.text = "Page %d of %d" % [_page + 1, n] if n > 0 else "An empty scrapbook"
	if n == 0:
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_text(_left, "Our Scrapbook", 28, INK)
		_text(_left, "Every creature raised on this homestead gets a page here when it sets off in its balloon.", 15, INK_SOFT)
		_text(_right, "No pages yet.", 20, INK)
		_text(_right, "Hatch the egg, raise the little one, and one day wave it goodbye. Its page will be waiting.", 15, INK_SOFT)
		_prev.grab_focus.call_deferred()
		return
	if _has_current() and _page == 0:
		_render_current()
	else:
		_render_entry(entries[_page - (1 if _has_current() else 0)])
	(_next if not _next.disabled else _prev).grab_focus.call_deferred()


func _render_current() -> void:
	var c: Creature = life.creature
	_portrait(_left, c.species_id, c.creature_seed, c.height(), "happy")
	_text(_left, "Now in our care", 13, INK_SOFT, true)
	var hb := HBoxContainer.new()
	_left.add_child(hb)
	_name_edit = LineEdit.new()
	_name_edit.text = c.creature_name
	_name_edit.max_length = 18
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.add_theme_font_size_override("font_size", 18)
	_name_edit.text_submitted.connect(func(t: String) -> void: _rename(t))
	hb.add_child(_name_edit)
	var b := Button.new()
	b.text = "Name it"
	b.pressed.connect(func() -> void: _rename(_name_edit.text))
	hb.add_child(b)
	_text(_left, "%s · %s" % [Species.display_name(c.species_id), c.stage_name()], 15, INK_SOFT, true)
	_text(_right, "What we know so far", 20, INK)
	var quirks: Array = c.mind.discovered.values()
	_text(_right, "Seems %s." % c.mind.trait_name, 15, INK)
	if quirks.is_empty():
		_text(_right, "Still a mystery. Watch how it reacts to food, weather, cuddles and baths.", 14, INK_SOFT)
	for q in quirks:
		_text(_right, "• " + str(q).substr(0, 1).to_upper() + str(q).substr(1), 14, INK)
	_text(_right, "", 6, INK)
	_text(_right, "Height: %.1f m · Age: %s" % [c.height(), _age(c.needs.tracked_time)], 14, INK_SOFT)


func _render_entry(e: Dictionary) -> void:
	_portrait(_left, str(e.get("species", "fluffle")), int(e.get("seed", 0)), float(e.get("height", 1.0)), "happy")
	_text(_left, str(e.get("name", "?")), 28, INK, true)
	_text(_left, "%s · released %s" % [Species.display_name(str(e.get("species", ""))), str(e.get("date", ""))], 14, INK_SOFT, true)
	var stars := int(e.get("stars", 0))
	_text(_left, "★".repeat(stars) + "☆".repeat(5 - stars) + "   %d / 100" % int(e.get("score", 0)), 20, Color(0.85, 0.55, 0.2), true)
	_text(_right, "Personality", 18, INK)
	_text(_right, "A %s soul." % str(e.get("trait", "curious")), 15, INK)
	for q in e.get("quirks", []):
		_text(_right, "• " + str(q).substr(0, 1).to_upper() + str(q).substr(1), 14, INK)
	if str(e.get("favourite", "")) != "":
		_text(_right, "• Favourite food: %s" % e["favourite"], 14, INK)
	_text(_right, "Grew to %.1f m tall in %s." % [float(e.get("height", 1.0)), _age(float(e.get("age", 0.0)))], 14, INK_SOFT)
	_text(_right, "Memorable moments", 18, INK)
	var ev: Array = e.get("events", [])
	if ev.is_empty():
		ev = ["A quiet, contented life."]
	for x in ev:
		_text(_right, "• " + str(x), 14, INK)


func _portrait(box: VBoxContainer, species: String, seed_value: int, height: float, pose: String) -> void:
	_show_model(species, seed_value, height, pose)
	var frame := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.84, 0.9, 0.95)
	st.border_color = Color(1, 1, 1)
	st.set_border_width_all(6)
	st.set_corner_radius_all(4)
	frame.add_theme_stylebox_override("panel", st)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame.rotation = deg_to_rad(-1.5)
	box.add_child(frame)
	var tr := TextureRect.new()
	tr.texture = _vp.get_texture()
	tr.custom_minimum_size = Vector2(_vp.size)
	frame.add_child(tr)


func _text(box: VBoxContainer, t: String, size: int, col: Color, center := false) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	return l


func _rename(t: String) -> void:
	var nm := t.strip_edges().substr(0, 18)
	if nm == "":
		return
	rename_requested.emit(nm)
	if _name_edit:
		_name_edit.release_focus()


## Simulated care time in friendly words.
static func _age(seconds: float) -> String:
	var m := int(seconds / 60.0)
	if m < 1:
		return "under a minute"
	if m < 60:
		return "%d minute%s" % [m, "" if m == 1 else "s"]
	return "%d h %02d min" % [m / 60, m % 60]
