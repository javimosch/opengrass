extends Node3D
## M0 demo, built in code. WASD / QE fly, right mouse looks.
## Stills: -- --shot=out.png [--frames=90] [--eye=x,y,z] [--pitch=deg] [--hideball]

const SIZE := 256.0
const RELIEF := 9.0

var _noise := FastNoiseLite.new()
var _cam := Camera3D.new()
var _ball: Node3D
var _grass: OpenGrass3D
var _label := Label.new()
var _time := 0.0
var _frames := 0
var _args := {}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""
	_noise.frequency = 0.012
	_noise.seed = 4
	_add_sky()
	var map := _heightmap()
	_add_ground()

	_grass = OpenGrass3D.new()
	_grass.heightmap = map
	_grass.height_scale = RELIEF
	# golden steppe
	_grass.radius = 100.0
	_grass.density = 210.0
	_grass.full_density_distance = 12.0
	_grass.blade_height = 1.0
	_grass.blade_width = 0.016
	_grass.dryness = 0.8
	_grass.clumping = 0.4
	_grass.seed_heads = 0.10
	_grass.backlight = 0.8
	_grass.arch = 0.65
	_grass.wind_direction = Vector2(-1.0, 0.3)
	_grass.wind_strength = 0.85
	_grass.root_color = Color(0.24, 0.19, 0.08)
	_grass.tip_color = Color(0.70, 0.57, 0.27)
	_grass.dry_color = Color(0.86, 0.71, 0.40)
	_grass.head_color = Color(0.90, 0.78, 0.50)
	add_child(_grass)

	_ball = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.7
	sphere.height = 1.4
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.75, 0.16, 0.1)
	sphere.material = paint
	_ball.mesh = sphere
	var body := OpenGrassBody3D.new()
	body.radius = 1.3
	_ball.add_child(body)
	add_child(_ball)
	if _args.has("hideball"):
		(_ball as MeshInstance3D).mesh = null # the body stays: shows the parting

	var eye := _vec(_args.get("eye", "0,3.5,9"))
	_cam.position = Vector3(eye.x, _height(eye.x, eye.z) + eye.y, eye.z)
	_cam.rotation_degrees.x = float(_args.get("pitch", "-12"))
	_cam.fov = 65
	add_child(_cam)

	var ui := CanvasLayer.new()
	_label.position = Vector2(12, 8)
	_label.add_theme_color_override(&"font_shadow_color", Color.BLACK)
	ui.add_child(_label)
	add_child(ui)

func _vec(s: String) -> Vector3:
	var p := s.split_floats(",")
	return Vector3(p[0], p[1], p[2])

func _height(x: float, z: float) -> float:
	return (_noise.get_noise_2d(x, z) * 0.5 + 0.5) * RELIEF

func _heightmap() -> ImageTexture:
	var n := 257
	var img := Image.create_empty(n, n, false, Image.FORMAT_RF)
	for y in n:
		for x in n:
			img.set_pixel(x, y, Color(_height(x - 128.0, y - 128.0) / RELIEF, 0, 0))
	var tex := ImageTexture.create_from_image(img)
	return tex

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
	ramp.set_color(0, Color(0.30, 0.24, 0.10))
	ramp.set_color(1, Color(0.62, 0.50, 0.23))
	patches.color_ramp = ramp
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = patches
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE / 45.0
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	ground.material_override = mat
	add_child(ground)

func _add_sky() -> void:
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.20, 0.33, 0.52)
	sky.sky_horizon_color = Color(0.78, 0.60, 0.42)
	sky.ground_horizon_color = Color(0.62, 0.55, 0.40)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.60, 0.54, 0.46)
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.80, 0.68, 0.50)
	env.fog_density = 0.0045
	env.fog_sky_affect = 0.2
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-11, 162, 0)
	sun.light_color = Color(1.0, 0.83, 0.58)
	sun.light_energy = 1.9
	sun.shadow_enabled = true
	add_child(sun)

func _process(delta: float) -> void:
	_time += delta
	_frames += 1
	var bx := sin(_time * 0.7) * 4.0
	var bz := cos(_time * 0.7) * 3.0
	_ball.position = Vector3(bx, _height(bx, bz) + 0.5, bz)
	var move := Vector3(
		float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_E)) - float(Input.is_key_pressed(KEY_Q)),
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
	_cam.translate(move * delta * (24.0 if Input.is_key_pressed(KEY_SHIFT) else 8.0))
	_label.text = "OpenGrass M0  |  %d blades  |  %d fps\nfrom the Open Ground game: openground.intrane.fr" % [_grass.blade_count(), Engine.get_frames_per_second()]
	if _args.has("shot") and _frames == int(_args.get("frames", "90")):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_args["shot"])
		print("blades=%d primitives=%d draws=%d" % [_grass.blade_count(),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
		get_tree().quit()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		_cam.rotation.y -= event.relative.x * 0.004
		_cam.rotation.x = clampf(_cam.rotation.x - event.relative.y * 0.004, -1.5, 1.5)
