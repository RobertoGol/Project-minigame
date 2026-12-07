extends Node3D

# Художественный директор локации: атмосфера, свет, земля, трава, деревья,
# постройки, огонь, гирлянды и постробработка. Работает поверх
# сгенерированных сцен Camp/Ruins, не ломая коллизии и игровую логику.

const Toon = preload("res://scenes/world/Toon.gd")
const GROUND_SHADER = preload("res://scenes/world/ground.gdshader")
const GRASS_SHADER = preload("res://scenes/world/grass.gdshader")
const POST_SHADER = preload("res://scenes/world/post_process.gdshader")

@export_enum("camp", "ruins") var profile: String = "camp"

var rng := RandomNumberGenerator.new()
var elapsed: float = 0.0
var glow_nodes: Array[Node3D] = []
var flicker_lights: Array[OmniLight3D] = []
var soft_texture: GradientTexture2D
var parent_3d: Node3D
var _setup_done: bool = false

func _ready() -> void:
	parent_3d = get_parent() as Node3D
	if parent_3d == null:
		return
	call_deferred("_run_setup")

func _run_setup() -> void:
	if _setup_done or not is_inside_tree() or not is_instance_valid(parent_3d):
		return
	_setup_done = true
	rng.seed = 7601 if profile == "camp" else 7619
	soft_texture = _make_soft_texture()
	_setup_environment()
	_setup_ground()
	_scatter_nature()
	if profile == "ruins":
		_build_ruins()
	else:
		_build_camp()
	_upgrade_existing()
	_collect_idle_nodes()
	_setup_post_process()

# ------------------------------------------------------------------ helpers

func _std(color: Color, metallic: float = 0.0, roughness: float = 0.85) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = roughness
	return mat

func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh

func _cyl(radius: float, height: float, segments: int = 10) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = segments
	return mesh

func _cone(radius: float, height: float, segments: int = 8) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = segments
	return mesh

func _sphere(radius: float, segments: int = 10, rings: int = 6) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = rings
	return mesh

func _capsule(radius: float, height: float) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	return mesh

func _torus(inner: float, outer: float) -> TorusMesh:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	return mesh

