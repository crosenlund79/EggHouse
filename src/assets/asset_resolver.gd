class_name AssetResolver
extends RefCounted
## Single entry point for replaceable graphics and audio (see assets/README.md).
##
## Lookup for a logical name such as "egg_shell" or "footstep":
##   1. user override   <override_root>/graphics/egg_shell.png
##                      <override_root>/audio/footstep.ogg (or .wav)
##   2. packaged fallback res://assets/graphics/template_egg_shell.png
##                        res://assets/audio/template_footstep.ogg (or .wav)
## Overrides are loaded at runtime (never imported), resolved once and cached
## for the session, so changes take effect after restarting the game.

const GRAPHICS_EXTENSIONS := ["png"]
const AUDIO_EXTENSIONS := ["ogg", "wav"]
const FALLBACK_GRAPHICS := "res://assets/graphics"
const FALLBACK_AUDIO := "res://assets/audio"

var override_root: String
var _cache := {}
## Names of assets that were served from the override folder (for diagnostics).
var overridden: Array[String] = []


func _init(root := "") -> void:
	override_root = root if root != "" else default_override_root()


## The override folder: the project's custom/ folder while developing,
## custom/ next to the executable in an exported Windows/Linux game.
static func default_override_root() -> String:
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://custom")
	return OS.get_executable_path().get_base_dir().path_join("custom")


func get_texture(logical_name: String) -> Texture2D:
	var key := "g:" + logical_name
	if _cache.has(key):
		return _cache[key]
	var tex: Texture2D = null
	for ext in GRAPHICS_EXTENSIONS:
		var path := override_root.path_join("graphics").path_join(logical_name + "." + ext)
		if FileAccess.file_exists(path):
			var img := Image.load_from_file(path)
			if img and not img.is_empty():
				img.generate_mipmaps()
				tex = ImageTexture.create_from_image(img)
				overridden.append(logical_name)
				break
			push_warning("AssetResolver: invalid graphics override '%s', using fallback" % path)
	if tex == null:
		tex = _fallback(FALLBACK_GRAPHICS, logical_name, GRAPHICS_EXTENSIONS) as Texture2D
	_cache[key] = tex
	return tex


func get_audio(logical_name: String, loop := false) -> AudioStream:
	var key := "a:%s:%s" % [logical_name, loop]
	if _cache.has(key):
		return _cache[key]
	var stream: AudioStream = null
	for ext in AUDIO_EXTENSIONS:
		var path := override_root.path_join("audio").path_join(logical_name + "." + ext)
		if FileAccess.file_exists(path):
			stream = _load_audio_file(path, ext)
			if stream:
				overridden.append(logical_name)
				break
			push_warning("AssetResolver: invalid audio override '%s', using fallback" % path)
	if stream == null:
		var res := _fallback(FALLBACK_AUDIO, logical_name, AUDIO_EXTENSIONS)
		if res is AudioStream:
			stream = (res as AudioStream).duplicate()
	if stream:
		_set_loop(stream, loop)
	_cache[key] = stream
	return stream


static func _load_audio_file(path: String, ext: String) -> AudioStream:
	match ext:
		"ogg":
			var s := AudioStreamOggVorbis.load_from_file(path)
			if s and s.get_length() > 0.0:
				return s
		"wav":
			var w := AudioStreamWAV.load_from_file(path)
			if w and w.get_length() > 0.0:
				return w
	return null


static func _set_loop(stream: AudioStream, loop: bool) -> void:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = loop
	elif stream is AudioStreamWAV:
		var w := stream as AudioStreamWAV
		if loop:
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = int(w.get_length() * w.mix_rate)
		else:
			w.loop_mode = AudioStreamWAV.LOOP_DISABLED


static func _fallback(folder: String, logical_name: String, exts: Array) -> Resource:
	for ext in exts:
		var path := folder.path_join("template_" + logical_name + "." + ext)
		if ResourceLoader.exists(path):
			return load(path)
	push_warning("AssetResolver: no fallback for '%s'" % logical_name)
	return null
