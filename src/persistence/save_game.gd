class_name SaveGame
extends RefCounted
## Saves and restores the homestead between sessions (offline or as host):
## acorns and upgrades, the current egg or creature with its condition and
## progress, the garden, stations, pantry, droppings, tools and weather.
## Nothing is simulated while the game is closed: the world simply resumes.
## The keeper's scrapbook keeps its own file (KeeperProgress).
##
## Scripted runs (bots, screenshot tours) use a separate file and never
## touch the player's homestead.

const PATH := "user://homestead.save"
const SCRIPTED_PATH := "user://scripted/homestead.save"
const VERSION := 3

static var path := PATH


static func exists() -> bool:
	return FileAccess.file_exists(path)


static func write(data: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var cfg := ConfigFile.new()
	cfg.set_value("save", "version", VERSION)
	cfg.set_value("save", "saved_at", Time.get_datetime_string_from_system())
	for k: String in data:
		cfg.set_value("world", k, data[k])
	var tmp := path + ".tmp"
	if cfg.save(tmp) != OK:
		return false
	# replace atomically so a crash mid-save never corrupts the homestead
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))
	return true


static func read() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return {}
	if int(cfg.get_value("save", "version", 0)) > VERSION:
		return {}
	var out := {}
	if cfg.has_section("world"):
		for k in cfg.get_section_keys("world"):
			out[k] = cfg.get_value("world", k)
	return out


static func erase() -> void:
	if exists():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
