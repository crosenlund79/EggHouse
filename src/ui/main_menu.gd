class_name MainMenu
extends CanvasLayer
## Title / pause menu: Play, Settings (graphics profile, volume, fullscreen),
## Controls, Album and Quit. Fully keyboard-navigable (arrows/Tab + Enter,
## Esc to go back). The game is paused while it is open.

signal play_pressed
signal closed

var progress: KeeperProgress
var net: NetGame
var _lan_status: Label
var _lan_hosts: VBoxContainer
var _lan_ip: LineEdit
var _lan_host_btn: Button
var _lan_leave_btn: Button
var _lan_refresh := 0.0
var _lan_sig := "-"
var _root: Control
var _pages := {}
var _profile_note: Label
var _restart_btn: Button
var _low_btn: Button
var _high_btn: Button
var _album_list: VBoxContainer
var _rank_label: Label
var _play_btn: Button
var started := false


func build() -> void:
	name = "MainMenu"
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.18, 0.12, 0.1, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	_pages["main"] = _page_main()
	_pages["settings"] = _page_settings()
	_pages["controls"] = _page_controls()
	_pages["album"] = _page_album()
	_pages["together"] = _page_together()
	show_page("main")


func _card(title: String, subtitle := "") -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.99, 0.96, 0.9, 0.95)
	st.set_corner_radius_all(26)
	st.content_margin_left = 36
	st.content_margin_right = 36
	st.content_margin_top = 26
	st.content_margin_bottom = 26
	st.shadow_color = Color(0.25, 0.15, 0.1, 0.25)
	st.shadow_size = 14
	panel.add_theme_stylebox_override("panel", st)
	panel.custom_minimum_size = Vector2(440, 0)
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	var t := Label.new()
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 34)
	t.add_theme_color_override("font_color", Color(0.42, 0.28, 0.22))
	vb.add_child(t)
	if subtitle != "":
		var s := Label.new()
		s.text = subtitle
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		s.add_theme_font_size_override("font_size", 14)
		s.add_theme_color_override("font_color", Color(0.55, 0.45, 0.4))
		vb.add_child(s)
	center.set_meta("box", vb)
	return vb


func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 42)
	b.add_theme_font_size_override("font_size", 18)
	var n := StyleBoxFlat.new()
	n.bg_color = Color(0.95, 0.88, 0.78)
	n.set_corner_radius_all(14)
	var h := n.duplicate() as StyleBoxFlat
	h.bg_color = Color(0.98, 0.76, 0.55)
	var f := h.duplicate() as StyleBoxFlat
	f.border_color = Color(0.85, 0.5, 0.35)
	f.set_border_width_all(3)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("focus", f)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_color_override("font_color", Color(0.35, 0.24, 0.2))
	b.add_theme_color_override("font_hover_color", Color(0.3, 0.18, 0.14))
	b.add_theme_color_override("font_focus_color", Color(0.3, 0.18, 0.14))
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _text(parent: Control, text: String, size := 14, col := Color(0.42, 0.34, 0.3)) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l


func _page_main() -> Control:
	var vb := _card("EggHouse", "A Little Life")
	_play_btn = _button(vb, "Play", func() -> void:
		started = true
		_play_btn.text = "Continue"
		close()
		play_pressed.emit())
	_button(vb, "Play together (LAN)", func() -> void: show_page("together"))
	_button(vb, "Settings", func() -> void: show_page("settings"))
	_button(vb, "Controls", func() -> void: show_page("controls"))
	_button(vb, "Keeper's album", func() -> void: show_page("album"))
	_button(vb, "Quit", func() -> void: get_tree().quit())
	return vb.get_parent().get_parent()


func _page_settings() -> Control:
	var vb := _card("Settings")
	_text(vb, "Graphics profile", 16, Color(0.4, 0.28, 0.22))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	vb.add_child(hb)
	_low_btn = _button(hb, "Low (Compatibility)", func() -> void: _choose(GameSettings.LOW))
	_high_btn = _button(hb, "High (Forward+)", func() -> void: _choose(GameSettings.HIGH))
	_low_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_high_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_profile_note = _text(vb, "", 13)
	_restart_btn = _button(vb, "Restart now", func() -> void:
		GameSettings.save_settings()
		GameSettings.relaunch(get_tree(), GameSettings.profile_choice))
	_text(vb, "Volume", 16, Color(0.4, 0.28, 0.22))
	var vol := HSlider.new()
	vol.min_value = 0.0
	vol.max_value = 1.0
	vol.step = 0.05
	vol.value = GameSettings.master_volume
	vol.custom_minimum_size = Vector2(0, 28)
	vol.value_changed.connect(func(v: float) -> void:
		GameSettings.master_volume = v
		GameSettings.apply_runtime()
		GameSettings.save_settings())
	vb.add_child(vol)
	var fs := CheckButton.new()
	fs.text = "Fullscreen (F11)"
	fs.button_pressed = GameSettings.fullscreen
	fs.add_theme_color_override("font_color", Color(0.4, 0.3, 0.26))
	fs.toggled.connect(func(on: bool) -> void:
		GameSettings.fullscreen = on
		GameSettings.apply_runtime()
		GameSettings.save_settings())
	vb.add_child(fs)
	_button(vb, "Back", func() -> void: show_page("main"))
	return vb.get_parent().get_parent()


