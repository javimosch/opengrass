extends Node3D
## Demo: pick a grass and a quality, drive the time of day and the wind. WASD / QE fly, right mouse looks, H hides the panel.
## Left click flattens a blast; C clears the trails.
## Args after "--": --preset= --quality= --hour= --wind= --eye=x,y,z --pitch=deg
##   --shot=out.png [--frames=90]     one still, then quit
##   --bench=out.json [--shots=dir] [--only=tag_prefix] [--warmup=n] [--samples=n] [--relief=metres]   measure every quality and grass, then quit

const SIZE := 512.0
const WARMUP_DEFAULT := 90
const SAMPLES_DEFAULT := 240
const GROUND_SHADER := """
shader_type spatial;
uniform sampler2D patches : repeat_enable, filter_linear_mipmap;
uniform sampler2D road_mask : filter_linear, repeat_disable;
uniform float rect_size = 512.0;
uniform vec3 tint : source_color;
uniform vec3 dirt : source_color = vec3(0.36, 0.27, 0.18);
varying vec2 at;
void vertex() { at = VERTEX.xz; }
void fragment() {
	float n = texture(patches, at / 45.0).r;
	float grass = textureLod(road_mask, at / rect_size + 0.5, 0.0).r;
	ALBEDO = mix(dirt * (0.8 + 0.3 * n), tint * (0.55 + 0.9 * n), grass);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
"""

var _noise := FastNoiseLite.new()
var _cam := Camera3D.new()
var _ball := MeshInstance3D.new()
var _cart := MeshInstance3D.new()
var _grass := OpenGrass3D.new()
var _ground := ShaderMaterial.new()
var _mask: ImageTexture
var _sun := DirectionalLight3D.new()
var _env := Environment.new()
var _sky := ProceduralSkyMaterial.new()
var _ridge := StandardMaterial3D.new()
var _label := Label.new()
var _panel: Control
var _time := 0.0
var _frames := 0
var _hour := 19.1
var _cycle := false
var _hour_slider: HSlider
var _args := {}
var RELIEF := 9.0 # metres of height; --relief=40 for steep hills (a test for horizon culling)
var _bench: Array = []
var _results: Array = []
var _times: Array[float] = []
var _gpu: Array[float] = []
var _step := -1

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""
	RELIEF = float(_args.get("relief", RELIEF))
	_noise.frequency = 0.012
	_noise.seed = 4
	_add_world()
	var map := _heightmap()
	_add_ground()
	_add_ridge()

	_grass.heightmap = map
	_grass.terrain_rect = Rect2(-SIZE / 2, -SIZE / 2, SIZE, SIZE)
	_grass.height_scale = RELIEF
	_grass.wind_direction = Vector2(-1.0, 0.3)
	_grass.wind_strength = float(_args.get("wind", "0.75"))
	_grass.apply_preset(_args.get("preset", "steppe"))
	_grass.apply_quality(_args.get("quality", "high"))
	_mask = _road_mask()
	_grass.mask = _mask
	_grass.mask_rect = _grass.terrain_rect
	_ground.set_shader_parameter(&"road_mask", _mask)
	_ground.set_shader_parameter(&"rect_size", SIZE)
	add_child(_grass)

	var sphere := SphereMesh.new()
	sphere.radius = 0.7
	sphere.height = 1.4
	_add_mover(_ball, sphere, Color(0.75, 0.16, 0.1), 1.3)
	var box := BoxMesh.new()
	box.size = Vector3(1.8, 1.0, 3.2)
	_add_mover(_cart, box, Color(0.18, 0.22, 0.16), 2.0)

	var eye := _vec(_args.get("eye", "0,3.5,9"))
	_cam.position = Vector3(eye.x, _height(eye.x, eye.z) + eye.y, eye.z)
	_cam.rotation_degrees.x = float(_args.get("pitch", "-12"))
	_cam.fov = 65
	add_child(_cam)
	_set_hour(float(_args.get("hour", "19.1")))
	_add_ui()
	if _args.has("bench"):
		_start_bench()
	if _args.has("shot"):
		_panel.visible = false

