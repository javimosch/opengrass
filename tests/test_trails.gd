extends SceneTree
## godot --headless --path . -s tests/test_trails.gd

var _failed := 0

func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	_failed += 0 if ok else 1

func _init() -> void:
	var t := OpenGrassTrails.new()
	var here := Vector2(3, -5)
	t.stamp(here, 1.0)
	check(t.amount_at(here) > 0.95, "a stamp flattens")
	check(t.amount_at(here + Vector2(4, 0)) == 0.0, "only where it was")
	check(t.amount_at(here + Vector2(t.size, 0)) == 0.0, "no copy one window further")
	t.now += t.recovery * 0.7
	check(t.amount_at(here) > 0.1 and t.amount_at(here) < 0.9, "half way up")
	t.now += t.recovery
	check(t.amount_at(here) == 0.0, "stands up again")
	t.recovery = 0.0
	check(t.amount_at(here) > 0.95, "recovery 0 never forgets")
	t.follow(Vector2(30, 0))
	check(t.amount_at(here) > 0.95, "kept while inside the window")
	t.follow(Vector2(80, 0))
	check(t.amount_at(here) == 0.0, "dropped once outside")
	check(t.amount_at(here + Vector2(t.size, 0)) == 0.0, "its cell is clean for the new ground")
	t.follow(Vector2.ZERO)
	check(t.amount_at(here) == 0.0, "and does not come back")
	t.stamp(here, 1.0, Vector2.RIGHT)
	var v := t.image.get_pixel(posmod(floori(here.x / t.cell()), 256), posmod(floori(here.y / t.cell()), 256))
	check(v.r > 0.5, "grass lies the way the body went")
	var g := OpenGrass3D.new()
	g.flatten_at(Vector3(1, 0, 1), 2.0)
	check(g.flattened_at(Vector3(1, 0, 1)) > 0.95, "flatten_at / flattened_at on the node")
	g.free()
	print("%d failed" % _failed)
	quit(_failed)
