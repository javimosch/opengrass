extends SceneTree
## godot --headless --path . -s tests/test_walk.gd
## The walk demo's controller: keys in, character and animation out.

var _failed := 0

func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	_failed += 0 if ok else 1

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _press(key: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.keycode = key
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _initialize() -> void:
	var demo: Node3D = load("res://demo/walk.tscn").instantiate()
	root.add_child(demo)
	await _frames(5)
	var start: Vector3 = demo._pos
	check(demo._player.current_animation == "idle", "he starts standing")
	check(demo._hero.get_child_count() > 0 and demo._player.has_animation("run") and demo._player.has_animation("walk"), "the character and the three clips are in")

	_press(KEY_W, true)
	await _frames(240) # headless frames are short: this is a few seconds
	var forward := Vector3(-sin(demo._yaw), 0, -cos(demo._yaw))
	var moved: Vector3 = demo._pos - start
	check(moved.dot(forward) > 3.0, "W runs forward, away from the camera (%.1f m)" % moved.dot(forward))
	check(demo._player.current_animation == "run" and demo._speed > demo.RUN * 0.95, "at run speed, with the run clip (%.1f m/s)" % demo._speed)
	var scale: float = demo._player.speed_scale
	var covered: float = demo.ANIMS.get_animation("run").get_meta("speed") * demo.HERO_SCALE
	check(absf(scale * covered - demo._speed) < 0.05, "the clip is played as fast as the ground goes (x%.1f)" % scale)
	check(absf(demo._pos.y - demo._grass.height_at(demo._pos.x, demo._pos.z)) < 0.01, "his feet follow the hills")

	_press(KEY_SHIFT, true)
	await _frames(60)
	check(demo._player.current_animation == "walk" and absf(demo._speed - demo.WALK) < 0.1, "Shift walks (%.1f m/s)" % demo._speed)
	_press(KEY_SHIFT, false)

	_press(KEY_W, false)
	await _frames(60)
	check(demo._speed == 0.0 and demo._player.current_animation == "idle", "released: he stops and stands")

	var at: Vector3 = demo._pos
	_press(KEY_D, true)
	await _frames(200)
	var right := Vector3(cos(demo._yaw), 0, -sin(demo._yaw))
	check((demo._pos - at).dot(right) > 2.0, "D runs to the right of the camera")
	_press(KEY_D, false)
	await _frames(30)

	# the mouse turns the camera, and then W goes the new way
	demo._yaw += PI / 2.0
	at = demo._pos
	_press(KEY_W, true)
	await _frames(60)
	forward = Vector3(-sin(demo._yaw), 0, -cos(demo._yaw))
	check((demo._pos - at).normalized().dot(forward) > 0.8, "after the camera turns, W follows it")
	_press(KEY_W, false)

	# the field has an edge
	demo._pos = Vector3(demo.SIZE / 2.0 - 13.0, 0, 0)
	demo._heading = PI / 2.0
	_press(KEY_W, true)
	demo._yaw = PI / 2.0 * -1.0 # forward = +X
	await _frames(120)
	check(demo._pos.x <= demo.SIZE / 2.0 - 12.0 + 0.001, "he stops at the edge of the field (x %.1f)" % demo._pos.x)
	_press(KEY_W, false)
	check(demo._cam.position.y > demo._height(demo._cam.position.x, demo._cam.position.z), "the camera stays above the ground")

	print("%d failed" % _failed)
	quit(_failed)