func _add_mover(node: MeshInstance3D, mesh: PrimitiveMesh, color: Color, radius: float) -> void:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	mesh.material = paint
	node.mesh = mesh
	var body := OpenGrassBody3D.new()
	body.radius = radius
	node.add_child(body)
	add_child(node)

func _vec(s: String) -> Vector3:
	var p := s.split_floats(",")
	return Vector3(p[0], p[1], p[2])

func _height(x: float, z: float) -> float:
	return (_noise.get_noise_2d(x, z) * 0.5 + 0.5) * RELIEF

func _heightmap() -> ImageTexture:
	var n := int(SIZE) + 1
	var img := Image.create_empty(n, n, false, Image.FORMAT_RF)
	for y in n:
		for x in n:
			img.set_pixel(x, y, Color(_height(x - SIZE / 2, y - SIZE / 2) / RELIEF, 0, 0))
	return ImageTexture.create_from_image(img)

# a winding dirt road and a bare yard
func _road_mask() -> ImageTexture:
	var n := int(SIZE) * 2
	var img := Image.create_empty(n, n, false, Image.FORMAT_R8)
	img.fill(Color.WHITE)
	for y in n:
		var z := y * 0.5 - SIZE / 2
		var road := -9.0 + sin(z * 0.07) * 6.0
		for x in range(maxi(0, int((road - 4.0 + SIZE / 2) * 2)), mini(n, int((road + 4.0 + SIZE / 2) * 2))):
			var off := absf(x * 0.5 - SIZE / 2 - road)
			img.set_pixel(x, y, Color(smoothstep(1.4, 2.8, off), 0, 0))
	for y in range(-12, 13):
		for x in range(-12, 13):
			var p := Vector2(x, y) * 0.5
			var at := Vector2i(((Vector2(11, -14) + p + Vector2(SIZE, SIZE) / 2) * 2).round())
			img.set_pixelv(at, Color(minf(img.get_pixelv(at).r, smoothstep(4.0, 5.5, p.length())), 0, 0))
	return ImageTexture.create_from_image(img)

func _add_ground() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 2.0
	var n := int(SIZE / step)
	for j in n + 1:
		for i in n + 1:
			var x := i * step - SIZE / 2
			var z := j * step - SIZE / 2
			st.add_vertex(Vector3(x, _height(x, z), z))
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			for k in [a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]:
				st.add_index(k)
	st.generate_normals()
	var ground := MeshInstance3D.new()
	ground.mesh = st.commit()
	var patches := NoiseTexture2D.new()
	patches.noise = FastNoiseLite.new()
	patches.seamless = true
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.7, 0.7, 0.7))
	ramp.set_color(1, Color(1.3, 1.3, 1.3))
	patches.color_ramp = ramp
	var shader := Shader.new()
	shader.code = GROUND_SHADER
	_ground.shader = shader
	_ground.set_shader_parameter(&"patches", patches)
	ground.material_override = _ground
	ground.name = "Ground"
	add_child(ground)

# a ring of hills past the field, so the map has no edge
func _add_ridge() -> void:
	var peaks := FastNoiseLite.new()
	peaks.frequency = 0.9
	peaks.fractal_octaves = 4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 360
	for i in n:
		var quad: Array[Vector3] = []
		for k in [i, i + 1]:
			var a: float = TAU * (k % n) / n
			var dir := Vector3(cos(a), 0, sin(a))
			var top := 14.0 + 34.0 * absf(peaks.get_noise_2d(cos(a) * 5.0, sin(a) * 5.0))
			quad.append(dir * 235.0)
			quad.append(dir * 255.0 + Vector3.UP * top)
		for v in [quad[0], quad[2], quad[1], quad[1], quad[2], quad[3]]:
			st.add_vertex(v)
	st.generate_normals()
	var ring := MeshInstance3D.new()
	ring.mesh = st.commit()
	_ridge.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ridge.roughness = 1.0
	ring.material_override = _ridge
	add_child(ring)