func _add_mesh(parent: Node, node_name: String, mesh: Mesh, pos: Vector3,
		mat: Material, rot: Vector3 = Vector3.ZERO, shadows: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot
	if mat != null:
		mi.material_override = mat
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _make_soft_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	return tex

# ------------------------------------------------------------------ environment

func _setup_environment() -> void:
	var we := parent_3d.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we == null:
		we = WorldEnvironment.new()
		we.name = "WorldEnvironment"
		parent_3d.add_child(we)
	var env: Environment = we.environment
	if env == null:
		env = Environment.new()
		we.environment = env

	var sky_mat := ProceduralSkyMaterial.new()
	var sun := parent_3d.get_node_or_null("Sun") as DirectionalLight3D
	if sun == null:
		sun = DirectionalLight3D.new()
		sun.name = "Sun"
		parent_3d.add_child(sun)

	if profile == "ruins":
		sky_mat.sky_top_color = Color(0.13, 0.15, 0.24)
		sky_mat.sky_horizon_color = Color(0.56, 0.40, 0.34)
		sky_mat.ground_horizon_color = Color(0.28, 0.22, 0.19)
		sky_mat.ground_bottom_color = Color(0.08, 0.07, 0.07)
		sun.rotation_degrees = Vector3(-24, -42, 0)
		sun.light_color = Color(1.0, 0.72, 0.54)
		sun.light_energy = 1.25
		env.fog_light_color = Color(0.42, 0.32, 0.30)
		env.fog_density = 0.004
		env.volumetric_fog_density = 0.008
		env.ambient_light_energy = 0.5
	else:
		sky_mat.sky_top_color = Color(0.16, 0.34, 0.62)
		sky_mat.sky_horizon_color = Color(0.78, 0.74, 0.63)
		sky_mat.ground_horizon_color = Color(0.44, 0.43, 0.36)
		sky_mat.ground_bottom_color = Color(0.12, 0.15, 0.12)
		sun.rotation_degrees = Vector3(-38, -28, 0)
		sun.light_color = Color(1.0, 0.91, 0.78)
		sun.light_energy = 1.6
		env.fog_light_color = Color(0.63, 0.70, 0.78)
		env.fog_density = 0.0025
		env.volumetric_fog_density = 0.005
		env.ambient_light_energy = 0.62

	sky_mat.sun_angle_max = 14.0
	sky_mat.sun_curve = 0.09
	sky_mat.sky_curve = 0.16

	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0

	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_strength = 0.85
	env.glow_bloom = 0.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.glow_hdr_threshold = 1.0

	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.0
	env.ssao_power = 1.6

	env.fog_enabled = true
	env.fog_sky_affect = 0.25
	env.fog_aerial_perspective = 0.55
	env.volumetric_fog_enabled = true
	env.volumetric_fog_length = 64.0
	env.volumetric_fog_albedo = Color(0.82, 0.86, 0.92)
	env.volumetric_fog_ambient_inject = 0.5

	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.14

	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 72.0
	sun.shadow_blur = 1.6
	sun.shadow_bias = 0.03
	sun.light_angular_distance = 0.7
	sun.light_volumetric_fog_energy = 1.0

	if parent_3d.get_node_or_null("FillLight") == null:
		var fill := DirectionalLight3D.new()
		fill.name = "FillLight"
		fill.rotation_degrees = Vector3(-18, 140, 0)
		fill.light_color = Color(0.55, 0.68, 0.95)
		fill.light_energy = 0.28 if profile == "camp" else 0.18
		fill.shadow_enabled = false
		parent_3d.add_child(fill)

# ------------------------------------------------------------------ ground

func _setup_ground() -> void:
	var ground_body := parent_3d.get_node_or_null("Ground") as Node3D
	if ground_body:
		var old_mesh := ground_body.get_node_or_null("Mesh") as MeshInstance3D
		if old_mesh:
			old_mesh.visible = false

	if parent_3d.get_node_or_null("ArtGround") == null:
		var plane := PlaneMesh.new()
		plane.size = Vector2(170.0, 170.0)
		var mat := ShaderMaterial.new()
		mat.shader = GROUND_SHADER
		if profile == "ruins":
			mat.set_shader_parameter("grass_a", Color(0.13, 0.13, 0.11))
			mat.set_shader_parameter("grass_b", Color(0.22, 0.21, 0.16))
			mat.set_shader_parameter("dirt", Color(0.15, 0.12, 0.10))
			mat.set_shader_parameter("moss", Color(0.11, 0.13, 0.10))
			mat.set_shader_parameter("dirt_amount", 0.8)
		else:
			mat.set_shader_parameter("grass_a", Color(0.14, 0.26, 0.10))
			mat.set_shader_parameter("grass_b", Color(0.29, 0.42, 0.17))
			mat.set_shader_parameter("dirt", Color(0.24, 0.18, 0.12))
			mat.set_shader_parameter("moss", Color(0.13, 0.23, 0.11))
			mat.set_shader_parameter("dirt_amount", 0.42)
		var mi := MeshInstance3D.new()
		mi.name = "ArtGround"
		mi.mesh = plane
		mi.material_override = mat
		mi.position = Vector3(0, 0.02, 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent_3d.add_child(mi)

	if profile == "camp":
		_add_trail()

func _add_trail() -> void:
	var start := Vector3(4.0, 0.0, -7.0)
	var end := Vector3(19.0, 0.0, 16.0)
	var stone := _std(Color(0.23, 0.19, 0.14), 0.0, 0.95)
	for i in 34:
		var t := float(i) / 33.0
		var pos := start.lerp(end, t)
		pos.x += sin(t * 5.0) * 1.4 + rng.randf_range(-0.5, 0.5)
		pos.z += rng.randf_range(-0.6, 0.6)
		pos.y = 0.035
		var mi := _add_mesh(parent_3d, "TrailStone%d" % i,
			_sphere(rng.randf_range(0.45, 0.9), 7, 4), pos, stone,
			Vector3(0, rng.randf_range(0, 180), 0), false)
		mi.scale = Vector3(1.0, 0.06, rng.randf_range(0.7, 1.2))

# ------------------------------------------------------------------ nature

func _scatter_nature() -> void:
	var grass_count := 1300 if profile == "camp" else 380
	_scatter_grass(grass_count, 4.0, 38.0)

	var tree_count := 18 if profile == "camp" else 8
	for i in tree_count:
		var angle := rng.randf_range(0.0, TAU)
		var radius := rng.randf_range(15.0, 37.0)
		var x := cos(angle) * radius
		var z := sin(angle) * radius
		if profile == "ruins" or rng.randf() < 0.28:
			_add_dead_tree(x, z, rng.randf_range(0.8, 1.4))
		else:
			_add_pine(x, z, rng.randf_range(0.75, 1.35))

	for i in (14 if profile == "camp" else 22):
		var angle := rng.randf_range(0.0, TAU)
		var radius := rng.randf_range(8.0, 36.0)
		_add_rock(cos(angle) * radius, sin(angle) * radius, rng.randf_range(0.5, 1.8))

	for i in 10:
		var angle := rng.randf_range(0.0, TAU)
		var radius := rng.randf_range(10.0, 32.0)
		_add_bush(cos(angle) * radius, sin(angle) * radius, rng.randf_range(0.6, 1.2))

	_add_mountains()

func _scatter_grass(count: int, min_radius: float, max_radius: float) -> void:
	if parent_3d.get_node_or_null("Grass") != null:
		return
	var blade := BoxMesh.new()
	blade.size = Vector3(0.045, 0.33, 0.045)
	var shader := ShaderMaterial.new()
	shader.shader = GRASS_SHADER
	shader.set_shader_parameter("sway", 0.05 if profile == "camp" else 0.03)
	blade.material = shader

	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = blade
	multi.instance_count = count

	for i in count:
		var angle := rng.randf_range(0.0, TAU)
		var radius := rng.randf_range(min_radius, max_radius)
		var pos := Vector3(cos(angle) * radius, 0.16, sin(angle) * radius)
		var height := rng.randf_range(0.45, 1.05)
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(1.0, height, 1.0))
		multi.set_instance_transform(i, Transform3D(basis, pos))
		if profile == "ruins":
			multi.set_instance_color(i, Color(0.11, 0.12, 0.09).lerp(Color(0.24, 0.24, 0.15), rng.randf()))
		else:
			multi.set_instance_color(i, Color(0.10, 0.22, 0.08).lerp(Color(0.28, 0.42, 0.14), rng.randf()))

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Grass"
	mmi.multimesh = multi
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent_3d.add_child(mmi)

func _add_pine(x: float, z: float, s: float) -> void:
	var root := Node3D.new()
	root.name = "Pine"
	root.position = Vector3(x, 0, z)
	root.scale = Vector3(s, s, s)
	parent_3d.add_child(root)

	var trunk_mat := Toon.material(Color(0.29, 0.20, 0.12), Color(0.05, 0.04, 0.03), 0.18, 0.02)
	_add_mesh(root, "Trunk", _cyl(0.16, 2.6, 7), Vector3(0, 1.3, 0), trunk_mat)
	var leaf_base := Color(0.10, 0.24, 0.12).lerp(Color(0.17, 0.31, 0.13), rng.randf())
	var leaf_mat := Toon.material(leaf_base, Color(0.03, 0.06, 0.03), 0.3, 0.024)
	_add_mesh(root, "CrownLow", _cone(1.65, 2.7, 8), Vector3(0, 2.7, 0), leaf_mat)
	_add_mesh(root, "CrownMid", _cone(1.25, 2.2, 8), Vector3(0, 3.9, 0), leaf_mat)
	_add_mesh(root, "CrownTop", _cone(0.8, 1.7, 8), Vector3(0, 4.9, 0), leaf_mat)

	var body := StaticBody3D.new()
	body.name = "TrunkBody"
	body.position = Vector3(0, 1.2, 0)
	var shape := CylinderShape3D.new()
	shape.radius = 0.22
	shape.height = 2.4
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	root.add_child(body)

func _add_dead_tree(x: float, z: float, s: float) -> void:
	var root := Node3D.new()
	root.name = "DeadTree"
	root.position = Vector3(x, 0, z)
	root.rotation_degrees.y = rng.randf_range(0, 360)
	root.scale = Vector3(s, s, s)
	parent_3d.add_child(root)
	var bark := Toon.material(Color(0.24, 0.21, 0.17), Color(0.05, 0.04, 0.03), 0.15, 0.02)
	_add_mesh(root, "Trunk", _cone(0.26, 3.4, 6), Vector3(0, 1.7, 0), bark, Vector3(0, 0, rng.randf_range(-6, 6)))
	for i in 4:
		var side := -1.0 if i % 2 == 0 else 1.0
		var branch := _add_mesh(root, "Branch%d" % i, _cone(0.09, 1.5, 5),
			Vector3(side * 0.45, 2.0 + float(i) * 0.35, 0), bark,
			Vector3(rng.randf_range(-25, 25), rng.randf_range(0, 360), side * 55.0))
		branch.scale = Vector3(1.0, 1.0, 1.0)

func _add_rock(x: float, z: float, s: float) -> void:
	var mat := Toon.material(Color(0.36, 0.36, 0.34).lerp(Color(0.48, 0.46, 0.42), rng.randf()),
		Color(0.05, 0.05, 0.05), 0.2, 0.02)
	var root := Node3D.new()
	root.name = "Rock"
	root.position = Vector3(x, 0, z)
	root.rotation_degrees.y = rng.randf_range(0, 360)
	root.scale = Vector3(s, s * rng.randf_range(0.55, 0.9), s * rng.randf_range(0.8, 1.2))
	parent_3d.add_child(root)
	_add_mesh(root, "Stone", _sphere(0.8, 6, 4), Vector3(0, 0.55, 0), mat)
	if rng.randf() < 0.45:
		_add_mesh(root, "Stone2", _sphere(0.45, 5, 3), Vector3(0.6, 0.3, 0.2), mat)

func _add_bush(x: float, z: float, s: float) -> void:
	var mat := Toon.material(Color(0.13, 0.25, 0.12).lerp(Color(0.22, 0.34, 0.16), rng.randf()),
		Color(0.03, 0.06, 0.03), 0.25, 0.02)
	var root := Node3D.new()
	root.name = "Bush"
	root.position = Vector3(x, 0, z)
	root.scale = Vector3(s, s, s)
	parent_3d.add_child(root)
	_add_mesh(root, "Leaf1", _sphere(0.5, 7, 5), Vector3(0, 0.42, 0), mat)
	_add_mesh(root, "Leaf2", _sphere(0.36, 7, 5), Vector3(0.36, 0.3, 0.15), mat)
	_add_mesh(root, "Leaf3", _sphere(0.3, 7, 5), Vector3(-0.3, 0.28, -0.12), mat)

func _add_mountains() -> void:
	for i in 9:
		var angle := TAU * float(i) / 9.0 + rng.randf_range(-0.18, 0.18)
		var radius := rng.randf_range(72.0, 92.0)
		var height := rng.randf_range(20.0, 34.0)
		var base := rng.randf_range(13.0, 20.0)
		var color := Color(0.22, 0.26, 0.30).lerp(Color(0.32, 0.33, 0.34), rng.randf())
		if profile == "ruins":
			color = Color(0.24, 0.19, 0.18).lerp(Color(0.33, 0.26, 0.22), rng.randf())
		var mat := _std(color, 0.0, 1.0)
		_add_mesh(parent_3d, "Mountain%d" % i, _cone(base, height, 5),
			Vector3(cos(angle) * radius, height * 0.5 - 2.0, sin(angle) * radius),
			mat, Vector3(0, rng.randf_range(0, 360), 0), false)

# ------------------------------------------------------------------ camp

func _build_camp() -> void:
	_add_roof_and_windows()
	_add_barrels()
	_add_sandbags()
	_add_crates()
	_add_tents()
	_add_watchtower(Vector3(-16.5, 0, -13.5))
	_add_string_lights(Vector3(-16.5, 6.0, -13.5), Vector3(-6.0, 4.3, -10.0), 12)
	_add_flag(Vector3(7.2, 0, -8.6))
	_add_campfire_dressing()
	_add_distant_town()

func _add_roof_and_windows() -> void:
	var wood := _std(Color(0.34, 0.23, 0.15), 0.0, 0.9)
	var metal := _std(Color(0.24, 0.25, 0.23), 0.55, 0.55)
	var roof := _add_mesh(parent_3d, "CabinRoof", _box(Vector3(8.8, 0.16, 8.8)),
		Vector3(-6.0, 4.12, -6.0), metal, Vector3(0, 0, 2.5))
	for i in 3:
		roof.position.y += 0.02
	for corner in [Vector2(-9.8, -9.8), Vector2(-2.2, -9.8), Vector2(-9.8, -2.2), Vector2(-2.2, -2.2)]:
		_add_mesh(parent_3d, "RoofPost", _cyl(0.13, 4.1, 7),
			Vector3(corner.x, 2.05, corner.y), wood)

	var warm := _std(Color(1.0, 0.82, 0.48), 0.0, 0.4)
	warm.emission_enabled = true
	warm.emission = Color(1.0, 0.72, 0.35)
	warm.emission_energy_multiplier = 1.6
	_add_mesh(parent_3d, "WindowBack", _box(Vector3(1.7, 1.05, 0.08)),
		Vector3(-6.0, 2.5, -9.78), warm, Vector3.ZERO, false)
	_add_mesh(parent_3d, "WindowLeft", _box(Vector3(0.08, 1.05, 1.7)),
		Vector3(-9.78, 2.5, -6.0), warm, Vector3.ZERO, false)
	_add_mesh(parent_3d, "WindowFrameV", _box(Vector3(0.08, 1.1, 0.1)),
		Vector3(-6.0, 2.5, -9.74), wood, Vector3.ZERO, false)
	_add_mesh(parent_3d, "WindowFrameH", _box(Vector3(1.75, 0.08, 0.1)),
		Vector3(-6.0, 2.5, -9.74), wood, Vector3.ZERO, false)

	var light := OmniLight3D.new()
	light.name = "CabinLight"
	light.position = Vector3(-6.0, 2.4, -7.0)
	light.light_color = Color(1.0, 0.72, 0.4)
	light.light_energy = 1.4
	light.omni_range = 7.0
	light.omni_attenuation = 1.4
	parent_3d.add_child(light)

	# Дверной проём и крыльцо
	_add_mesh(parent_3d, "Door", _box(Vector3(1.1, 2.3, 0.12)), Vector3(-3.4, 1.15, -9.76), wood)
	_add_mesh(parent_3d, "Porch", _box(Vector3(2.4, 0.2, 1.4)), Vector3(-3.4, 0.1, -8.9), wood)

func _add_barrels() -> void:
	var metal := _std(Color(0.34, 0.28, 0.20), 0.6, 0.5)
	var rust := _std(Color(0.30, 0.20, 0.13), 0.4, 0.7)
	for i in 5:
		var angle := rng.randf_range(0.0, TAU)
		var radius := rng.randf_range(6.0, 10.0)
		var pos := Vector3(cos(angle) * radius, 0.45, sin(angle) * radius)
		if pos.z > 3.5 and pos.z < 7.0:
			pos.z = -pos.z
		var barrel := _add_mesh(parent_3d, "Barrel%d" % i, _cyl(0.3, 0.9, 12), pos,
			metal if i % 2 == 0 else rust)
		_add_mesh(barrel, "RingTop", _torus(0.26, 0.33), Vector3(0, 0.3, 0), rust, Vector3(90, 0, 0))
		_add_mesh(barrel, "RingBottom", _torus(0.26, 0.33), Vector3(0, -0.3, 0), rust, Vector3(90, 0, 0))

func _add_sandbags() -> void:
	var bag_mat := _std(Color(0.45, 0.39, 0.26), 0.0, 0.95)
	for row in 2:
		for i in 6:
			var pos := Vector3(-1.8 + float(i) * 0.55 + row * 0.27, 0.18 + row * 0.3, 3.1)
			var bag := _add_mesh(parent_3d, "Sandbag", _capsule(0.18, 0.52), pos, bag_mat,
				Vector3(0, 0, 90))
			bag.scale = Vector3(1.0, 1.0, 1.0)

func _add_crates() -> void:
	var wood := _std(Color(0.44, 0.30, 0.16), 0.0, 0.9)
	var dark := _std(Color(0.30, 0.20, 0.11), 0.0, 0.95)
	var positions := [Vector3(4.9, 0.38, -7.4), Vector3(5.9, 0.28, -8.1), Vector3(8.0, 0.5, -5.6)]
	for i in positions.size():
		var size := 0.6 + float(i) * 0.15
		var crate := _add_mesh(parent_3d, "ExtraCrate%d" % i,
			_box(Vector3(size, size, size)), positions[i], wood if i % 2 == 0 else dark,
			Vector3(0, rng.randf_range(0, 45), 0))
		for side in [-1.0, 1.0]:
			_add_mesh(crate, "Slat", _box(Vector3(size + 0.03, 0.06, 0.06)),
				Vector3(0, side * size * 0.38, size * 0.5), dark)

func _add_tents() -> void:
	_add_tent(Vector3(-14.0, 0, 11.0), 18.0)
	_add_tent(Vector3(14.5, 0, -11.5), -35.0)

func _add_tent(pos: Vector3, rot_y: float) -> void:
	var root := Node3D.new()
	root.name = "Tent"
	root.position = pos
	root.rotation_degrees.y = rot_y
	parent_3d.add_child(root)
	var canvas := _std(Color(0.42, 0.37, 0.25), 0.0, 0.95)
	var ridge := _std(Color(0.24, 0.20, 0.13), 0.0, 0.9)
	_add_mesh(root, "SideL", _box(Vector3(1.7, 0.08, 2.8)), Vector3(-0.62, 0.55, 0), canvas, Vector3(0, 0, 38))
	_add_mesh(root, "SideR", _box(Vector3(1.7, 0.08, 2.8)), Vector3(0.62, 0.55, 0), canvas, Vector3(0, 0, -38))
	_add_mesh(root, "Back", _box(Vector3(1.7, 1.15, 0.08)), Vector3(0, 0.55, -1.38), canvas)
	_add_mesh(root, "Pole", _cyl(0.05, 1.25, 6), Vector3(0, 0.62, 1.42), ridge)

func _add_watchtower(pos: Vector3) -> void:
	var root := Node3D.new()
	root.name = "Watchtower"
	root.position = pos
	parent_3d.add_child(root)
	var wood := _std(Color(0.33, 0.23, 0.14), 0.0, 0.92)
	var dark := _std(Color(0.23, 0.16, 0.10), 0.0, 0.95)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_add_mesh(root, "Post", _cyl(0.13, 5.4, 7), Vector3(sx * 1.2, 2.7, sz * 1.2), wood)
	for i in 3:
		var y := 1.2 + float(i) * 1.35
		_add_mesh(root, "BraceX", _box(Vector3(2.7, 0.1, 0.1)), Vector3(0, y, 1.2), dark,
			Vector3(0, 0, 32 if i % 2 == 0 else -32))
		_add_mesh(root, "BraceZ", _box(Vector3(0.1, 0.1, 2.7)), Vector3(1.2, y, 0), dark,
			Vector3(32 if i % 2 == 0 else -32, 0, 0))
	_add_mesh(root, "Platform", _box(Vector3(3.4, 0.22, 3.4)), Vector3(0, 5.35, 0), wood)
	for sx in [-1.0, 1.0]:
		_add_mesh(root, "RailX", _box(Vector3(3.4, 0.9, 0.08)), Vector3(0, 5.95, sx * 1.65), wood)
		_add_mesh(root, "RailZ", _box(Vector3(0.08, 0.9, 3.4)), Vector3(sx * 1.65, 5.95, 0), wood)
	_add_mesh(root, "TowerRoof", _box(Vector3(3.9, 0.14, 3.9)), Vector3(0, 6.95, 0), dark, Vector3(0, 0, 3))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_add_mesh(root, "RoofPost", _cyl(0.06, 0.8, 6), Vector3(sx * 1.6, 6.45, sz * 1.6), wood)
	for i in 7:
		_add_mesh(root, "Ladder", _box(Vector3(0.7, 0.06, 0.08)), Vector3(0, 0.5 + float(i) * 0.72, 1.5), wood)

	var light := OmniLight3D.new()
	light.name = "TowerLight"
	light.position = Vector3(0, 6.2, 0)
	light.light_color = Color(1.0, 0.74, 0.42)
	light.light_energy = 1.5
	light.omni_range = 9.0
	root.add_child(light)

func _add_string_lights(a: Vector3, b: Vector3, count: int) -> void:
	var bulbs: Array[MeshInstance3D] = []
	var warm := Toon.emissive(Color(1.0, 0.8, 0.45), Color(1.0, 0.68, 0.28), 2.6, 0.006)
	var cool := Toon.emissive(Color(0.6, 0.85, 1.0), Color(0.4, 0.7, 1.0), 2.2, 0.006)
	for i in count:
		var t := float(i) / float(maxi(count - 1, 1))
		var pos := a.lerp(b, t)
		pos.y -= sin(t * PI) * 1.3
		var bulb := _add_mesh(parent_3d, "Bulb%d" % i, _sphere(0.07, 6, 4), pos,
			warm if i % 3 != 0 else cool, Vector3.ZERO, false)
		bulbs.append(bulb)
	for t in [0.28, 0.55, 0.82]:
		var pos := a.lerp(b, float(t))
		pos.y -= sin(float(t) * PI) * 1.3
		var light := OmniLight3D.new()
		light.name = "StringLight"
		light.position = pos
		light.light_color = Color(1.0, 0.78, 0.45)
		light.light_energy = 0.35
		light.omni_range = 4.5
		parent_3d.add_child(light)

func _add_flag(pos: Vector3) -> void:
	var root := Node3D.new()
	root.name = "VaultFlag"
	root.position = pos
	root.rotation_degrees.y = -35.0
	parent_3d.add_child(root)
	var pole := _std(Color(0.35, 0.36, 0.34), 0.7, 0.4)
	_add_mesh(root, "Pole", _cyl(0.055, 4.6, 8), Vector3(0, 2.3, 0), pole)
	var flag_mat := _std(Color(0.92, 0.68, 0.12), 0.0, 0.7)
	flag_mat.emission_enabled = true
	flag_mat.emission = Color(0.95, 0.62, 0.1)
	flag_mat.emission_energy_multiplier = 0.35
	flag_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var flag := QuadMesh.new()
	flag.size = Vector2(1.5, 0.9)
	var flag_mi := _add_mesh(root, "Banner", flag, Vector3(0.78, 3.9, 0), flag_mat, Vector3.ZERO, false)
	flag_mi.rotation_degrees.y = 90.0
	var label := Label3D.new()
	label.name = "BannerText"
	label.text = "76"
	label.font_size = 96
	label.pixel_size = 0.006
	label.modulate = Color(0.10, 0.18, 0.45)
	label.outline_size = 0
	label.position = Vector3(0.78, 3.9, 0.03)
	label.rotation_degrees.y = 90.0
	label.double_sided = true
	root.add_child(label)

func _add_campfire_dressing() -> void:
	var campfire := parent_3d.get_node_or_null("Campfire") as Node3D
	if campfire == null:
		return
	var stone := _std(Color(0.30, 0.30, 0.29), 0.0, 0.95)
	for i in 9:
		var angle := TAU * float(i) / 9.0
		var mi := _add_mesh(campfire, "Stone", _sphere(0.15, 6, 4),
			Vector3(cos(angle) * 0.62, 0.06, sin(angle) * 0.62), stone,
			Vector3(0, rng.randf_range(0, 360), 0), false)
		mi.scale = Vector3(1.2, 0.55, 1.0)
	_add_fire_particles(campfire, Vector3(0, 0.35, 0), 1.0)
	var light := campfire.get_node_or_null("FireLight") as OmniLight3D
	if light:
		light.set_meta("base_energy", light.light_energy)
		flicker_lights.append(light)

func _add_fire_particles(parent: Node, pos: Vector3, scale_mult: float) -> void:
	var fire := GPUParticles3D.new()
	fire.name = "FireParticles"
	fire.position = pos
	fire.amount = 26
	fire.lifetime = 0.95
	fire.emitting = true
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.22
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 16.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 1.25
	pm.gravity = Vector3(0, 0.55, 0)
	pm.scale_min = 0.45 * scale_mult
	pm.scale_max = 1.1 * scale_mult
	pm.color = Color(1.0, 0.55, 0.18)
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.color_ramp = _make_fade_ramp()
	fire.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.34, 0.44) * scale_mult
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = soft_texture
	mat.vertex_color_use_as_albedo = true
	quad.material = mat
	fire.draw_pass_1 = quad
	parent.add_child(fire)

	var smoke := GPUParticles3D.new()
	smoke.name = "SmokeParticles"
	smoke.position = pos + Vector3(0, 0.4, 0)
	smoke.amount = 14
	smoke.lifetime = 2.8
	smoke.emitting = true
	var spm := ParticleProcessMaterial.new()
	spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	spm.emission_sphere_radius = 0.25
	spm.direction = Vector3(0, 1, 0)
	spm.spread = 22.0
	spm.initial_velocity_min = 0.25
	spm.initial_velocity_max = 0.55
	spm.gravity = Vector3(0, 0.18, 0)
	spm.scale_min = 0.8 * scale_mult
	spm.scale_max = 1.6 * scale_mult
	spm.color = Color(0.35, 0.33, 0.30, 0.5)
	spm.color_ramp = _make_fade_ramp()
	smoke.process_material = spm
	var smoke_quad := QuadMesh.new()
	smoke_quad.size = Vector2(1.0, 1.0) * scale_mult
	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smoke_mat.albedo_texture = soft_texture
	smoke_mat.vertex_color_use_as_albedo = true
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_quad.material = smoke_mat
	smoke.draw_pass_1 = smoke_quad
	parent.add_child(smoke)

