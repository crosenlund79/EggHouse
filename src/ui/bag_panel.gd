class_name BagPanel
extends CanvasLayer
## The shared expedition bag and journal (B). One simple list, no slots or
## weights: what's in the bag on this trip, what waits at home, eggs, open
## errands with their progress and the breeding notes learned so far.
## Read-only; both gardeners see the same shared contents.

var collection: Collection
var _root: Control
var _body: RichTextLabel


func build(c: Collection) -> void:
	name = "BagPanel"
	layer = 15
	collection = c
	visible = false
	_root = CenterContainer.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.99, 0.95, 0.86, 0.97)
	st.set_corner_radius_all(22)
	st.content_margin_left = 26
	st.content_margin_right = 26
	st.content_margin_top = 18
	st.content_margin_bottom = 18
	st.shadow_color = Color(0.25, 0.15, 0.1, 0.25)
	st.shadow_size = 14
	panel.add_theme_stylebox_override("panel", st)
	panel.custom_minimum_size = Vector2(680, 520)
	_root.add_child(panel)
	var vb := VBoxContainer.new()
	panel.add_child(vb)
	_body = RichTextLabel.new()
	_body.bbcode_enabled = true
	_body.fit_content = false
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_color_override("default_color", Color(0.36, 0.26, 0.2))
	_body.add_theme_font_size_override("normal_font_size", 14)
	_body.add_theme_font_size_override("bold_font_size", 17)
	vb.add_child(_body)
	var close_btn := Button.new()
	close_btn.text = "Close (B / Esc)"
	close_btn.pressed.connect(close)
	vb.add_child(close_btn)


func toggle() -> void:
	if visible:
		close()
	else:
		open()


func open() -> void:
	visible = true
	refresh()


func close() -> void:
	visible = false


func refresh() -> void:
	var c := collection
	var t := "[b]Expedition bag[/b]\n"
	if c.bag.is_empty() and c.bag_eggs.is_empty():
		t += "[color=#8a7a6a]Empty. Search glinting spots, help villagers and make friends.[/color]\n"
	else:
		for id: String in _sorted(c.bag):
			t += "  • %s%s\n" % [Loot.describe(id, int(c.bag[id])).capitalize(), _rarity(id)]
		for e: Dictionary in c.bag_eggs:
			t += "  • [color=#b07a2a]%s[/color] (goes to the egg shelf at home)\n" % SpecialEggs.record_label(e)
	t += "\n[b]At home[/b]\n"
	var by_kind := {}
	for id: String in c.items:
		if int(c.items[id]) <= 0:
			continue
		var k := Loot.kind_of(id)
		if not by_kind.has(k):
			by_kind[k] = []
		by_kind[k].append("%s ×%d" % [Loot.item_name(id), int(c.items[id])])
	if by_kind.is_empty():
		t += "[color=#8a7a6a]Nothing yet.[/color]\n"
	for k: String in Loot.KINDS:
		if by_kind.has(k):
			t += "  [i]%s:[/i] %s\n" % [Loot.KIND_LABELS.get(k, k), ", ".join(by_kind[k])]
	t += "  [i]Egg shelf:[/i] %d resting egg%s\n" % [c.eggs.size(), "" if c.eggs.size() == 1 else "s"]
	t += "\n[b]Errands[/b]\n"
	var act := Quests.active(c)
	if act.is_empty():
		t += "[color=#8a7a6a]None open. Villagers on expeditions often need a hand.[/color]\n"
	for qid: String in act:
		var q := Quests.info(qid)
		var who := str(Npc.PEOPLE.get(q["npc"], {}).get("name", q["npc"]))
		t += "  • %s (%s): %s%s\n" % [q.get("title", qid), who, Quests.progress_text(c, qid), "  [color=#4a8a3a]ready to hand in![/color]" if Quests.can_complete(c, qid) else ""]
	t += "\n[b]Breeding notes[/b]\n"
	if c.know.is_empty():
		t += "[color=#8a7a6a]Some species might get along... researchers out there know more.[/color]\n"
	for pair: String in c.know:
		var sp := pair.split("+")
		var child := Breeding.child_species(sp[0], sp[1])
		t += "  • %s + %s may raise a %s. Happiest in %s.\n" % [Species.display_name(sp[0]), Species.display_name(sp[1]), Species.display_name(child), " or ".join(Breeding.favoured_places(sp[0], sp[1]).map(func(d: String) -> String: return Destinations.display_name(d)))]
	_body.text = t


func _rarity(id: String) -> String:
	match Loot.rarity(id):
		2:
			return "  [color=#c0602a]rare![/color]"
		1:
			return "  [color=#8a6a2a](uncommon)[/color]"
	return ""


func _sorted(d: Dictionary) -> Array:
	var keys := d.keys()
	keys.sort()
	return keys


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("menu") or event.is_action_pressed("ui_cancel")):
		close()
		get_viewport().set_input_as_handled()