func _choose(p: String) -> void:
	GameSettings.choose_profile(p)
	GameSettings.save_settings()
	_refresh_settings()


func _refresh_settings() -> void:
	var cur := GameSettings.current_profile()
	var chosen := GameSettings.profile_choice if GameSettings.profile_choice != "" else cur
	_low_btn.text = ("● " if chosen == GameSettings.LOW else "") + "Low (Compatibility)"
	_high_btn.text = ("● " if chosen == GameSettings.HIGH else "") + "High (Forward+)"
	var lines := []
	lines.append("Running now: %s." % ("Low · OpenGL Compatibility" if cur == GameSettings.LOW else "High · Forward+ (Vulkan/D3D12)"))
	if GameSettings.fell_back:
		lines.append("The game switched to Low because High did not start properly last time.")
	if GameSettings.renderer_forced_by_command_line():
		lines.append("This session was started with a fixed renderer (launcher or command line); a different choice applies when started normally.")
	if GameSettings.needs_restart():
		lines.append("Your choice takes effect after a restart.")
		_restart_btn.visible = true
	else:
		lines.append("Low uses simpler shadows, grass, water and effects and works on most laptops. Changing profile needs a restart.")
		_restart_btn.visible = false
	_profile_note.text = "\n".join(lines)


func _page_controls() -> Control:
	var vb := _card("Controls", "Everything works with the keyboard alone.")
	var rows := [
		["Walk / push the egg", "W A S D  or  arrow keys"],
		["Use / interact", "E  or  Enter"],
		["Put down / throw the ball", "Q  or  Right Shift"],
		["Pet the creature / listen to the egg", "F  or  Space"],
		["Commands: Come · Stay · Bed", "1 · 2 · 3"],
		["Rotate camera", "right mouse drag  or  ,  ."],
		["Tilt camera", "right mouse drag  or  PgUp  PgDn"],
		["Zoom", "mouse wheel  or  Z  X"],
		["Call the egg back", "R"],
		["Controls / interface", "H  /  U"],
		["Menu", "Esc"],
	]
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 22)
	vb.add_child(grid)
	for r in rows:
		_text(grid, r[0], 14, Color(0.5, 0.4, 0.34))
		_text(grid, r[1], 14, Color(0.32, 0.24, 0.2))
	_text(vb, "Reward good behaviour: pet it (F) or give a treat within a few seconds after it obeys.", 13, Color(0.55, 0.42, 0.35))
	_button(vb, "Back", func() -> void: show_page("main"))
	return vb.get_parent().get_parent()


func _page_album() -> Control:
	var vb := _card("Keeper's album")
	_rank_label = _text(vb, "", 15, Color(0.4, 0.28, 0.22))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(380, 180)
	vb.add_child(sc)
	_album_list = VBoxContainer.new()
	_album_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_album_list)
	_button(vb, "Back", func() -> void: show_page("main"))
	return vb.get_parent().get_parent()


func _refresh_album() -> void:
	for ch in _album_list.get_children():
		ch.queue_free()
	if progress == null:
		return
	var nxt := progress.next_rank_at()
	_rank_label.text = "%s  ·  %d points%s" % [progress.rank_name(), progress.points, ("  ·  next rank at %d" % nxt) if nxt > 0 else ""]
	if progress.album.is_empty():
		_text(_album_list, "No creatures raised yet. Their stories will be kept here.", 13)
	for e in progress.album:
		var stars := "★".repeat(int(e.get("stars", 1))) + "☆".repeat(5 - int(e.get("stars", 1)))
		_text(_album_list, "%s the %s (%s)  %s  %d" % [e.get("name", "?"), Species.display_name(e.get("species", "")), str(e.get("trait", "")).capitalize(), stars, int(e.get("score", 0))], 14)