func _make_fade_ramp() -> GradientTexture1D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture1D.new()
	tex.gradient = gradient
	return tex

func _add_distant_town() -> void:
	for i in 14:
		var angle := rng.randf_range(-0.2, 1.2)
		var radius := rng.randf_range(54.0, 70.0)
		var height := rng.randf_range(4.0, 10.0)
		var width := rng.randf_range(2.5, 5.5)
		var color := Color(0.16, 0.16, 0.15).lerp(Color(0.26, 0.24, 0.20), rng.randf())
		var mat := _std(color, 0.0, 1.0)
		var pos := Vector3(cos(angle) * radius, height * 0.5, sin(angle) * radius)
		_add_mesh(parent_3d, "FarBlock%d" % i, _box(Vector3(width, height, width * 0.8)),
			pos, mat, Vector3(0, rng.randf_range(0, 90), 0), false)

# ------------------------------------------------------------------ ruins

func _build_ruins() -> void:
	_add_ruin_building(Vector3(-9.0, 0, -7.0), 12.0, 1.0)
	_add_ruin_building(Vector3(8.0, 0, 4.0), -24.0, 1.15)
	_add_ruin_building(Vector3(1.0, 0, -14.0), 48.0, 0.85)
	_add_crater(Vector3(3.0, 0, 4.0), 3.4)
	_add_fire_barrel(Vector3(-2.0, 0, 3.0))
	_add_dead_tree(-14.0, -13.0, 1.3)
	_add_dead_tree(13.0, -10.0, 1.0)
	for i in 18:
		var angle := rng.randf_range(0.0, TAU)
		var radius := rng.randf_range(3.0, 20.0)
		_add_rubble(cos(angle) * radius, sin(angle) * radius, rng.randf_range(0.25, 0.8))
	_add_ash_particles()

