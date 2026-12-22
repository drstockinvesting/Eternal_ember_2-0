extends SceneTree
## Headless test runner.
##   godot --headless --path . -s res://tests/run_tests.gd -- --test
## Exit code 0 = all passed.

const TEST_FILES := [
	"res://tests/test_items.gd",
	"res://tests/test_progression.gd",
	"res://tests/test_combat.gd",
	"res://tests/test_style.gd",
	"res://tests/test_gameplay.gd",
	"res://tests/test_bot.gd",
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var total_checks := 0
	var failed_tests := 0
	var ran := 0
	for path in TEST_FILES:
		var script: GDScript = load(path)
		if script == null:
			print("FAIL could not load ", path)
			failed_tests += 1
			continue
		for m in script.get_script_method_list():
			var name: String = m["name"]
			if not name.begins_with("test_"):
				continue
			var t: TestCase = script.new()
			t.runner = root
			await t.call(name)
			ran += 1
			total_checks += t.checks
			if t.failures.is_empty():
				print("  ok   %s::%s" % [path.get_file(), name])
			else:
				failed_tests += 1
				print("  FAIL %s::%s" % [path.get_file(), name])
				for f in t.failures:
					print("         - ", f)
	print("\n%d tests, %d checks, %d failed" % [ran, total_checks, failed_tests])
	quit(1 if failed_tests > 0 else 0)