func _add_world() -> void:
	_env.background_mode = Environment.BG_SKY
	_env.sky = Sky.new()
	_env.sky.sky_material = _sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.fog_enabled = true
	_env.fog_density = 0.0045
	_env.fog_sky_affect = 0.15
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	_sun.shadow_enabled = true
	add_child(_sun)

## 6 sunrise, 13 noon, 20 sunset, outside that moonlight.
func _set_hour(h: float) -> void:
	_hour = fposmod(h, 24.0)
	var day := (_hour - 6.0) / 14.0
	var elevation := 60.0 * sin(PI * day) if day > 0.0 and day < 1.0 else -10.0
	var night := clampf((3.0 - elevation) / 10.0, 0.0, 1.0)
	var low := clampf(1.0 - elevation / 35.0, 0.0, 1.0) * (1.0 - night)
	var sun_color := Color(1.0, 0.96, 0.9).lerp(Color(1.0, 0.76, 0.46), low).lerp(Color(0.45, 0.58, 0.95), night)
	_sun.rotation_degrees = Vector3(-maxf(elevation, 4.0) if night < 1.0 else -40.0, 60.0 + 120.0 * clampf(day, 0.0, 1.0), 0)
	_sun.light_color = sun_color
	_sun.light_energy = lerpf(lerpf(1.35, 1.8, low), 0.25, night)
	_sky.sky_top_color = Color(0.30, 0.50, 0.80).lerp(Color(0.20, 0.31, 0.50), low).lerp(Color(0.015, 0.025, 0.06), night)
	_sky.sky_horizon_color = Color(0.70, 0.78, 0.88).lerp(Color(0.80, 0.60, 0.40), low).lerp(Color(0.05, 0.07, 0.13), night)
	_sky.ground_horizon_color = _sky.sky_horizon_color.darkened(0.2)
	_sky.ground_bottom_color = _sky.sky_horizon_color.darkened(0.6)
	_env.ambient_light_color = Color(0.55, 0.62, 0.72).lerp(Color(0.60, 0.52, 0.44), low).lerp(Color(0.14, 0.18, 0.30), night)
	_env.ambient_light_energy = lerpf(0.8, 0.6, night)
	_env.fog_light_color = _sky.sky_horizon_color
	_ridge.albedo_color = Color(0.20, 0.20, 0.17).lerp(Color(0.19, 0.13, 0.09), low)

func _tint_ground() -> void:
	_ground.set_shader_parameter(&"tint", _grass.root_color.lerp(_grass.dry_color.lerp(_grass.tip_color, 1.0 - _grass.dryness), 0.45))

