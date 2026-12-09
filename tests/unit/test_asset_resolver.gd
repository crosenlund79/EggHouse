extends "res://tests/test_case.gd"
## Uses an injected temporary override root under user://, never custom/.

const TEMPLATE_PNG_WIDTH := 1024  # assets/graphics/template_egg_shell.png

var root: String


func _init() -> void:
	root = OS.get_user_data_dir().path_join("test_overrides_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(root.path_join("graphics"))
	DirAccess.make_dir_recursive_absolute(root.path_join("audio"))


func cleanup() -> void:
	for sub in ["graphics", "audio"]:
		var d := root.path_join(sub)
		for f in DirAccess.get_files_at(d):
			DirAccess.remove_absolute(d.path_join(f))
		DirAccess.remove_absolute(d)
	DirAccess.remove_absolute(root)


func _write_png(path: String, size: int) -> void:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 0, 1))
	img.save_png(path)


func _write_bytes(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _write_wav(path: String) -> void:
	var rate := 22050
	var n := rate / 10
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(sin(i * 0.2) * 8000.0))
	var h := PackedByteArray()
	h.resize(44)
	h.encode_u32(0, 0x46464952)  # "RIFF"
	h.encode_u32(4, 36 + data.size())
	h.encode_u32(8, 0x45564157)  # "WAVE"
	h.encode_u32(12, 0x20746d66)  # "fmt "
	h.encode_u32(16, 16)
	h.encode_u16(20, 1)
	h.encode_u16(22, 1)
	h.encode_u32(24, rate)
	h.encode_u32(28, rate * 2)
	h.encode_u16(32, 2)
	h.encode_u16(34, 16)
	h.encode_u32(36, 0x61746164)  # "data"
	h.encode_u32(40, data.size())
	_write_bytes(path, h + data)


func test_injected_root_is_used() -> void:
	var r := AssetResolver.new(root)
	check(r.override_root == root, "injected override root is kept")


func test_default_root_in_project_is_custom_folder() -> void:
	# Tests run with the editor binary, so the development root applies.
	check(OS.has_feature("editor"), "tests expect the editor binary")
	check(AssetResolver.default_override_root() == ProjectSettings.globalize_path("res://custom"), "dev root is res://custom")
	check(AssetResolver.new().override_root == AssetResolver.default_override_root(), "default constructor uses default root")


func test_missing_override_uses_template_fallback() -> void:
	var r := AssetResolver.new(root)
	var tex := r.get_texture("egg_shell")
	check(tex != null, "fallback texture loads")
	check(tex != null and tex.resource_path == "res://assets/graphics/template_egg_shell.png", "fallback is the template file")
	var snd := r.get_audio("egg_knock")
	check(snd is AudioStreamOggVorbis, "fallback audio loads")
	check(r.overridden.is_empty(), "nothing reported as overridden")


func test_png_override_takes_precedence() -> void:
	_write_png(root.path_join("graphics/egg_shell.png"), 4)
	var r := AssetResolver.new(root)
	var tex := r.get_texture("egg_shell")
	check(tex is ImageTexture, "override is loaded at runtime")
	check(tex != null and tex.get_width() == 4, "override image used, not template")
	check(r.overridden.has("egg_shell"), "reported as overridden")


func test_invalid_png_override_falls_back() -> void:
	_write_bytes(root.path_join("graphics/egg_shell.png"), "not a png".to_utf8_buffer())
	var r := AssetResolver.new(root)
	var tex := r.get_texture("egg_shell")
	check(tex != null and tex.get_width() == TEMPLATE_PNG_WIDTH, "invalid override falls back to template")
	check(not r.overridden.has("egg_shell"), "invalid override not reported")


func test_ogg_override_takes_precedence() -> void:
	_write_bytes(root.path_join("audio/egg_knock.ogg"), FileAccess.get_file_as_bytes("res://assets/audio/template_egg_murmur.ogg"))
	var r := AssetResolver.new(root)
	var snd := r.get_audio("egg_knock")
	check(snd is AudioStreamOggVorbis, "ogg override loads")
	check(snd != null and snd.resource_path == "", "runtime-loaded, not the packaged resource")
	check(r.overridden.has("egg_knock"), "reported as overridden")


func test_wav_override_is_supported() -> void:
	_write_wav(root.path_join("audio/splash.wav"))
	var r := AssetResolver.new(root)
	var snd := r.get_audio("splash", true)
	check(snd is AudioStreamWAV, "wav override loads")
	check(snd is AudioStreamWAV and (snd as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "loop requested on wav")
	check(r.overridden.has("splash"), "reported as overridden")


func test_ogg_preferred_over_wav_when_both_exist() -> void:
	_write_bytes(root.path_join("audio/splash.ogg"), FileAccess.get_file_as_bytes("res://assets/audio/template_egg_murmur.ogg"))
	_write_wav(root.path_join("audio/splash.wav"))
	var r := AssetResolver.new(root)
	check(r.get_audio("splash") is AudioStreamOggVorbis, "ogg checked first")


func test_invalid_audio_override_falls_back() -> void:
	_write_bytes(root.path_join("audio/splash.ogg"), "garbage".to_utf8_buffer())
	var r := AssetResolver.new(root)
	var snd := r.get_audio("splash")
	check(snd is AudioStreamOggVorbis and snd.get_length() > 0.1, "falls back to template splash")
	check(not r.overridden.has("splash"), "invalid override not reported")


func test_loop_flag_applies_without_touching_shared_resource() -> void:
	var r := AssetResolver.new(root)
	var looped := r.get_audio("ambience_wind", true) as AudioStreamOggVorbis
	var once := r.get_audio("ambience_wind", false) as AudioStreamOggVorbis
	check(looped != null and looped.loop, "looping variant loops")
	check(once != null and not once.loop, "one-shot variant does not loop")


func test_results_are_cached_for_the_session() -> void:
	var path := root.path_join("graphics/egg_shell.png")
	_write_png(path, 4)
	var r := AssetResolver.new(root)
	var first := r.get_texture("egg_shell")
	DirAccess.remove_absolute(path)
	check(r.get_texture("egg_shell") == first, "same texture until restart (no hot reload)")


func test_unknown_asset_returns_null_without_crashing() -> void:
	var r := AssetResolver.new(root)
	check(r.get_texture("does_not_exist") == null, "unknown texture is null")
	check(r.get_audio("does_not_exist") == null, "unknown audio is null")