func _add_ruin_building(pos: Vector3, rot_y: float, s: float) -> void:
	var root := Node3D.new()
	root.name = "RuinBuilding"
	root.position = pos
	root.rotation_degrees.y = rot_y
	root.scale = Vector3(s, s, s)
	parent_3d.add_child(root)
	var concrete := _std(Color(0.31, 0.29, 0.26), 0.0, 0.95)
	var dark := _std(Color(0.20, 0.19, 0.17), 0.0, 1.0)
	var rust := _std(Color(0.38, 0.22, 0.12), 0.5, 0.65)
	_add_mesh(root, "Slab", _box(Vector3(7.0, 0.35, 7.0)), Vector3(0, 0.17, 0), dark)
	for side in 4:
		var base := Basis(Vector3.UP, PI * 0.5 * float(side))
		for part in 3:
			if rng.randf() < 0.18:
				continue
			var height := rng.randf_range(1.4, 4.0)
			var local := Vector3(-2.2 + float(part) * 2.2, height * 0.5, 3.3)
			local = base * local
			var wall := _add_mesh(root, "Wall", _box(Vector3(1.7, height, 0.35)), local,
				concrete, Vector3(0, 90.0 * float(side), rng.randf_range(-3, 3)))
			if rng.randf() < 0.5:
				_add_mesh(wall, "Rebar", _cyl(0.025, 0.7, 4),
					Vector3(rng.randf_range(-0.6, 0.6), height * 0.5 + 0.3, 0), rust)
	for i in 5:
		var angle := rng.randf_range(0.0, TAU)
		var radius := rng.randf_range(4.0, 6.0)
		_add_rubble(pos.x + cos(angle) * radius, pos.z + sin(angle) * radius, rng.randf_range(0.2, 0.55))