func show_page(p: String) -> void:
	for k in _pages:
		(_pages[k] as Control).visible = k == p
	if p == "settings":
		_refresh_settings()
	if p == "album":
		_refresh_album()
	if net:
		if p == "together":
			net.session.start_listening()
			_lan_sig = "-"
			_refresh_together()
		else:
			net.session.stop_listening()
	var box: VBoxContainer = (_pages[p] as Control).get_meta("box")
	for ch in box.get_children():
		if ch is Button:
			(ch as Button).grab_focus.call_deferred()
			break
		if ch is HBoxContainer and ch.get_child_count() > 0 and ch.get_child(0) is Button:
			(ch.get_child(0) as Button).grab_focus.call_deferred()
			break


func open() -> void:
	visible = true
	# the shared world keeps going while one gardener looks at the menu
	get_tree().paused = not Net.online()
	show_page("main")


func close() -> void:
	visible = false
	get_tree().paused = false
	if net:
		net.session.stop_listening()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("menu"):
		if _pages["main"].visible:
			if started:
				close()
		else:
			show_page("main")
		get_viewport().set_input_as_handled()


# --- play together (LAN) ----------------------------------------------------------
func _page_together() -> Control:
	var vb := _card("Play together", "Two gardeners, one homestead, on the same local network.")
	_lan_status = _text(vb, "", 14, Color(0.35, 0.45, 0.32))
	_lan_host_btn = _button(vb, "Open my homestead (host)", func() -> void:
		if net == null:
			return
		if Net.is_host():
			net.stop_hosting()
		else:
			net.start_hosting()
			get_tree().paused = false
		_refresh_together())
	_text(vb, "Homesteads found nearby:", 14, Color(0.4, 0.28, 0.22))
	_lan_hosts = VBoxContainer.new()
	_lan_hosts.add_theme_constant_override("separation", 6)
	vb.add_child(_lan_hosts)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	vb.add_child(hb)
	_lan_ip = LineEdit.new()
	_lan_ip.placeholder_text = "Host address, e.g. 192.168.1.20"
	_lan_ip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lan_ip.custom_minimum_size = Vector2(0, 40)
	_lan_ip.text_submitted.connect(func(t: String) -> void: _join(t))
	hb.add_child(_lan_ip)
	_button(hb, "Join", func() -> void: _join(_lan_ip.text))
	_lan_leave_btn = _button(vb, "Leave and return to my own homestead", func() -> void:
		if net:
			net.leave())
	_text(vb, "The host's homestead is the shared one and is saved on the host's computer. Joining keeps your own homestead safe for later.", 12)
	_button(vb, "Back", func() -> void: show_page("main"))
	return vb.get_parent().get_parent()


func _join(address: String) -> void:
	address = address.strip_edges()
	if address == "" or Net.online():
		return
	NetGame.reload_as(get_tree(), Net.Mode.CLIENT, address)


func _refresh_together() -> void:
	if net == null:
		return
	var s := net.session
	if Net.is_host():
		_lan_status.text = "Your homestead is open: %s. Other gardeners can find it in their Play together menu, or join %s." % [s.status, ", ".join(_local_addresses())]
		_lan_host_btn.text = "Close my homestead to visitors"
	elif Net.is_client():
		_lan_status.text = s.status
	else:
		_lan_status.text = "Host to invite a friend, or join a homestead below."
		_lan_host_btn.text = "Open my homestead (host)"
	_lan_host_btn.visible = not Net.is_client()
	_lan_leave_btn.visible = Net.is_client()
	_lan_ip.editable = not Net.online()
	var sig := str(Net.mode) + str(s.found.keys()) + str(s.found.values().map(func(h: Dictionary) -> int: return int(h.get("players", 1))))
	if sig == _lan_sig:
		return
	_lan_sig = sig
	for ch in _lan_hosts.get_children():
		ch.queue_free()
	if Net.online():
		return
	if s.found.is_empty():
		_text(_lan_hosts, "(looking… none yet)", 12)
	for ip: String in s.found:
		var h: Dictionary = s.found[ip]
		var full := int(h.get("players", 1)) >= 2
		var b := _button(_lan_hosts, "%s  ·  %s  ·  %s" % [h.get("name", ip), ip, "full" if full else "join"], func() -> void: _join(ip))
		b.disabled = full


static func _local_addresses() -> Array:
	var out := []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			out.append(a)
	return out if not out.is_empty() else ["this computer's address"]


func _process(delta: float) -> void:
	if not visible or not _pages.has("together") or not (_pages["together"] as Control).visible:
		return
	_lan_refresh -= delta
	if _lan_refresh <= 0.0:
		_lan_refresh = 1.0
		_refresh_together()
