extends SceneTree
## An anime run, written as maths instead of generated: no model, so every angle is the one asked for.
##   godot --headless --path . -s tools/make_run.gd -- demo/hero/rogue.glb demo/hero/anims.res
## Replaces the "run" loop of the animation library (the other clips stay). The loop is two strides.
## Bones use the standard humanoid names (Hips, LeftUpperLeg ...). Each limb segment is aimed in model space (+Y up, +Z forward, +X left),
## so it works on any rig whose rest pose has straight limbs (a T or A pose); nothing here knows one character's bone axes.
## The speed that plants the stance foot (no skating) comes out of the leg geometry and is kept in the meta "speed".

const PERIOD := 0.5 ## seconds for two strides
const KEYS := 30
const SWING := 0.95 ## radians the thigh swings either side of straight down
const KNEE := 1.8 ## how far the knee folds as the leg comes through
const LEAN := 0.42 ## radians the trunk leans into the run
const FLIGHT := 0.12 ## metres the body rises while both feet are off the ground
const TWIST := 0.14 ## radians the hips turn with each stride
const ARMS_BACK := Vector3(0.18, -0.1, -0.97) ## where each arm points (x is mirrored for the right arm): swept straight back

var _skel: Skeleton3D
var _rest_g: Array[Transform3D] = []
var _parent: Array[int] = []

func _find(n: Node, cls: String) -> Node:
	if n.is_class(cls):
		return n
	for c in n.get_children():
		var r := _find(c, cls)
		if r:
			return r
	return null

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(args[0], state) != OK:
		push_error("cannot read " + args[0])
		quit(1)
		return
	var scene: Node = doc.generate_scene(state)
	_skel = _find(scene, "Skeleton3D") as Skeleton3D
	for i in _skel.get_bone_count():
		_rest_g.append(_skel.get_bone_global_rest(i))
		_parent.append(_skel.get_bone_parent(i))
	var path := str(scene.get_path_to(_skel))

	var run := Animation.new()
	run.length = PERIOD
	run.loop_mode = Animation.LOOP_LINEAR
	var names := {}
	for bone in ["Hips", "Spine", "Chest", "Head", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
			"LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand"]:
		if _skel.find_bone(bone) < 0:
			push_error("no bone " + bone)
			quit(1)
			return
		names[bone] = run.add_track(Animation.TYPE_ROTATION_3D)
		run.track_set_path(names[bone], "%s:%s" % [path, bone])
	var hips_track := run.add_track(Animation.TYPE_POSITION_3D)
	run.track_set_path(hips_track, "%s:Hips" % path)

	for k in KEYS:
		var pose := _pose(TAU * k / KEYS)
		var t := PERIOD * k / KEYS
		for bone: String in names:
			run.rotation_track_insert_key(names[bone], t, pose["rot"][_skel.find_bone(bone)])
		run.position_track_insert_key(hips_track, t, pose["hips"])
	var speed := _planted_speed()
	run.set_meta("speed", speed)
	print("run: %d keys, %.2f s, speed %.2f m/s (feet planted at mid stance)" % [KEYS, PERIOD, speed])

	var lib: AnimationLibrary = load(args[1]) if ResourceLoader.exists(args[1]) else AnimationLibrary.new()
	if lib.has_animation("run"):
		lib.remove_animation("run")
	lib.add_animation("run", run)
	ResourceSaver.save(lib, args[1])
	print("saved ", args[1])
	scene.free()
	quit()

func _origin(bone: String) -> Vector3:
	return _rest_g[_skel.find_bone(bone)].origin

# the segment's way in the rest pose: from its joint to the next one
func _rest_dir(bone: String, child: String) -> Vector3:
	return (_origin(child) - _origin(bone)).normalized()

# the thigh swings, the knee folds behind it: angles from straight down, forward positive
func _leg_angles(phase: float) -> Array[float]:
	var thigh := SWING * sin(phase)
	var fold := 0.22 + KNEE * pow(maxf(0.0, cos(phase + 0.35)), 1.5)
	return [thigh, thigh - fold]

func _down(angle: float) -> Vector3:
	return Vector3(0.0, -cos(angle), sin(angle))

