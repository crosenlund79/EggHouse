class_name DevPanel
extends CanvasLayer
## Developer controls (F3; available with `-- --dev` or in debug builds):
## playtest speed (also F5/F6), complete incubation, choose the next species,
## advance growth, adjust needs, trust and learned behaviour, replenish
## food and water, acorns, upgrades, weather, recover tools, farewell.
## In LAN play these act on the host's world only (the guest sees a note).

var life: LifeCycle
var main: Node
var _box: VBoxContainer
var _status: Label
var _sliders := {}
var _manners: HSlider
var _species_btn: Button
var _refresh := 0.0


func build(lc: LifeCycle, main_node: Node) -> void:
	life = lc
	main = main_node
	name = "DevPanel"
	layer = 18
	visible = false
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.15, 0.13, 0.16, 0.88)
	st.set_corner_radius_all(12)
	st.content_margin_left = 12
	st.content_margin_right = 12
	st.content_margin_top = 10
	st.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", st)
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -300
	panel.offset_right = -16
	panel.offset_top = 16
	add_child(panel)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(270, 620)
	panel.add_child(sc)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_box)
	_lbl("DEV TOOLS  (F3)", 14, Color(1, 0.8, 0.5))
	_status = _lbl("", 11, Color(0.85, 0.85, 0.9))
	if Net.is_client():
		_lbl("LAN guest: the host's dev tools drive the shared world.", 12, Color(1, 0.85, 0.7))
		return
	_lbl("Playtest speed (F5 / F6)", 12, Color(1, 0.9, 0.7))
	var row := _row()
	for s: float in Balance.SPEEDS:
		_btn(row, "×%d" % int(s), func() -> void: main.set_speed(s))
	_btn(_box, "Complete incubation (hatch)", func() -> void: life.dev_complete_incubation())
	_species_btn = _btn(_box, "Next species: random", _cycle_species)
	row = _row()
	_btn(row, "Growth +stage", func() -> void: life.dev_advance_stage())
	_btn(row, "Fully grown", func() -> void: life.dev_skip_to_full_growth())
	_lbl("Needs", 12, Color(1, 0.9, 0.7))
	for n in CreatureNeeds.NAMES:
		var hb := _row()
		var l := Label.new()
		l.text = n
		l.custom_minimum_size = Vector2(60, 0)
		l.add_theme_font_size_override("font_size", 11)
		hb.add_child(l)
		var s := HSlider.new()
		s.min_value = 0.0
		s.max_value = 1.0
		s.step = 0.05
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.value_changed.connect(func(v: float) -> void:
			if life.creature and s.has_focus():
				life.creature.needs.set_need(n, v))
		hb.add_child(s)
		_sliders[n] = s
	row = _row()
	_btn(row, "Fill all", func() -> void: _all_needs(1.0))
	_btn(row, "All low", func() -> void: _all_needs(0.2))
	_lbl("Learned behaviour (all skills)", 12, Color(1, 0.9, 0.7))
	_manners = HSlider.new()
	_manners.min_value = 0.0
	_manners.max_value = 1.0
	_manners.step = 0.05
	_manners.value_changed.connect(func(v: float) -> void:
		if life.creature and _manners.has_focus():
			life.creature.mind.set_all_skills(v))
	_box.add_child(_manners)
	row = _row()
	_btn(row, "+100 points", func() -> void:
		life.progress.add_points(100)
		life.progress.save_progress())
	_btn(row, "Farewell now", func() -> void:
		if life.creature:
			life.dev_skip_to_full_growth()
			if life.players.size() > 0:
				life.start_farewell(life.players[0]))
	_lbl("Homestead", 12, Color(1, 0.9, 0.7))
	row = _row()
	_btn(row, "Replenish food+water", func() -> void: main.homestead.replenish())
	_btn(row, "Recover tools", func() -> void: main.homestead.recover_tools())
	row = _row()
	_btn(row, "+50 acorns", func() -> void: main.eco.earn(50, "dev"))
	_btn(row, "Unlock upgrades", func() -> void: _all_upgrades(true))
	_btn(row, "Reset upgrades", func() -> void: _all_upgrades(false))
	row = _row()
	for k: String in WeatherModel.KINDS:
		_btn(row, k.substr(0, 4), func() -> void: main.weather.set_weather(k, true))
	_btn(_box, "Weather: back to automatic", func() -> void: main.weather.model.locked = false)
	_expedition_tools()
	_btn(_box, "New egg now (skips the creature)", func() -> void:
		if life.creature:
			life.creature.queue_free()
			life.creature = null
			life.creature_changed.emit(null)
		if life.egg:
			life.egg.queue_free()
			life.egg = null
		life.phase = "summary"
		life.request_new_egg())