func _add_rubble(x: float, z: float, s: float) -> void:
	var mat := _std(Color(0.30, 0.28, 0.25).lerp(Color(0.42, 0.40, 0.36), rng.randf()), 0.0, 1.0)
	var root := Node3D.new()
	root.name = "Rubble"
	root.position = Vector3(x, 0, z)
	root.rotation_degrees = Vector3(rng.randf_range(0, 360), rng.randf_range(0, 360), rng.randf_range(0, 360))
	root.scale = Vector3(s, s * 0.6, s)
	parent_3d.add_child(root)
	_add_mesh(root, "Chunk", _sphere(0.8, 5, 3), Vector3(0, 0.4, 0), mat, Vector3.ZERO, false)

func _add_crater(pos: Vector3, radius: float) -> void:
	var dark := _std(Color(0.10, 0.09, 0.08), 0.0, 1.0)
	var mi := _add_mesh(parent_3d, "Crater", _sphere(radius, 10, 4),
		Vector3(pos.x, 0.02, pos.z), dark, Vector3.ZERO, false)
	mi.scale = Vector3(1.0, 0.05, 1.0)
	var rim := _std(Color(0.26, 0.23, 0.20), 0.0, 1.0)
	for i in 12:
		var angle := TAU * float(i) / 12.0
		var rock := _add_mesh(parent_3d, "CraterRim", _sphere(0.45, 6, 4),
			Vector3(pos.x + cos(angle) * radius, 0.15, pos.z + sin(angle) * radius), rim,
			Vector3(0, rng.randf_range(0, 360), 0), false)
		rock.scale = Vector3(1.0, 0.45, 0.8)