# about +X, a segment pointing up leans forward (+Z) with a positive angle; one pointing down swings forward with a negative one
# model-space turn of each aimed segment, then the local rotations and the hips that follow from it
func _pose(phase: float) -> Dictionary:
	var swing := {} # bone -> model-space turn taken from the rest pose
	var left := _leg_angles(phase)
	var right := _leg_angles(phase + PI)
	for side in ["Left", "Right"]:
		var a: Array[float] = left if side == "Left" else right
		swing[side + "UpperLeg"] = Quaternion(_rest_dir(side + "UpperLeg", side + "LowerLeg"), _down(a[0]))
		swing[side + "LowerLeg"] = Quaternion(_rest_dir(side + "LowerLeg", side + "Foot"), _down(a[1]))
		# the foot hangs a little toes down, more as the knee folds
		var toes := -0.2 - 0.35 * clampf((a[0] - a[1]) / KNEE, 0.0, 1.0)
		swing[side + "Foot"] = Quaternion(_toe_dir(side), Vector3(0.0, sin(toes), cos(toes)))
		var mirror := 1.0 if side == "Left" else -1.0
		var sway := 0.1 * sin(2.0 * phase)
		var arm := Vector3(ARMS_BACK.x * mirror, ARMS_BACK.y + sway, ARMS_BACK.z).normalized()
		swing[side + "UpperArm"] = Quaternion(_rest_dir(side + "UpperArm", side + "LowerArm"), arm)
		swing[side + "LowerArm"] = Quaternion(_rest_dir(side + "LowerArm", side + "Hand"), arm)
		swing[side + "Hand"] = swing[side + "LowerArm"]
	var turn := TWIST * sin(phase)
	swing["Hips"] = Quaternion(Vector3.UP, -turn) * Quaternion(Vector3.RIGHT, LEAN * 0.4)
	swing["Spine"] = Quaternion(Vector3.UP, -turn * 0.3) * Quaternion(Vector3.RIGHT, LEAN * 0.75)
	swing["Chest"] = Quaternion(Vector3.UP, turn) * Quaternion(Vector3.RIGHT, LEAN)
	swing["Head"] = Quaternion(Vector3.UP, turn * 0.5) * Quaternion(Vector3.RIGHT, LEAN * 0.1) # looks where he is going

	var rot := _forward(swing, Vector3.ZERO)
	# the body rides on the leg that is down, and rises while both are off the ground
	var lowest := minf(rot["origins"][_skel.find_bone("LeftFoot")].y, rot["origins"][_skel.find_bone("RightFoot")].y)
	var floor_ := minf(_origin("LeftFoot").y, _origin("RightFoot").y)
	var lift := floor_ - lowest + FLIGHT * sin(phase) * sin(phase)
	var out := _forward(swing, Vector3(0.0, lift, 0.0))
	out["hips"] = out["hips_local"]
	return out

# forward kinematics: local rotations from the turns, and where every joint ends up
func _forward(swing: Dictionary, hips_move: Vector3) -> Dictionary:
	var n := _skel.get_bone_count()
	var g_rot: Array[Quaternion] = []
	var origin: Array[Vector3] = []
	var local: Array[Quaternion] = []
	g_rot.resize(n)
	origin.resize(n)
	local.resize(n)
	var hips := _skel.find_bone("Hips")
	var hips_local := Vector3.ZERO
	for i in n: # parents come before their children
		var parent := _parent[i]
		var rest_l := _skel.get_bone_rest(i)
		var rest_rot := _rest_g[i].basis.get_rotation_quaternion()
		var name := _skel.get_bone_name(i)
		if swing.has(name):
			g_rot[i] = (swing[name] as Quaternion) * rest_rot
			local[i] = (g_rot[parent].inverse() * g_rot[i]) if parent >= 0 else g_rot[i]
		else:
			local[i] = rest_l.basis.get_rotation_quaternion()
			g_rot[i] = (g_rot[parent] * local[i]) if parent >= 0 else local[i]
		var offset := rest_l.origin
		if i == hips:
			# the hips are moved in model space: their parent's turn undoes it
			offset += g_rot[parent].inverse() * hips_move if parent >= 0 else hips_move
			hips_local = offset
		origin[i] = (origin[parent] + g_rot[parent] * offset) if parent >= 0 else offset
	return {"rot": local, "origins": origin, "hips_local": hips_local}

func _toe_dir(side: String) -> Vector3:
	return _rest_dir(side + "Foot", side + "Toes") if _skel.find_bone(side + "Toes") >= 0 else Vector3.BACK

# metres a second the ground goes by under the planted foot at mid stance: the speed at which the foot does not skate
func _planted_speed() -> float:
	var eps := 0.002
	var foot := _skel.find_bone("LeftFoot")
	var a := _pose(PI - eps)["origins"][foot] as Vector3
	var b := _pose(PI + eps)["origins"][foot] as Vector3
	return -(b.z - a.z) / (PERIOD * 2.0 * eps / TAU)