## M004: expeditions, special eggs, wildlife, breeding and reunions.
func _expedition_tools() -> void:
	var expo: Expedition = main.expo
	_lbl("Expeditions", 12, Color(1, 0.9, 0.7))
	var row := _row()
	_btn(row, "Unlock all places", func() -> void: expo.dev_unlock_all())
	_btn(row, "Fly home", func() -> void: expo.begin_return())
	row = _row()
	for d: String in Destinations.IDS:
		_btn(row, d.capitalize(), func() -> void: expo.dev_travel(d))
	row = _row()
	_btn(row, "Refresh finds", func() -> void: expo.dev_refresh())
	_btn(row, "Add items+seeds", func() -> void: expo.dev_add_items())
	row = _row()
	_btn(row, "Complete errands", func() -> void: expo.dev_complete_quests())
	_btn(row, "Reset errands", func() -> void: expo.dev_reset_quests())
	_lbl("Special egg to shelf/bag", 11, Color(0.9, 0.85, 0.8))
	row = _row()
	for i in SpecialEggs.IDS.size():
		if i == 3:
			row = _row()
		var k: String = SpecialEggs.IDS[i]
		_btn(row, k.substr(0, 5), func() -> void: expo.dev_spawn_egg(k))
	_lbl("Wildlife and breeding (while away)", 11, Color(0.9, 0.85, 0.8))
	row = _row()
	for sp: String in Species.IDS:
		_btn(row, "+" + sp, func() -> void: expo.dev_spawn_wild(sp))
	row = _row()
	var child_btn := _btn(row, "Hybrid: natural", Callable())
	child_btn.pressed.connect(func() -> void:
		var c := expo.dev_cycle_child()
		child_btn.text = "Hybrid: %s" % (c if c != "" else "natural"))
	_btn(row, "Trigger breeding", func() -> void: expo.dev_trigger_breeding())
	_btn(_box, "Force a reunion", func() -> void: expo.dev_force_reunion())
	row = _row()
	for h: String in Species.HYBRID_IDS:
		_btn(row, "egg:" + h.substr(0, 6), func() -> void: expo.dev_spawn_egg("wildbloom", h))


func _lbl(t: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(l)
	return l


func _row() -> HBoxContainer:
	var hb := HBoxContainer.new()
	_box.add_child(hb)
	return hb


func _btn(parent: Control, t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_size_override("font_size", 12)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if cb.is_valid():
		b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _all_upgrades(on: bool) -> void:
	var eco: Economy = main.eco
	for id: String in Balance.UPGRADE_COSTS:
		eco.set_level(id, eco.max_level(id) if on else 0)


func _cycle_species() -> void:
	var opts := [""] + Species.IDS
	var i := opts.find(life.next_species)
	life.next_species = opts[(i + 1) % opts.size()]
	if life.egg:
		life.egg.species_id = life.next_species if life.next_species != "" else life.egg.species_id
	_species_btn.text = "Next species: %s" % (life.next_species if life.next_species != "" else "random")


func _all_needs(v: float) -> void:
	if life.creature:
		for n in CreatureNeeds.NAMES:
			life.creature.needs.set_need(n, v)


func toggle() -> void:
	visible = not visible


func _process(delta: float) -> void:
	if not visible:
		return
	_refresh -= delta
	if _refresh > 0.0:
		return
	_refresh = 0.25
	var t := "time ×%d · phase %s" % [int(Balance.time_scale), life.phase]
	if life.egg:
		t += "\negg %d%% · species %s" % [int(life.egg.incubation.progress * 100.0), life.egg.species_id]
	var c := life.creature
	if c:
		t += "\n%s (%s, %s) · growth %.2f · %s\nstate %s · manners %.2f" % [c.creature_name, c.species_id, c.mind.trait_name, c.growth, c.stage_name(), c.state, c.mind.manners()]
		for n in CreatureNeeds.NAMES:
			var s: HSlider = _sliders[n]
			if not s.has_focus():
				s.set_value_no_signal(c.needs.get_need(n))
		if not _manners.has_focus():
			_manners.set_value_no_signal(c.mind.manners())
	_status.text = t