func _add_fire_barrel(pos: Vector3) -> void:
	var metal := _std(Color(0.24, 0.20, 0.16), 0.6, 0.6)
	_add_mesh(parent_3d, "FireBarrel", _cyl(0.34, 0.95, 12), pos + Vector3(0, 0.47, 0), metal)
	var ember := Toon.emissive(Color(1.0, 0.5, 0.15), Color(1.0, 0.4, 0.1), 3.0, 0.008)
	_add_mesh(parent_3d, "BarrelFire", _sphere(0.26, 8, 5), pos + Vector3(0, 1.0, 0), ember,
		Vector3.ZERO, false)
	var light := OmniLight3D.new()
	light.name = "BarrelLight"
	light.position = pos + Vector3(0, 1.3, 0)
	light.light_color = Color(1.0, 0.55, 0.22)
	light.light_energy = 2.0
	light.omni_range = 8.0
	light.set_meta("base_energy", 2.0)
	parent_3d.add_child(light)
	flicker_lights.append(light)
	_add_fire_particles(parent_3d, pos + Vector3(0, 1.0, 0), 0.8)

func _add_ash_particles() -> void:
	var ash := GPUParticles3D.new()
	ash.name = "Ash"
	ash.position = Vector3(0, 10, 0)
	ash.amount = 120
	ash.lifetime = 9.0
	ash.preprocess = 4.0
	ash.emitting = true
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(24, 1, 24)
	pm.direction = Vector3(0.2, -1, 0.1)
	pm.spread = 25.0
	pm.initial_velocity_min = 0.25
	pm.initial_velocity_max = 0.7
	pm.gravity = Vector3(0.15, -0.12, 0.05)
	pm.scale_min = 0.4
	pm.scale_max = 1.0
	pm.color = Color(0.55, 0.48, 0.42, 0.35)
	ash.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.09, 0.09)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = soft_texture
	mat.vertex_color_use_as_albedo = true
	quad.material = mat
	ash.draw_pass_1 = quad
	parent_3d.add_child(ash)

