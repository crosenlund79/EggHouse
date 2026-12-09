class_name Soundscape
extends Node3D
## Gentle ambience (birds, wind), station ambiences placed in the world and
## one-shot effects such as splashes and nest rustles.

var resolver: AssetResolver
var _splash: AudioStreamPlayer3D
var _rustle: AudioStreamPlayer3D


func build(res: AssetResolver, greenhouse_pos: Vector3, ice_pos: Vector3, cottage_pos: Vector3, nest_pos: Vector3) -> void:
	name = "Soundscape"
	resolver = res
	_loop2d("ambience_birds", -9.0)
	_loop2d("ambience_wind", -15.0)
	_loop3d("greenhouse_warmth", greenhouse_pos + Vector3(0, 1, 0), -8.0, 3.5)
	_loop3d("water_lapping", ice_pos + Vector3(0, 0.2, 0), -6.0, 3.0)
	_loop3d("hearth_crackle", cottage_pos + Vector3(1.6, 1.5, 0.8), -12.0, 2.5)
	_splash = _player3d(ice_pos, 6.0)
	_splash.stream = res.get_audio("splash")
	_rustle = _player3d(nest_pos, 4.0)
	_rustle.stream = res.get_audio("nest_rustle")


func _loop2d(sound: String, db: float) -> void:
	var s: AudioStream = resolver.get_audio(sound, true)
	if not s:
		return
	var p := AudioStreamPlayer.new()
	p.name = sound
	p.stream = s
	p.volume_db = db
	p.autoplay = true
	add_child(p)


func _loop3d(sound: String, pos: Vector3, db: float, unit: float) -> void:
	var s: AudioStream = resolver.get_audio(sound, true)
	if not s:
		return
	var p := _player3d(pos, unit)
	p.name = sound
	p.stream = s
	p.volume_db = db
	p.autoplay = true


func _player3d(pos: Vector3, unit: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.position = pos
	p.unit_size = unit
	p.max_distance = 40.0
	add_child(p)
	return p


func play_splash(pos: Vector3, strength: float) -> void:
	if not _splash.stream:
		return
	_splash.global_position = pos
	_splash.volume_db = linear_to_db(clampf(strength, 0.2, 1.0))
	_splash.pitch_scale = randf_range(0.9, 1.1)
	_splash.play()


func play_rustle() -> void:
	if _rustle.stream:
		_rustle.pitch_scale = randf_range(0.9, 1.1)
		_rustle.play()