func _add_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	_label.position = Vector2(12, 8)
	_label.add_theme_color_override(&"font_shadow_color", Color.BLACK)
	ui.add_child(_label)
	_panel = PanelContainer.new()
	_panel.position = Vector2(12, 56)
	ui.add_child(_panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(230, 0)
	_panel.add_child(box)
	_option(box, "Grass", OpenGrassPresets.GRASSES.keys(), _grass_name(), func(v: String) -> void: _grass.apply_preset(v))
	_option(box, "Quality", OpenGrassPresets.QUALITY.keys(), _args.get("quality", "high"), func(v: String) -> void: _grass.apply_quality(v))
	_hour_slider = _slider(box, "Time of day", 0.0, 24.0, _hour, _set_hour)
	_slider(box, "Wind strength", 0.0, 1.0, _grass.wind_strength, func(v: float) -> void: _grass.wind_strength = v)
	_slider(box, "Wind direction", 0.0, 360.0, fposmod(rad_to_deg(_grass.wind_direction.angle()), 360.0),
		func(v: float) -> void: _grass.wind_direction = Vector2.from_angle(deg_to_rad(v)))
	_slider(box, "Trail recovery (s)", 5.0, 120.0, _grass.trail_recovery, func(v: float) -> void: _grass.trail_recovery = v)
	var cycle := CheckBox.new()
	cycle.text = "Run the clock"
	cycle.focus_mode = Control.FOCUS_NONE
	cycle.toggled.connect(func(on: bool) -> void: _cycle = on)
	box.add_child(cycle)
	var hint := Label.new()
	hint.text = "WASD QE fly, Shift fast\nRight mouse look, H hide\nLeft click blast, C clear"
	box.add_child(hint)

func _grass_name() -> String:
	return _args.get("preset", "steppe")

func _option(box: Control, title: String, names: Array, current: String, apply: Callable) -> void:
	var label := Label.new()
	label.text = title
	box.add_child(label)
	var pick := OptionButton.new()
	pick.focus_mode = Control.FOCUS_NONE
	for n: String in names:
		pick.add_item(n.capitalize())
	pick.select(maxi(0, names.find(current)))
	pick.item_selected.connect(func(i: int) -> void: apply.call(names[i]))
	box.add_child(pick)

func _slider(box: Control, title: String, low: float, high: float, value: float, apply: Callable) -> HSlider:
	var label := Label.new()
	label.text = title
	box.add_child(label)
	var s := HSlider.new()
	s.focus_mode = Control.FOCUS_NONE
	s.min_value = low
	s.max_value = high
	s.step = (high - low) / 200.0
	s.value = value
	s.value_changed.connect(apply)
	box.add_child(s)
	return s

# every quality with the steppe (eye level and a strategy-game view), then every grass at "high"
func _start_bench() -> void:
	_panel.visible = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	for view in ["eye", "high"]:
		for q in ["off", "low", "medium", "high", "ultra"]:
			_bench.append({"preset": "steppe", "quality": q, "view": view})
	for g: String in OpenGrassPresets.GRASSES:
		_bench.append({"preset": g, "quality": "high", "view": "eye", "shot": true})
	for t: bool in [false, true]:
		_bench.append({"preset": "steppe", "quality": "high", "view": "eye", "trails": t, "tag": "trails_%s" % t})
	_bench.append({"preset": "steppe", "quality": "high", "view": "high", "shot": true, "tag": "trails_shot", "wait": 900})
	for view in ["eye", "high"]:
		for mode: String in ["off", "tiles", "tiles_and_blades"]:
			_bench.append({"preset": "steppe", "quality": "high", "view": view, "horizon": mode, "tag": "horizon_%s_%s" % [view, mode]})
	for h: float in [6.6, 13.0, 23.0]:
		_bench.append({"preset": "steppe", "quality": "high", "view": "eye", "shot": true, "hour": h})
	if _args.has("only"):
		_bench = _bench.filter(func(b: Dictionary) -> bool: return b.get("tag", "").begins_with(_args["only"]))
	_next_bench()

func _warmup() -> int:
	return int(_args.get("warmup", WARMUP_DEFAULT))

func _samples() -> int:
	return int(_args.get("samples", SAMPLES_DEFAULT))

func _next_bench() -> void:
	_step += 1
	_frames = 0
	_times.clear()
	_gpu.clear()
	if _step >= _bench.size():
		var out := FileAccess.open(_args["bench"], FileAccess.WRITE)
		out.store_string(JSON.stringify({"gpu": RenderingServer.get_video_adapter_name(),
			"renderer": RenderingServer.get_current_rendering_method(), "size": str(get_viewport().get_visible_rect().size),
			"runs": _results}, "  "))
		out.close()
		get_tree().quit()
		return
	var b: Dictionary = _bench[_step]
	_grass.visible = b["quality"] != "off"
	_grass.process_mode = Node.PROCESS_MODE_INHERIT if _grass.visible else Node.PROCESS_MODE_DISABLED
	_grass.apply_preset(b["preset"])
	if _grass.visible:
		_grass.apply_quality(b["quality"])
	_set_hour(b.get("hour", 19.1))
	_grass.trails = b.get("trails", true)
	_grass.horizon_culling = b.get("horizon", "tiles_and_blades") != "off"
	_grass.blade_horizon_culling = b.get("horizon", "tiles_and_blades") == "tiles_and_blades"
	if b.get("tag", "") == "trails_shot":
		_grass.clear_trails()
		_grass.flatten_at(Vector3(6, _height(6, -6), -6), 4.0)
	var y := 3.5 if b["view"] == "eye" else 25.0
	_cam.position = Vector3(0, _height(0, 9) + y, 9)
	_cam.rotation_degrees.x = -12.0 if b["view"] == "eye" else -45.0

func _measure(delta: float) -> void:
	if _step >= _bench.size() or _frames <= int(_bench[_step].get("wait", _warmup())):
		return
	_times.append(delta * 1000.0)
	_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	if _times.size() < _samples():
		return
	var b: Dictionary = _bench[_step].duplicate()
	_times.sort()
	_gpu.sort()
	b["frame_ms"] = snappedf(_times[_samples() / 2], 0.01)
	b["frame_ms_p95"] = snappedf(_times[int(_samples() * 0.95)], 0.01)
	b["gpu_ms"] = snappedf(_gpu[_samples() / 2], 0.01)
	b["primitives"] = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	b["culled_tiles"] = _grass.culled_tile_count()
	_results.append(b)
	if b.has("shot") and _args.has("shots"):
		var shot: String = b.get("tag", b["preset"] + ("_%dh" % int(b["hour"]) if b.has("hour") else ""))
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_args["shots"], shot])
	_next_bench()

