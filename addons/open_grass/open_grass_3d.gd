@tool
class_name OpenGrass3D
extends Node3D
## Grass that follows the camera: square tiles snapped to the world, thinned with distance.

const MAX_BODIES := 16
## Heights of each ring of vertices per LOD (the tip is added); the upper ones carry the arch and the seed plume.
const PROFILES: Array[PackedFloat32Array] = [[0.0, 0.38, 0.7, 0.86], [0.0, 0.7, 0.86], [0.0, 0.8], [0.0]]
const LOD_FRACTIONS: Array[float] = [1.0, 0.5, 0.2, 0.08]
const SHADER := preload("grass.gdshader")

@export_group("Field")
@export_range(10.0, 300.0) var radius := 70.0: set = _set_radius
@export_range(1.0, 300.0) var density := 40.0: set = _set_density
@export_range(4.0, 32.0) var tile_size := 8.0: set = _set_tile
## Distance up to which every blade is drawn.
@export_range(2.0, 100.0) var full_density_distance := 14.0: set = _set_near

@export_group("Look")
@export_range(0.05, 3.0) var blade_height := 0.55: set = _set_height
@export_range(0.005, 0.2) var blade_width := 0.035: set = _set_width
@export var root_color := Color(0.09, 0.13, 0.05): set = _set_root
@export var tip_color := Color(0.50, 0.56, 0.27): set = _set_tip
@export var dry_color := Color(0.72, 0.62, 0.34): set = _set_dry
@export_range(0.0, 1.0) var dryness := 0.3: set = _set_dryness

## 0: even lawn. 1: tight tussocks.
@export_range(0.0, 1.0) var clumping := 0.5: set = _set_clumping

## Share of blades that are stalks with a seed plume.
@export_range(0.0, 0.5) var seed_heads := 0.12: set = _set_heads
@export var head_color := Color(0.88, 0.80, 0.55): set = _set_head_color
## How much the sun shines through blades seen against it.
@export_range(0.0, 2.0) var backlight := 1.0: set = _set_backlight
## How far long blades droop back down.
@export_range(0.0, 1.0) var arch := 0.4: set = _set_arch

@export_group("Wind")
@export var wind_direction := Vector2(1.0, 0.35): set = _set_wind_dir
@export_range(0.0, 1.0) var wind_strength := 0.45: set = _set_wind

@export_group("Terrain")
## Red channel = height. Empty: flat ground at this node's height.
@export var heightmap: Texture2D: set = _set_heightmap
## World rectangle (x, z) the heightmap covers.
@export var terrain_rect := Rect2(-128, -128, 256, 256): set = _set_rect
@export var height_scale := 1.0: set = _set_scale

var _material: ShaderMaterial
var _meshes: Array[MultiMesh] = []
var _tiles: Array[MultiMeshInstance3D] = []
var _cells: Array[Vector2i] = []
var _center := Vector2i(1 << 30, 0)
var _dirty := true

func _set_radius(v: float) -> void: radius = v; _dirty = true
func _set_density(v: float) -> void: density = v; _dirty = true
func _set_tile(v: float) -> void: tile_size = v; _dirty = true
func _set_near(v: float) -> void: full_density_distance = v; _dirty = true
func _set_height(v: float) -> void: blade_height = v; _dirty = true
func _set_width(v: float) -> void: blade_width = v; _dirty = true
func _set_root(v: Color) -> void: root_color = v; _dirty = true
func _set_tip(v: Color) -> void: tip_color = v; _dirty = true
func _set_dry(v: Color) -> void: dry_color = v; _dirty = true
func _set_dryness(v: float) -> void: dryness = v; _dirty = true
func _set_wind_dir(v: Vector2) -> void: wind_direction = v; _dirty = true
func _set_clumping(v: float) -> void: clumping = v; _dirty = true
func _set_heads(v: float) -> void: seed_heads = v; _dirty = true
func _set_head_color(v: Color) -> void: head_color = v; _dirty = true
func _set_backlight(v: float) -> void: backlight = v; _dirty = true
func _set_arch(v: float) -> void: arch = v; _dirty = true
func _set_wind(v: float) -> void: wind_strength = v; _dirty = true
func _set_heightmap(v: Texture2D) -> void: heightmap = v; _dirty = true
func _set_rect(v: Rect2) -> void: terrain_rect = v; _dirty = true
func _set_scale(v: float) -> void: height_scale = v; _dirty = true

## Number of blades in the tiles around the camera (before frustum culling).
func blade_count() -> int:
	var n := 0
	for t in _tiles:
		if t.visible:
			n += t.multimesh.instance_count
	return n

func _process(_delta: float) -> void:
	var cam := _camera()
	if cam == null:
		return
	if _dirty:
		_rebuild()
	var p := cam.global_position
	var c := Vector2i(floori(p.x / tile_size), floori(p.z / tile_size))
	if c != _center:
		_center = c
		_place(c)
	_material.set_shader_parameter(&"focus", p)
	_push_bodies(p)