# ------------------------------------------------------------------ existing props

func _upgrade_existing() -> void:
	var workbench := parent_3d.get_node_or_null("Workbench") as Node3D
	if workbench:
		var lamp := workbench.get_node_or_null("Lamp") as Node3D
		if lamp:
			var light := OmniLight3D.new()
			light.name = "LampLight"
			light.position = lamp.position + Vector3(0, 0.15, 0)
			light.light_color = Color(1.0, 0.76, 0.42)
			light.light_energy = 1.1
			light.omni_range = 4.5
			light.set_meta("base_energy", 1.1)
			workbench.add_child(light)
			flicker_lights.append(light)

	for node in parent_3d.get_children():
		if not is_instance_valid(node):
			continue
		var script: Script = node.get_script() as Script
		if script == null:
			continue
		var path := String(script.resource_path)
		if path.ends_with("LootItem.gd"):
			var glow := node.get_node_or_null("Glow") as Node3D
			if glow:
				var light := OmniLight3D.new()
				light.name = "LootLight"
				light.position = Vector3(0, 0.25, 0)
				light.light_color = Color(1.0, 0.78, 0.3)
				light.light_energy = 0.9
				light.omni_range = 2.8
				light.set_meta("base_energy", 0.9)
				node.add_child(light)
				flicker_lights.append(light)
		elif path.ends_with("VehicleBase.gd") and node is Node3D:
			var vehicle := node as Node3D
			var lamp := Toon.emissive(Color(1.0, 0.9, 0.6), Color(1.0, 0.85, 0.5), 1.8, 0.006)
			_add_mesh(vehicle, "HeadlightL", _sphere(0.09, 6, 4), Vector3(-0.7, 0.85, 1.9), lamp, Vector3.ZERO, false)
			_add_mesh(vehicle, "HeadlightR", _sphere(0.09, 6, 4), Vector3(0.7, 0.85, 1.9), lamp, Vector3.ZERO, false)

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Node3D:
			var enemy_3d := enemy as Node3D
			var eye_light := OmniLight3D.new()
			eye_light.name = "EyeGlow"
			eye_light.position = Vector3(0, 1.65, 0.28)
			eye_light.light_color = Color(1.0, 0.18, 0.12)
			eye_light.light_energy = 0.6
			eye_light.omni_range = 2.2
			eye_light.set_meta("base_energy", 0.6)
			enemy_3d.add_child(eye_light)
			flicker_lights.append(eye_light)

