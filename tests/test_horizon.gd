extends SceneTree
## godot --headless --path . -s tests/test_horizon.gd

var _failed := 0

func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	_failed += 0 if ok else 1

# a camera at the origin, 2 m up; a ridge 20 m east, 6 m high, 4 m thick and 20 m long; flat ground at 0 elsewhere
func _ground(x: float, z: float) -> float:
	return 6.0 if x > 20.0 and x < 24.0 and absf(z) < 10.0 else 0.0

func _build(h: OpenGrassHorizon, at: Vector3) -> void:
	h.begin(at, 96.0)
	while not h.build(_ground, 16):
		pass

func _init() -> void:
	var h := OpenGrassHorizon.new()
	check(not h.valid and not h.trusts(Vector3.ZERO), "nothing is trusted before a table exists")
	var eye := Vector3(0, 2, 0)
	_build(h, eye)
	check(h.valid and h.trusts(eye), "a built table is trusted at its own position")
	check(h.trusts(eye + Vector3(1.0, 0, 0)) and not h.trusts(eye + Vector3(OpenGrassHorizon.RESERVE + 1.0, 0, 0)), "and a little way off, not far")
	check(not h.wants_update(eye + Vector3(1, 0, 0)) and h.wants_update(eye + Vector3(2, 0, 0)), "rebuilt after walking a little")

	var table := h.image()
	check(table.get_size() == Vector2i(OpenGrassHorizon.DISTANCES, OpenGrassHorizon.AZIMUTHS), "the table as an image: distances across, directions down")
	check(is_equal_approx(table.get_pixel(5, 9).r, h.slopes[9 * OpenGrassHorizon.DISTANCES + 5]), "and a pixel is the table's cell")

	# behind the ridge: 40 to 48 m east, 1 m of grass on flat ground
	check(h.hides(Rect2(40, -4, 8, 8), 1.0), "a tile behind the ridge is hidden")
	check(h.hides(Rect2(40, -4, 8, 8), 2.5), "even with blades up to a little over the eye")
	check(not h.hides(Rect2(40, -4, 8, 8), 30.0), "but not a tall tower there")
	check(not h.hides(Rect2(8, -4, 8, 8), 1.0), "a tile in front of the ridge is drawn")
	check(not h.hides(Rect2(-48, -4, 8, 8), 1.0), "a tile on the other side is drawn")
	check(not h.hides(Rect2(40, 30, 8, 8), 1.0), "a tile off to the side of the ridge is drawn")
	check(not h.hides(Rect2(-4, -4, 8, 8), 1.0), "the tile under the camera is drawn")
	check(not h.hides(Rect2(20, -4, 8, 8), 1.0), "the ridge itself is drawn")

	# flat land hides nothing, whatever the height of the eye
	var flat := OpenGrassHorizon.new()
	flat.begin(Vector3(0, 10, 0), 96.0)
	while not flat.build(func(_x: float, _z: float) -> float: return 0.0, 16):
		pass
	var any := false
	for x in range(-80, 80, 8):
		for z in range(-80, 80, 8):
			any = any or flat.hides(Rect2(x, z, 8, 8), 2.0)
	check(not any, "flat ground hides nothing")

	# the table is not changed while a new one is being built
	var before := h.slopes.duplicate()
	h.begin(Vector3(3, 2, 0), 96.0)
	h.build(_ground, 16)
	check(h.slopes == before and h.building(), "the old table stays until the new one is complete")

	# in the node: a heightmap with a wall of hills
	var img := Image.create_empty(256, 256, false, Image.FORMAT_RF)
	for y in 256:
		for x in 256:
			img.set_pixel(x, y, Color(1.0 if x >= 160 and x < 168 else 0.0, 0, 0))
	var g := OpenGrass3D.new()
	g.heightmap = ImageTexture.create_from_image(img)
	g.terrain_rect = Rect2(-128, -128, 256, 256)
	g.height_scale = 12.0
	check(g._load_ground(), "the heightmap loads as floats")
	check(is_equal_approx(g._ground(33.0, 0.0), 12.0) and is_equal_approx(g._ground(-50.0, 7.0), 0.0), "ground height at the ridge and off it")
	check(g._compute_top(Vector2i(4, 0)) > 12.0 and g._compute_top(Vector2i(-4, 0)) < 3.0, "a tile's top follows the highest ground under it")
	g.free()
	print("%d failed" % _failed)
	quit(_failed)
