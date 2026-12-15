extends SceneTree
## Bakes in-place loops out of clips that carry root motion (made by elan, or any animation with the root travelling).
##   godot --headless --path . -s tools/bake_hero.gd -- demo/hero/anims.res run=run.glb:35:70 walk=walk.glb:51:85 idle=walk.glb:hold
## name=file.glb:from:to   the frames to loop: two frames where the pose is the same (the ends of two strides)
## name=file.glb:hold      one pose held, the last frame
## The root's travel along the loop is taken out, and the speed it had is kept in the animation's meta "speed"
## (metres a second at playback 1 and a character scaled 1). Only the game's own code ever moves the character.

const FPS := 30.0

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
	var lib := AnimationLibrary.new()
	for spec in args.slice(1):
		var name := spec.get_slice("=", 0)
		var parts := spec.get_slice("=", 1).split(":")
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(parts[0], state) != OK:
			push_error("cannot read " + parts[0])
			quit(1)
			return
		var scene: Node = doc.generate_scene(state)
		var src := (_find(scene, "AnimationPlayer") as AnimationPlayer).get_animation("elan")
		var skel := _find(scene, "Skeleton3D") as Skeleton3D
		var last := roundi(src.length * FPS)
		var hold := parts[1] == "hold"
		var f0 := last if hold else int(parts[1])
		var f1 := last + 1 if hold else int(parts[2])
		var out := _cut(src, skel, _basis_in(skel, scene), f0, f1, hold)
		lib.add_animation(name, out)
		print("%s: %d frames, %.2f s, speed %.2f m/s" % [name, f1 - f0, out.length, out.get_meta("speed", 0.0)])
		scene.free()
	ResourceSaver.save(lib, args[0])
	print("saved ", args[0])
	quit()

# the skeleton's turn and scale in the scene, which is not in a tree here
func _basis_in(node: Node3D, scene: Node) -> Basis:
	var b := Basis()
	var n: Node = node
	while n != null and n != scene:
		if n is Node3D:
			b = (n as Node3D).transform.basis * b
		n = n.get_parent()
	return b

func _cut(src: Animation, skel: Skeleton3D, skel_basis: Basis, f0: int, f1: int, hold: bool) -> Animation:
	var out := Animation.new()
	var dt := 1.0 / FPS
	var frames := maxi(f1 - f0, 1)
	out.length = maxf(frames * dt, 1.0) if hold else frames * dt
	out.loop_mode = Animation.LOOP_LINEAR
	var speed := 0.0
	for i in src.get_track_count():
		var type := src.track_get_type(i)
		var path := src.track_get_path(i)
		var t := out.add_track(type)
		out.track_set_path(t, path)
		out.track_set_interpolation_type(t, Animation.INTERPOLATION_LINEAR)
		var offset := Vector3.ZERO # where the root starts: the loop is centred on the character
		var travel := Vector3.ZERO
		if type == Animation.TYPE_POSITION_3D:
			var first: Vector3 = src.track_get_key_value(i, f0)
			offset = Vector3(first.x, 0.0, first.z)
		if type == Animation.TYPE_POSITION_3D and not hold:
			travel = src.track_get_key_value(i, f1) - src.track_get_key_value(i, f0)
			# metres along the ground, the way the skeleton is in the scene: the bone's parent turns and scales the local travel
			var bone := skel.find_bone(str(path).get_slice(":", 1))
			var parent := skel.get_bone_parent(bone)
			var basis := skel_basis
			if parent >= 0:
				basis *= skel.get_bone_global_rest(parent).basis
			var world := basis * travel
			speed = Vector2(world.x, world.z).length() / (frames * dt)
		for f in (1 if hold else frames):
			var v: Variant = src.track_get_key_value(i, f0 if hold else f0 + f)
			if type == Animation.TYPE_POSITION_3D:
				v = (v as Vector3) - offset - travel * (float(f) / frames)
			out.track_insert_key(t, 0.0 if hold else f * dt, v)
	out.set_meta("speed", speed)
	return out