func _collect_idle_nodes() -> void:
	for node in parent_3d.get_children():
		if not is_instance_valid(node):
			continue
		var glow := node.get_node_or_null("Glow") as Node3D
		if glow:
			glow.set_meta("base_y", glow.position.y)
			glow.set_meta("phase", rng.randf_range(0.0, TAU))
			glow_nodes.append(glow)

# ------------------------------------------------------------------ post fx

func _setup_post_process() -> void:
	if parent_3d.get_node_or_null("PostProcessLayer") != null:
		return
	var layer := CanvasLayer.new()
	layer.name = "PostProcessLayer"
	layer.layer = 0
	var rect := ColorRect.new()
	rect.name = "PostFx"
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = POST_SHADER
	mat.set_shader_parameter("vignette_strength", 0.85 if profile == "camp" else 1.2)
	mat.set_shader_parameter("grain_amount", 0.026 if profile == "camp" else 0.04)
	mat.set_shader_parameter("aberration", 0.0008 if profile == "camp" else 0.0014)
	mat.set_shader_parameter("contrast", 1.04 if profile == "camp" else 1.08)
	if profile == "ruins":
		mat.set_shader_parameter("shadow_tint", Color(0.86, 0.9, 1.02))
		mat.set_shader_parameter("highlight_tint", Color(1.08, 0.98, 0.9))
	rect.material = mat
	layer.add_child(rect)
	parent_3d.add_child(layer)

# ------------------------------------------------------------------ animation

func _process(delta: float) -> void:
	elapsed += delta
	for light in flicker_lights:
		if not is_instance_valid(light):
			continue
		var base := float(light.get_meta("base_energy", light.light_energy))
		var offset := float(light.get_instance_id() % 23)
		light.light_energy = base * (0.86 + sin(elapsed * 11.0 + offset) * 0.08 + sin(elapsed * 23.0 + offset * 0.5) * 0.05)
	for glow in glow_nodes:
		if not is_instance_valid(glow):
			continue
		var base_y := float(glow.get_meta("base_y", 0.3))
		var phase := float(glow.get_meta("phase", 0.0))
		glow.position.y = base_y + sin(elapsed * 2.0 + phase) * 0.05
		glow.rotation.y = elapsed * 1.4 + phase
