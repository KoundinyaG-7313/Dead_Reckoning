extends RefCounted

# Minimal assertion helper for headless Godot SceneTree tests.

var passed: int = 0
var failed: int = 0
var test_name: String = ""


func _init(p_name: String = "test") -> void:
	test_name = p_name


func is_true(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("[FAIL] %s: %s" % [test_name, msg])


func is_false(cond: bool, msg: String) -> void:
	is_true(not cond, msg)


func eq(actual, expected, msg: String) -> void:
	if actual == expected:
		passed += 1
	else:
		failed += 1
		printerr("[FAIL] %s: %s (expected=%s actual=%s)" % [test_name, msg, str(expected), str(actual)])


func near(actual: float, expected: float, eps: float, msg: String) -> void:
	if is_finite(actual) and absf(actual - expected) <= eps:
		passed += 1
	else:
		failed += 1
		printerr("[FAIL] %s: %s (expected=%f actual=%f eps=%f)" % [test_name, msg, expected, actual, eps])


func is_finite_f(v: float, msg: String) -> void:
	is_true(is_finite(v), "%s (value=%s)" % [msg, str(v)])


func is_finite_v3(v: Vector3, msg: String) -> void:
	is_true(is_finite(v.x) and is_finite(v.y) and is_finite(v.z), "%s (value=%s)" % [msg, str(v)])


func finish(tree: SceneTree) -> void:
	if failed == 0:
		print("[PASS] %s (%d assertions)" % [test_name, passed])
		tree.quit(0)
	else:
		printerr("[FAIL] %s (%d passed, %d failed)" % [test_name, passed, failed])
		tree.quit(1)
