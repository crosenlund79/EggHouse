extends SceneTree
## Minimal headless test runner (GUT/GdUnit4 could not be installed offline;
## see docs/BACKLOG.md). Runs every `test_*` method of every `test_*.gd` file
## in tests/unit and tests/integration, then exits 0 (all passed) or 1.
##
##   godot --headless --path . --script res://tests/run_tests.gd

const DIRS := ["res://tests/unit", "res://tests/integration"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var passed := 0
	var failed := 0
	for dir in DIRS:
		for file in _test_files(dir):
			var script: GDScript = load(dir.path_join(file))
			for m in script.get_script_method_list():
				var method: String = m["name"]
				if not method.begins_with("test_"):
					continue
				var t = script.new()
				t.tree = self
				await t.call(method)
				if t.has_method("cleanup"):
					await t.cleanup()
				if t.failures.is_empty():
					passed += 1
					print("  PASS  %s::%s" % [file, method])
				else:
					failed += 1
					print("  FAIL  %s::%s" % [file, method])
					for f in t.failures:
						print("        - " + f)
	print("\n%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _test_files(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(dir):
		if f.begins_with("test_") and f.ends_with(".gd"):
			out.append(f)
	out.sort()
	return out
