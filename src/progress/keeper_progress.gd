class_name KeeperProgress
extends RefCounted
## Lightweight progression across life cycles: keeper points, a rank and
## an album of released creatures. Ranks unlock new egg shell colourings.
## Persisted in user://progress.cfg (only between cycles; an in-progress
## egg or creature is not saved in this milestone).

const PATH := "user://progress.cfg"

var points := 0
var album := []  # [{name, species, trait, score, stage}]
var path := PATH


func _init(file_path := PATH) -> void:
	path = file_path


func load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	points = cfg.get_value("keeper", "points", 0)
	album = cfg.get_value("keeper", "album", [])


func save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("keeper", "points", points)
	cfg.set_value("keeper", "album", album)
	cfg.save(path)


func add_points(p: int) -> void:
	points = maxi(0, points + p)


func rank_index() -> int:
	var idx := 0
	for i in Balance.RANKS.size():
		if points >= int(Balance.RANKS[i][0]):
			idx = i
	return idx


func rank_name() -> String:
	return Balance.RANKS[rank_index()][1]


## Points needed for the next rank, or -1 at the top.
func next_rank_at() -> int:
	var i := rank_index() + 1
	return int(Balance.RANKS[i][0]) if i < Balance.RANKS.size() else -1


func record(entry: Dictionary) -> void:
	album.append(entry)
