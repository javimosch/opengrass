extends SceneTree
## godot --headless --path . -s tests/test_horizon_node.gd
## The real node in a scene: a 20 m wall of ground 20 m east of the camera hides the tiles behind it.

var _failed := 0

func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	_failed += 0 if ok else 1

func _frames(n: int) -> void:
	for i in n:
		await process_frame

# tiles whose whole square lies in the world x range
func _hidden_between(g: OpenGrass3D, from: float, to: float) -> Array[int]:
	var seen := 0
	var hidden := 0
	for t in g._tiles:
		var x := t.global_position.x
		if x >= from and x + g.tile_size <= to:
			seen += 1
			hidden += 0 if t.visible else 1
	return [seen, hidden]

func _initialize() -> void:
	var img := Image.create_empty(256, 256, false, Image.FORMAT_RF)
	for y in 256:
		for x in 256:
			img.set_pixel(x, y, Color(1.0 if x >= 148 and x < 156 else 0.0, 0, 0)) # world x 20..28
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(0, 2, 0)
	cam.current = true
	var g := OpenGrass3D.new()
	g.radius = 40.0
	g.heightmap = ImageTexture.create_from_image(img)
	g.terrain_rect = Rect2(-128, -128, 256, 256)
	g.height_scale = 20.0
	root.add_child(g)

	await _frames(120)
	var behind := _hidden_between(g, 32.0, 100.0)
	var before := _hidden_between(g, -100.0, 16.0)
	check(behind[0] > 0 and behind[1] == behind[0], "every tile behind the wall is hidden (%d of %d)" % [behind[1], behind[0]])
	check(before[0] > 0 and before[1] == 0, "no tile on the camera's side is hidden (%d of %d)" % [before[1], before[0]])
	check(g.culled_tile_count() == behind[1], "culled_tile_count counts them (%d)" % g.culled_tile_count())
	check(g._material.get_shader_parameter(&"use_horizon") == false, "blade culling is off by default")
	g.blade_horizon_culling = true
	await _frames(2)
	check(g._material.get_shader_parameter(&"use_horizon") == true, "and the shader is told to test blades when asked")

	g.blade_horizon_culling = false
	await _frames(2)
	check(g._material.get_shader_parameter(&"use_horizon") == false and g.culled_tile_count() > 0, "blade culling off again, tile culling stays")

	g.horizon_culling = false
	await _frames(2)
	check(g.culled_tile_count() == 0 and g.blade_count() > 0, "horizon culling off shows every tile")
	g.horizon_culling = true

	# the other side of the wall: now the tiles west of it are hidden
	cam.position = Vector3(40, 2, 0) # the field reaches 40 m: the tiles west of the wall are still in it
	await _frames(120)
	var west := _hidden_between(g, -100.0, 16.0)
	check(west[0] > 0 and west[1] == west[0], "from behind the wall, the tiles beyond it are hidden (%d of %d)" % [west[1], west[0]])

	# a camera that jumps away is not trusted until the table catches up
	cam.position = Vector3(-8, 2, 0)
	await _frames(1)
	check(g.culled_tile_count() == 0, "a camera far from the table sees every tile")
	await _frames(120)
	check(g.culled_tile_count() > 0, "and the table catches up")

	# flat ground: nothing to hide behind
	g.heightmap = null
	await _frames(120)
	check(g.culled_tile_count() == 0, "no heightmap, nothing hidden")
	print("%d failed" % _failed)
	quit(_failed)