func _camera() -> Camera3D:
	if Engine.is_editor_hint():
		return Engine.get_singleton(&"EditorInterface").get_editor_viewport_3d(0).get_camera_3d()
	return get_viewport().get_camera_3d()

func _keep(d: float) -> float:
	return 1.0 if d <= full_density_distance else pow(full_density_distance / d, 1.5)

func _rebuild() -> void:
	_dirty = false
	_center = Vector2i(1 << 30, 0)
	for t in _tiles:
		t.queue_free()
	_tiles.clear()
	_cells.clear()
	_meshes.clear()

	_material = ShaderMaterial.new()
	_material.shader = SHADER
	for kv: Array in [[&"blade_height", blade_height], [&"blade_width", blade_width], [&"root_color", root_color],
			[&"tip_color", tip_color], [&"dry_color", dry_color], [&"dryness", dryness],
			[&"wind_dir", wind_direction.normalized()], [&"wind_strength", wind_strength],
			[&"radius", radius], [&"clumping", clumping], [&"seed_heads", seed_heads], [&"head_color", head_color], [&"backlight", backlight], [&"arch", arch], [&"near_distance", full_density_distance],
			[&"heightmap", heightmap], [&"use_heightmap", heightmap != null],
			[&"terrain_rect", Vector4(terrain_rect.position.x, terrain_rect.position.y, terrain_rect.size.x, terrain_rect.size.y)],
			[&"height_scale", height_scale], [&"base_height", global_position.y]]:
		_material.set_shader_parameter(kv[0], kv[1])

	var full := int(density * tile_size * tile_size)
	# one random order shared by every LOD: a smaller bucket is a prefix of the full one, so nothing jumps
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var points := PackedVector2Array()
	for i in full:
		points.append(Vector2(rng.randf(), rng.randf()) * tile_size)
	for l in LOD_FRACTIONS.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _blade_mesh(PROFILES[l])
		mm.instance_count = maxi(1, int(full * LOD_FRACTIONS[l]))
		for i in mm.instance_count:
			mm.set_instance_transform(i, Transform3D(Basis(), Vector3(points[i].x, 0, points[i].y)))
			mm.set_instance_custom_data(i, Color((i + 0.5) / full, 0, 0, 0))
		_meshes.append(mm)

	var span := ceili(radius / tile_size)
	for z in range(-span, span + 1):
		for x in range(-span, span + 1):
			if Vector2(x, z).length() * tile_size > radius + tile_size:
				continue
			var t := MultiMeshInstance3D.new()
			t.top_level = true
			t.material_override = _material
			t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(t, false, Node.INTERNAL_MODE_BACK)
			_tiles.append(t)
			_cells.append(Vector2i(x, z))

func _place(center: Vector2i) -> void:
	var low := global_position.y - 2.0
	var high := global_position.y + blade_height * 2.0 + 2.0
	if heightmap != null:
		low += minf(0.0, height_scale)
		high += maxf(0.0, height_scale)
	for i in _tiles.size():
		var t := _tiles[i]
		var c := center + _cells[i]
		t.global_position = Vector3(c.x * tile_size, 0, c.y * tile_size)
		# closest the camera can get to this tile while it stays in the centre tile
		var gap := Vector2(maxi(absi(_cells[i].x) - 1, 0), maxi(absi(_cells[i].y) - 1, 0)).length() * tile_size
		var need := _keep(gap)
		var lod := 0
		while lod + 1 < LOD_FRACTIONS.size() and LOD_FRACTIONS[lod + 1] >= need:
			lod += 1
		t.multimesh = _meshes[lod]
		t.custom_aabb = AABB(Vector3(-2, low, -2), Vector3(tile_size + 4, high - low, tile_size + 4))

# a strip ending in a point; the shader builds the shape from UV (side, height)
func _blade_mesh(rings: PackedFloat32Array) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var normals := PackedVector3Array()
	var index := PackedInt32Array()
	var segments := rings.size()
	for t in rings:
		for side in 2:
			uvs.append(Vector2(side, t))
	uvs.append(Vector2(0.5, 1.0))
	for uv in uvs:
		verts.append(Vector3(uv.x - 0.5, uv.y, 0))
		normals.append(Vector3.BACK)
	for s in segments - 1:
		var a := s * 2
		index.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])
	var last := (segments - 1) * 2
	index.append_array([last, last + 2, last + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _push_bodies(focus: Vector3) -> void:
	var bodies := get_tree().get_nodes_in_group(&"open_grass_body")
	if bodies.size() > MAX_BODIES:
		bodies.sort_custom(func(a: Node3D, b: Node3D) -> bool:
			return a.global_position.distance_squared_to(focus) < b.global_position.distance_squared_to(focus))
	var data := PackedVector4Array()
	data.resize(MAX_BODIES)
	var n := mini(bodies.size(), MAX_BODIES)
	for i in n:
		var b := bodies[i] as OpenGrassBody3D
		var p := b.global_position
		data[i] = Vector4(p.x, p.y, p.z, b.radius)
	_material.set_shader_parameter(&"bodies", data)
	_material.set_shader_parameter(&"body_count", n)