func _process(delta: float) -> void:
	_time += delta
	_frames += 1
	if _cycle:
		_hour_slider.value = fposmod(_hour + delta * 0.8, 24.0)
	_tint_ground()
	var bx := sin(_time * 0.7) * 4.0
	var bz := cos(_time * 0.7) * 3.0
	_ball.position = Vector3(bx, _height(bx, bz) + 0.5, bz)
	var a := -_time * 0.25
	var cx := cos(a) * 11.0
	var cz := sin(a) * 9.0 - 6.0
	_cart.position = Vector3(cx, _height(cx, cz) + 0.55, cz)
	_cart.rotation.y = atan2(-sin(a) * -11.0, cos(a) * -9.0)
	var move := Vector3(
		float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_E)) - float(Input.is_key_pressed(KEY_Q)),
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
	_cam.translate(move * delta * (24.0 if Input.is_key_pressed(KEY_SHIFT) else 8.0))
	_label.text = "OpenGrass  |  %d blades (%d tiles behind hills)  |  %d fps\nfrom the Open Ground game: openground.intrane.fr" % [_grass.blade_count(), _grass.culled_tile_count(), Engine.get_frames_per_second()]
	if _args.has("bench"):
		_label.visible = false
		_measure(delta)
	if _args.has("shot") and _frames == int(_args.get("frames", "90")):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_args["shot"])
		print("blades=%d primitives=%d" % [_grass.blade_count(), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
		get_tree().quit()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		_cam.rotation.y -= event.relative.x * 0.004
		_cam.rotation.x = clampf(_cam.rotation.x - event.relative.y * 0.004, -1.5, 1.5)
	if event is InputEventKey and event.pressed and event.keycode == KEY_H:
		_panel.visible = not _panel.visible
	if event is InputEventKey and event.pressed and event.keycode == KEY_C:
		_grass.clear_trails()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_blast(event.position)

# walk the mouse ray down to the ground and flatten a ring there
func _blast(screen: Vector2) -> void:
	var from := _cam.project_ray_origin(screen)
	var dir := _cam.project_ray_normal(screen)
	var p := from
	for i in 600:
		if p.y <= _height(p.x, p.z):
			_grass.flatten_at(p, 4.0)
			return
		p += dir * 0.5
