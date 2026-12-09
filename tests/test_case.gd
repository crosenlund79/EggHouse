extends RefCounted
## Base for tests run by tests/run_tests.gd: a fresh instance per test method.

var tree: SceneTree
var failures: Array[String] = []


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)


func check_near(actual: float, expected: float, tol: float, msg: String) -> void:
	if absf(actual - expected) > tol:
		failures.append("%s (expected %.3f ± %.3f, got %.3f)" % [msg, expected, tol, actual])


func physics_frames(n: int) -> void:
	for i in n:
		await tree.physics_frame
