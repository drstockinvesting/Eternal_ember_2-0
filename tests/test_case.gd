class_name TestCase
extends RefCounted
## Minimal assertion helpers. The runner sets `runner` and `current_test`.

var runner: Node = null
var failures: Array[String] = []
var checks := 0


func check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)


func eq(a: Variant, b: Variant, msg: String) -> void:
	check(a == b, "%s (got %s, expected %s)" % [msg, str(a), str(b)])


func near(a: float, b: float, eps: float, msg: String) -> void:
	check(absf(a - b) <= eps, "%s (got %f, expected %f)" % [msg, a, b])
