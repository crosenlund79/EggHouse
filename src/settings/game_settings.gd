class_name GameSettings
extends RefCounted
## Player settings (graphics profile, volume, fullscreen) persisted in
## user://settings.cfg, plus the plumbing that makes the graphics profile
## reliable:
##  * The renderer can only change at startup. The chosen profile is written
##    to override.cfg next to the executable (Godot reads it before the
##    renderer starts), so the menu choice applies after a restart.
##  * Launch scripts can force a profile with --rendering-method.
##  * A launch guard detects a High start that never got going (driver crash)
##    and relaunches in Low automatically.

const PATH := "user://settings.cfg"
const GUARD_PATH := "user://launch_guard"
const LOW := "low"
const HIGH := "high"

static var profile_choice := HIGH
static var master_volume := 0.85
static var fullscreen := false
## Set when this run fell back to Low after a failed High start.
static var fell_back := false


static func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		profile_choice = current_profile()
		return
	profile_choice = cfg.get_value("graphics", "profile", current_profile())
	master_volume = cfg.get_value("audio", "master", master_volume)
	fullscreen = cfg.get_value("display", "fullscreen", fullscreen)


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("graphics", "profile", profile_choice)
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.save(PATH)


## The profile actually running: Low = Compatibility (OpenGL) renderer.
static func current_profile() -> String:
	return LOW if RenderingServer.get_current_rendering_method() == "gl_compatibility" else HIGH


static func is_low() -> bool:
	return current_profile() == LOW


static func needs_restart() -> bool:
	return profile_choice != current_profile()


static func apply_runtime() -> void:
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(master_volume, 0.0001)))
	if not DisplayServer.get_name() == "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


static func override_path() -> String:
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://override.cfg")
	return OS.get_executable_path().get_base_dir().path_join("override.cfg")


static func renderer_for(p: String) -> String:
	return "gl_compatibility" if p == LOW else "forward_plus"


## Persists the choice and writes override.cfg so the next start uses it.
## Returns false if override.cfg could not be written (read-only folder);
## the launch scripts still work then.
static func choose_profile(p: String) -> bool:
	profile_choice = p
	save_settings()
	var f := FileAccess.open(override_path(), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string("; Written by EggHouse when the graphics profile is changed in Settings.\n")
	f.store_string("; Delete this file to return to the default (High) renderer.\n")
	f.store_string("[rendering]\n\nrenderer/rendering_method=\"%s\"\n" % renderer_for(p))
	f.close()
	return true


static func renderer_forced_by_command_line() -> bool:
	for a in OS.get_cmdline_args():
		if a.begins_with("--rendering-method") or a.begins_with("--rendering-driver"):
			return true
	return false


## Call first thing at startup. Returns true when the game is relaunching
## in Low (the caller should stop setting up).
static func check_launch_guard(tree: SceneTree) -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	if is_low():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GUARD_PATH))
		return false
	if FileAccess.file_exists(GUARD_PATH) and not renderer_forced_by_command_line():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GUARD_PATH))
		choose_profile(LOW)
		relaunch(tree, LOW, ["--fell-back"])
		return true
	var f := FileAccess.open(GUARD_PATH, FileAccess.WRITE)
	if f:
		f.store_string(Time.get_datetime_string_from_system())
		f.close()
	# Rendering for a few seconds counts as a healthy High start.
	tree.create_timer(6.0, true, false, true).timeout.connect(clear_launch_guard)
	return false


static func clear_launch_guard() -> void:
	if FileAccess.file_exists(GUARD_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GUARD_PATH))


static func relaunch(tree: SceneTree, p: String, extra_user_args: Array = []) -> void:
	var args := PackedStringArray()
	var skip := false
	for a in OS.get_cmdline_args():
		if skip:
			skip = false
			continue
		if a == "--rendering-method" or a == "--rendering-driver":
			skip = true
			continue
		if a.begins_with("--rendering-method=") or a.begins_with("--rendering-driver="):
			continue
		args.append(a)
	args.append("--rendering-method")
	args.append(renderer_for(p))
	var user := Array(OS.get_cmdline_user_args())
	for a in extra_user_args:
		if not a in user:
			user.append(a)
	if not user.is_empty():
		args.append("--")
		for a in user:
			args.append(str(a))
	clear_launch_guard()
	OS.create_process(OS.get_executable_path(), args)
	tree.quit()


static func check_fell_back() -> void:
	fell_back = "--fell-back" in OS.get_cmdline_user_args()
