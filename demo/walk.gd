extends "res://demo/demo.gd"
## Run through the grass. WASD move, mouse looks (click to capture, Esc to free it), Shift walks.
## The character is KayKit's Rogue (CC0). Its clips were made with elan and baked in place: see demo/hero/README.md.
##   godot --path . res://demo/walk.tscn [-- --auto --quality=medium --preset=steppe --dist=4.5 --side=90 --shot=out --frames=200,206]

const HERO := preload("res://demo/hero/rogue.glb")
const ANIMS := preload("res://demo/hero/anims.res")
const HERO_SCALE := 0.8 # the Rogue is 2.2 m tall with a big head; this makes it a bit under 1.8 m
const RUN := 4.0 # metres a second: about the speed the run clip plants its feet at
const WALK := 1.3
const ACCEL := 22.0
const PROPS: Array[String] = ["Knife", "Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Throwable", "Rogue_Cape"]

var _hero := Node3D.new()
var _player := AnimationPlayer.new()
var _pos := Vector3(0, 0, 6)
var _speed := 0.0
var _heading := PI
var _yaw := 0.0
var _pitch := -0.2
var _clip := "idle"
var _auto := false
var _dist := 4.5
var _side := 0.0 # radians the camera sits to the side, to look at the stride
var _shots: PackedStringArray = []

func _ready() -> void:
	super._ready()
	_auto = _args.has("auto")
	_dist = float(_args.get("dist", _dist))
	_side = deg_to_rad(float(_args.get("side", "0")))
	_shots = String(_args.get("frames", "240")).split(",")
	_ball.queue_free()
	_cart.queue_free()
	if not _args.has("preset"):
		_grass.apply_preset("meadow") # knee high on the character; the steppe hides its legs
	var model: Node3D = HERO.instantiate()
	model.add_child(_player)
	_player.root_node = NodePath("..")
	_player.add_animation_library("", ANIMS)
	_hero.scale = Vector3.ONE * HERO_SCALE
	_hero.add_child(model)
	add_child(_hero)
	for prop in PROPS:
		var node := model.find_child(prop, true, false)
		if node:
			node.visible = false
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	# the feet and the hips part the grass and press it down as the character goes
	for bone: String in ["LeftFoot", "RightFoot", "Hips"]:
		var attach := BoneAttachment3D.new()
		attach.bone_name = bone
		skeleton.add_child(attach)
		var body := OpenGrassBody3D.new()
		body.radius = 0.4 if bone == "Hips" else 0.22
		attach.add_child(body)
	_yaw = 0.0
	_cam.fov = 70
	_cam.far = 1500
	_label.text = ""
	_pos.y = _grass.height_at(_pos.x, _pos.z)
	_player.play("idle")
	if not _auto and not _args.has("shot"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _key(k: Key) -> float:
	return float(Input.is_physical_key_pressed(k))

func _process(delta: float) -> void:
	_time += delta
	_frames += 1
	_tint_ground()
	var input := Vector2(_key(KEY_D) - _key(KEY_A), _key(KEY_W) - _key(KEY_S))
	var walking := Input.is_physical_key_pressed(KEY_SHIFT)
	if _auto: # no hands: circle the field
		input = Vector2(0.0, 1.0)
		_yaw -= delta * 0.35
		walking = false
	# the camera looks along -Z turned by the yaw
	var forward := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var right := Vector3(cos(_yaw), 0.0, -sin(_yaw))
	var dir := right * input.x + forward * input.y
	var target := 0.0
	if dir.length() > 0.1:
		dir = dir.normalized()
		target = WALK if walking else RUN
		_heading = lerp_angle(_heading, atan2(dir.x, dir.z), 1.0 - exp(-14.0 * delta))
	_speed = move_toward(_speed, target, ACCEL * delta)
	var half := SIZE / 2.0 - 12.0
	_pos += Vector3(sin(_heading), 0.0, cos(_heading)) * _speed * delta
	_pos.x = clampf(_pos.x, -half, half)
	_pos.z = clampf(_pos.z, -half, half)
	_pos.y = _grass.height_at(_pos.x, _pos.z)
	_hero.position = _pos
	_hero.rotation.y = _heading
	_animate(target, walking)
	_follow_camera()
	if _args.has("shot") and str(_frames) in _shots:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [_args["shot"], _frames])
		if str(_frames) == _shots[-1]:
			get_tree().quit()

func _animate(target: float, walking: bool) -> void:
	var clip := _clip
	if target > 0.0:
		clip = "walk" if walking else "run"
	elif _speed < 0.25:
		clip = "idle"
	if clip != _clip:
		_clip = clip
		_player.play(clip, 0.15)
	if clip == "idle":
		_player.speed_scale = 1.0
	else:
		# the clip covers this many metres a second at speed 1: play it as fast as the ground goes, so the feet do not slide
		var covered: float = ANIMS.get_animation(clip).get_meta("speed") * HERO_SCALE
		_player.speed_scale = clampf(_speed / covered, 0.3, 8.0)

func _follow_camera() -> void:
	var focus := _pos + Vector3(0.0, 1.3, 0.0)
	var view := _yaw + _side
	var back := Vector3(sin(view) * cos(_pitch), -sin(_pitch), cos(view) * cos(_pitch))
	var at := focus + back * _dist
	at.y = maxf(at.y, _height(at.x, at.z) + 0.6) # not under the ground
	_cam.position = at
	_cam.look_at(focus)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * 0.003
		_pitch = clampf(_pitch - event.relative.y * 0.003, -1.0, 0.6)
	elif event is InputEventMouseButton and event.pressed and not _auto:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
