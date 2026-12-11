extends RefCounted

## Процедурная low-poly сборка локаций «Акиба: Край Земли» (Log Horizon).
##
## Всё строится из примитивов (BoxMesh / CylinderMesh / SphereMesh) с
## StandardMaterial3D и кэшем материалов: на Android это дешевле, чем
## сотни отдельных ShaderMaterial-объектов. Трава и камни — MultiMesh
## (один draw call на слой). Никаких внешних ассетов: проект не зависит
## от ресурсов Fallout (лицензия Bethesda) и весит мегабайты.

const UiKit := preload("res://core/UiKit.gd")
const Textures := preload("res://core/Textures.gd")

## Сколько травяных карточек в слое (одна draw call).
const GRASS_TUFTS := 560
## Сколько кустов/молодой поросли в слое (одна draw call на батч).
const BUSH_CLUSTERS := 420
# Слой 20: только запросы размещения; луч взаимодействия игрока его исключает.
const BUILD_BLOCKER_LAYER := 1 << 19

static var _mat_cache: Dictionary = {}
static var _mesh_cache: Dictionary = {}
static var placement_blockers_enabled: bool = true

static func configure_build_blockers(enabled: bool) -> void:
	placement_blockers_enabled = enabled

static func mark_build_blocker(body: CollisionObject3D) -> void:
	if not placement_blockers_enabled:
		return
	body.add_to_group("build_blocker")
	body.collision_layer |= BUILD_BLOCKER_LAYER

static func placement_box(parent: Node, size: Vector3, position: Vector3,
		rotation_y: float = 0.0) -> StaticBody3D:
	if not placement_blockers_enabled:
		return null
	var body := StaticBody3D.new()
	body.name = "PlacementBlocker"
	body.add_to_group("build_blocker")
	body.collision_layer = BUILD_BLOCKER_LAYER
	body.collision_mask = 0 # только для запроса, не сталкивается с персонажами
	body.position = position
	body.rotation.y = rotation_y
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
	return body

# ---------------------------------------------------------------- материалы

static func mat(color: Color, metallic: float = 0.0, roughness: float = 0.85,
		emission: Color = Color(0, 0, 0), emission_energy: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%s|%.2f" % [color.to_html(), metallic, roughness, emission.to_html(), emission_energy]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	# На мобильных GPU Vertex-освещение дешевле, но при 1 направленном свете
	# пер-пиксельное освещение всё ещё быстрее draw-call'ов на материал.
	_mat_cache[key] = m
	return m

## Материал на реальной текстуре (см. core/Textures.gd). Кэш — там же,
## поэтому десятки стен с одним тайлом стоят один материал.
static func tex_mat(surface: String, uv: float = 2.0, tint: Color = Color.WHITE,
		roughness: float = 0.85) -> StandardMaterial3D:
	return Textures.material(surface, uv, tint, roughness)

static func weathered(surface: String, uv: float = 2.0, amount: float = 0.35) -> StandardMaterial3D:
	return Textures.weathered(surface, uv, amount)

static func unshaded(color: Color) -> StandardMaterial3D:
	return mat(color, 0.0, 1.0, color, 1.6)

static func ghost(color: Color, alpha: float = 0.25) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m

# ---------------------------------------------------------------- примитивы

static func box_mesh(size: Vector3) -> BoxMesh:
	var key := "b%s" % str(size)
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m := BoxMesh.new()
	m.size = size
	_mesh_cache[key] = m
	return m

static func cyl_mesh(radius: float, height: float, segments: int = 8) -> CylinderMesh:
	var key := "c%.3f|%.3f|%d" % [radius, height, segments]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = segments
	_mesh_cache[key] = m
	return m

static func sphere_mesh(radius: float, segments: int = 8, rings: int = 5) -> SphereMesh:
	var key := "s%.3f|%d|%d" % [radius, segments, rings]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = segments
	m.rings = rings
	_mesh_cache[key] = m
	return m

static func mesh_node(parent: Node, mesh: Mesh, position: Vector3,
		material: Material, rotation_y: float = 0.0, shadows: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = position
	mi.rotation.y = rotation_y
	mi.material_override = material
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func static_body(parent: Node, size: Vector3, position: Vector3,
		blocks_building: bool = true, rotation_y: float = 0.0,
		hit_surface: String = "stone") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.set_meta("hit_surface", hit_surface)
	if blocks_building:
		mark_build_blocker(body)
	body.position = position
	body.rotation.y = rotation_y
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)
	return body

static func static_cylinder_body(parent: Node, radius: float, height: float,
		position: Vector3, blocks_building: bool = true,
		hit_surface: String = "stone") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.set_meta("hit_surface", hit_surface)
	if blocks_building:
		mark_build_blocker(body)
	body.position = position
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var shape := CylinderShape3D.new()
	shape.radius = maxf(0.01, radius)
	shape.height = maxf(0.01, height)
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)
	return body

# ---------------------------------------------------------------- окружение

static func make_environment() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.22, 0.30, 0.36)
	sky_mat.sky_horizon_color = Color(0.72, 0.66, 0.52)
	sky_mat.ground_horizon_color = Color(0.40, 0.36, 0.28)
	sky_mat.ground_bottom_color = Color(0.13, 0.12, 0.11)
	sky_mat.sun_angle_max = 18.0
	sky.sky_material = sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.56, 0.55, 0.47)
	env.fog_density = 0.008
	env.fog_sky_affect = 0.4
	# Небо процедурное: SSAO/SSIL/SSR на мобиле не включаем — экономия GPU,
	# картинку держат контраст, туман и насыщенность.
	env.set("glow_enabled", false)
	env.set("ssao_enabled", false)
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.07
	env.adjustment_brightness = 1.02
	return env

static func make_sun(parent: Node) -> DirectionalLight3D:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-48.0, -42.0, 0.0)
	sun.light_color = Color(1.0, 0.93, 0.78)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 45.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.25
	sun.add_to_group("sun")
	parent.add_child(sun)
	return sun

## Звёздный купол: 220 маленьких квадов на полусфере 400 м, один MultiMesh
## и один unshaded-материал. Днём узел спрятан (см. WorldDirector).
static func make_stars(parent: Node) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var quad := QuadMesh.new()
	quad.size = Vector2(2.6, 2.6)
	mm.mesh = quad
	mm.use_colors = true
	mm.instance_count = 220
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	for i in mm.instance_count:
		var theta := rng.randf() * TAU
		var phi := acos(rng.randf_range(0.06, 1.0))
		var r := 400.0
		var p := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta)) * r
		var s := rng.randf_range(0.5, 1.5)
		var t := Transform3D(Basis().scaled(Vector3(s, s, s)), p)
		mm.set_instance_transform(i, t)
		# Разная температура звёзд: голубоватые, белые, тёплые.
		var hue := rng.randf()
		var c := Color(0.85, 0.9, 1.0).lerp(Color(1.0, 0.95, 0.82), hue)
		c.a = rng.randf_range(0.45, 1.0)  # через instance color — яркость
		mm.set_instance_color(i, c)
	var node := MultiMeshInstance3D.new()
	node.name = "Stars"
	node.multimesh = mm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1, 1, 1)
	m.disable_receive_shadows = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	node.add_to_group("stars")
	parent.add_child(node)
	return node

# ---------------------------------------------------------------- земля

static func build_ground(parent: Node3D, radius: float = 64.0, camp: bool = true) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(radius * 2.0, radius * 2.0)
	plane.subdivide_width = 8
	plane.subdivide_depth = 8
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = plane
	# Земля лагеря — трава, каменистая пустошь — булыжник. Тайл 256 px
	# повторяется 24 раза по 128 м: на телефоне ~5 px на тексель, без мыла.
	if camp:
		mi.material_override = tex_mat("grass", 24.0, Color(0.92, 1.0, 0.88), 0.95)
	else:
		mi.material_override = tex_mat("cobble", 18.0, Color(0.86, 0.84, 0.80), 0.95)
	parent.add_child(mi)

	var body := StaticBody3D.new()
	body.name = "GroundBody"
	body.set_meta("hit_surface", "earth" if camp else "stone")
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(radius * 2.0, 1.0, radius * 2.0)
	cs.shape = shape
	cs.position = Vector3(0, -0.5, 0)
	body.add_child(cs)
	parent.add_child(body)

	# Тропа через локацию: плоская полоса, без коллизии.
	var path := MeshInstance3D.new()
	path.name = "Trail"
	var path_mesh := PlaneMesh.new()
	path_mesh.size = Vector2(radius * 1.8, 4.2)
	path.mesh = path_mesh
	path.position = Vector3(0, 0.02, 0)
	# Утоптанная тропа: песок/глина, сильно вытянутый тайл вдоль полосы.
	path.material_override = tex_mat("sand", 12.0, Color(0.72, 0.66, 0.58), 0.97)
	parent.add_child(path)
	placement_box(parent, Vector3(radius * 1.8, 0.12, 4.2), Vector3(0, 0.06, 0))

# ---------------------------------------------------------------- природа

static func build_nature(parent: Node3D, rng: RandomNumberGenerator, count: int = 46, radius: float = 52.0) -> void:
	# Деревья
	for i in count:
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(14.0, radius)
		var pos := Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
		if rng.randf() < 0.55:
			_add_pine(parent, pos, rng.randf_range(0.8, 1.5))
		else:
			_add_dead_tree(parent, pos, rng.randf_range(0.7, 1.2))

	# Трава: MultiMesh из двух скрещённых карточек с альфа-текстурой пучка.
	# Раньше были вертикальные боксы — читались как «столбики». Крест
	# 0.52×0.52 м с текстурой травинок (128 px, 13 КБ) при 480 инстансах —
	# всё та же одна draw call, но силуэт живой и нет billboard-шейдера.
	var grass := MultiMesh.new()
	grass.transform_format = MultiMesh.TRANSFORM_3D
	grass.mesh = grass_cross_mesh()
	grass.use_colors = true
	grass.instance_count = GRASS_TUFTS
	for i in grass.instance_count:
		var ang := rng.randf() * TAU
		# Ближе к центру лагеря трава реже (там тропа и кострище).
		var dist := rng.randf_range(3.0, radius * 0.9)
		var t := Transform3D()
		t.origin = Vector3(cos(ang) * dist, 0.24, sin(ang) * dist)
		var s := rng.randf_range(0.75, 1.45)
		t.basis = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s))
		grass.set_instance_transform(i, t)
		# Разброс цвета: сухие/сочные пятна без второго материала.
		var dry := rng.randf()
		grass.set_instance_color(i, Color(1.0, 1.0, 1.0).lerp(
			Color(1.18, 1.05, 0.72), dry * 0.55))
	var mm := MultiMeshInstance3D.new()
	mm.name = "Grass"
	mm.multimesh = grass
	mm.material_override = grass_material()
	mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mm)

	# Камни: тоже MultiMesh.
	var rocks := MultiMesh.new()
	rocks.transform_format = MultiMesh.TRANSFORM_3D
	rocks.mesh = sphere_mesh(0.5, 6, 4)
	rocks.instance_count = 90
	for i in rocks.instance_count:
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(4.0, radius * 0.95)
		var t := Transform3D()
		t.origin = Vector3(cos(ang) * dist, 0.08, sin(ang) * dist)
		t.basis = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(
			rng.randf_range(0.6, 1.6), rng.randf_range(0.3, 0.7), rng.randf_range(0.6, 1.4)))
		rocks.set_instance_transform(i, t)
	var rm := MultiMeshInstance3D.new()
	rm.name = "Rocks"
	rm.multimesh = rocks
	rm.material_override = mat(Color(0.42, 0.42, 0.40), 0.0, 0.9)
	parent.add_child(rm)

## Материал травяной карточки: без света по нормали, но с двусторонней
## отрисовкой и альфа-отсечкой (дешевле прозрачности и без сортировки).
## Куст/поросль: две скрещённые карточки с той же листвой, что и деревья.
static func foliage_material() -> StandardMaterial3D:
	if _mat_cache.has("foliage"):
		return _mat_cache["foliage"]
	var m := StandardMaterial3D.new()
	var tex: Texture2D = null
	var path := "res://assets/textures/leaves_card.png"
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex != null:
		m.albedo_texture = tex
	else:
		m.albedo_color = Color(0.24, 0.38, 0.20)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.42
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.92
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_mat_cache["foliage"] = m
	return m

## Лесной подлесок: 420 пучков листвы в ДВУХ MultiMesh-слоях.
## Ближний слой (45%) стоит вплотную к игроку и всегда виден, дальний
## (55%) раскидан по округе и гаснет за 40 м — так силуэт леса плотный,
## но draw call'ов ровно два, а не 420.
static func build_understory(parent: Node3D, rng: RandomNumberGenerator,
		radius: float = 52.0) -> Node3D:
	var root := Node3D.new()
	root.name = "Understory"
	parent.add_child(root)
	var near_count := int(float(BUSH_CLUSTERS) * 0.45)
	var far_count := BUSH_CLUSTERS - near_count
	_understory_layer(root, rng, near_count, 9.0, radius * 0.55, "UnderstoryNear", 0.0)
	_understory_layer(root, rng, far_count, radius * 0.45, radius, "UnderstoryFar", 40.0)
	return root

static func _understory_layer(parent: Node3D, rng: RandomNumberGenerator, count: int,
		min_dist: float, max_dist: float, node_name: String, cull_distance: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = grass_cross_mesh()
	mm.instance_count = count
	for i in count:
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(min_dist, max_dist)
		var pos := Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
		var s := rng.randf_range(0.55, 1.35)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(
			Vector3(s, s * rng.randf_range(0.8, 1.5), s))
		mm.set_instance_transform(i, Transform3D(basis, pos))
		# Молодая поросль светлее и желтее зрелой листвы.
		var fresh := rng.randf()
		mm.set_instance_color(i, Color(0.86, 1.0, 0.78).lerp(
			Color(1.12, 1.06, 0.72), fresh))
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = mm
	node.material_override = foliage_material()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if cull_distance > 0.0:
		node.visibility_range_end = cull_distance
		node.visibility_range_end_margin = 6.0
		node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	parent.add_child(node)

## Две карточки крестом: с любого ракурса видна хотя бы одна, и не нужен
## billboard-шейдер (на мобильном он дороже и «плывёт» при повороте камеры).
static func grass_cross_mesh() -> ArrayMesh:
	if _mesh_cache.has("grasscross"):
		return _mesh_cache["grasscross"]
	var half := 0.26
	var out := ArrayMesh.new()
	var verts := PackedVector3Array([
		Vector3(-half, 0.0, 0), Vector3(half, 0.0, 0),
		Vector3(half, 0.52, 0), Vector3(-half, 0.52, 0),
		Vector3(0, 0.0, -half), Vector3(0, 0.0, half),
		Vector3(0, 0.52, half), Vector3(0, 0.52, -half),
	])
	var uvs := PackedVector2Array([
		Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0),
		Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0),
	])
	var idx := PackedInt32Array([0, 1, 2, 0, 2, 3, 4, 5, 6, 4, 6, 7])
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for i in verts.size():
		normals.append(Vector3.UP)
		colors.append(Color.WHITE)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_NORMAL] = normals
	# Цвета нужны, чтобы работал MultiMesh.set_instance_color (сухие пятна).
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = idx
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mesh_cache["grasscross"] = out
	return out

static func grass_material(use_vertex_color: bool = true) -> StandardMaterial3D:
	var key := "grasscard|%s" % str(use_vertex_color)
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	var tex: Texture2D = null
	var path := "res://assets/textures/grass_card.png"
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex != null:
		m.albedo_texture = tex
	else:
		m.albedo_color = Color(0.35, 0.45, 0.24)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.45
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = use_vertex_color
	m.roughness = 0.95
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	# Трава не должна «светиться» при закате сбоку — приглушаем вклад нормали.
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_mat_cache[key] = m
	return m

static func _add_pine(parent: Node3D, pos: Vector3, scale: float) -> void:
	var tree := Node3D.new()
	tree.position = pos
	parent.add_child(tree)
	mesh_node(tree, cyl_mesh(0.16 * scale, 2.0 * scale), Vector3(0, 1.0 * scale, 0),
		mat(Color(0.24, 0.19, 0.15)))
	for i in 3:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.02
		cone.bottom_radius = (1.05 - float(i) * 0.24) * scale
		cone.height = 1.5 * scale
		cone.radial_segments = 7
		mesh_node(tree, cone, Vector3(0, (1.9 + float(i) * 0.9) * scale, 0),
			mat(Color(0.20, 0.34, 0.22)), 0.0, false)
	# Ствол физически останавливает персонажей; широкая крона остаётся
	# только строительным запретом, чтобы постройки не возникали в дереве.
	static_body(tree, Vector3(0.42 * scale, 2.0 * scale, 0.42 * scale),
		Vector3(0, 1.0 * scale, 0))
	placement_box(tree, Vector3(2.2 * scale, 4.8 * scale, 2.2 * scale),
		Vector3(0, 2.4 * scale, 0))

static func _add_dead_tree(parent: Node3D, pos: Vector3, scale: float) -> void:
	var tree := Node3D.new()
	tree.position = pos
	parent.add_child(tree)
	mesh_node(tree, cyl_mesh(0.14 * scale, 2.8 * scale), Vector3(0, 1.4 * scale, 0),
		mat(Color(0.28, 0.24, 0.20)))
	for i in 3:
		var br := mesh_node(tree, cyl_mesh(0.06 * scale, 1.0 * scale),
			Vector3(0, (1.6 + float(i) * 0.45) * scale, 0), mat(Color(0.26, 0.22, 0.18)))
		br.rotation = Vector3(0.7, float(i) * 2.1, 0.5)
	static_body(tree, Vector3(0.38 * scale, 2.8 * scale, 0.38 * scale),
		Vector3(0, 1.4 * scale, 0))
	placement_box(tree, Vector3(2.4 * scale, 3.4 * scale, 2.4 * scale),
		Vector3(0, 1.7 * scale, 0))

# ---------------------------------------------------------------- руины

static func build_ruins(parent: Node3D, rng: RandomNumberGenerator, count: int = 5) -> void:
	for i in count:
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(18.0, 44.0)
		_build_ruin_building(parent, Vector3(cos(ang) * dist, 0.0, sin(ang) * dist),
			rng.randf() * TAU, rng.randf_range(0.85, 1.25), rng)
	# Воронки
	for i in 4:
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(16.0, 40.0)
		var pos := Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
		var crater := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = rng.randf_range(1.6, 2.6)
		cyl.bottom_radius = cyl.top_radius * 0.85
		cyl.height = 0.20
		cyl.radial_segments = 12
		crater.mesh = cyl
		crater.position = pos + Vector3(0, -0.06, 0)
		crater.material_override = mat(Color(0.17, 0.16, 0.15), 0.0, 1.0)
		parent.add_child(crater)

static func _build_ruin_building(parent: Node3D, pos: Vector3, rot: float, s: float,
		rng: RandomNumberGenerator) -> void:
	var b := Node3D.new()
	b.position = pos
	b.rotation.y = rot
	parent.add_child(b)
	var wall_col := Color(0.55, 0.52, 0.46)
	var wall_mat := tex_mat("cobble", 2.0, Color(0.98, 0.96, 0.92), 0.9)
	var floor_mat := tex_mat("concrete", 2.0, Color(0.95, 0.93, 0.9), 0.95)
	var w := 6.0 * s
	var d := 5.0 * s
	var h := 3.2 * s
	# Пол
	mesh_node(b, box_mesh(Vector3(w, 0.16, d)), Vector3(0, 0.08, 0), floor_mat)
	static_body(b, Vector3(w, 0.16, d), Vector3(0, 0.08, 0), false)
	# Три стены и одна обрушенная
	mesh_node(b, box_mesh(Vector3(w, h, 0.22)), Vector3(0, h * 0.5, -d * 0.5), wall_mat)
	static_body(b, Vector3(w, h, 0.22), Vector3(0, h * 0.5, -d * 0.5))
	mesh_node(b, box_mesh(Vector3(0.22, h * 0.8, d)), Vector3(-w * 0.5, h * 0.4, 0), wall_mat)
	static_body(b, Vector3(0.22, h * 0.8, d), Vector3(-w * 0.5, h * 0.4, 0))
	mesh_node(b, box_mesh(Vector3(0.22, h * 0.55, d * 0.7)), Vector3(w * 0.5, h * 0.27, d * 0.1),
		tex_mat("brick", 2.0, Color(1.0, 0.95, 0.9), 0.92))
	static_body(b, Vector3(0.22, h * 0.55, d * 0.7), Vector3(w * 0.5, h * 0.27, d * 0.1))
	# Обломки
	for i in 5:
		var rub := box_mesh(Vector3(rng.randf_range(0.3, 0.9), rng.randf_range(0.2, 0.5),
			rng.randf_range(0.3, 0.9)))
		var p := Vector3(rng.randf_range(-w * 0.5, w * 0.5), 0.16,
			rng.randf_range(-d * 0.5, d * 0.5))
		var node := mesh_node(b, rub, p, weathered("cobble", 1.5))
		node.rotation.y = rng.randf() * TAU
	# Крыша-обломок
	var roof := mesh_node(b, box_mesh(Vector3(w * 0.5, 0.14, d * 0.6)),
		Vector3(w * 0.18, h * 0.55, 0), tex_mat("wood_dark", 2.0, Color(0.9, 0.86, 0.82), 0.9))
	roof.rotation = Vector3(0.0, 0.0, -0.35)

# ---------------------------------------------------------------- лагерь

static func build_camp(parent: Node3D, rng: RandomNumberGenerator) -> Node3D:
	var camp := Node3D.new()
	camp.name = "CampBase"
	parent.add_child(camp)

	# Частокол по периметру с проходом на юге.
	var wall_col := Color(0.36, 0.32, 0.26)
	var fence_mat := tex_mat("wood_dark", 1.0, Color(1.0, 0.97, 0.94), 0.9)
	for i in 18:
		var ang := TAU * float(i) / 18.0
		if absf(ang) < 0.28 or absf(ang - TAU) < 0.28:
			continue
		var r := 13.0
		var pos := Vector3(cos(ang) * r, 0.0, sin(ang) * r)
		var post := mesh_node(camp, box_mesh(Vector3(0.9, 2.2, 0.35)), pos + Vector3(0, 1.1, 0),
			fence_mat, -ang + PI * 0.5)
		post.rotation.x = 0.0
		static_body(camp, Vector3(0.9, 2.2, 0.35), pos + Vector3(0, 1.1, 0),
			true, -ang + PI * 0.5)

	# Ворота Акибы
	var gate := Node3D.new()
	gate.position = Vector3(0, 0, 13.0)
	camp.add_child(gate)
	for side in [-1.0, 1.0]:
		mesh_node(gate, box_mesh(Vector3(0.7, 4.0, 0.7)), Vector3(side * 2.6, 2.0, 0),
			tex_mat("metal", 2.0, Color(0.42, 0.55, 0.92), 0.42))
		mesh_node(gate, box_mesh(Vector3(0.8, 0.4, 0.8)), Vector3(side * 2.6, 3.4, 0),
			unshaded(Color(0.96, 0.76, 0.18)))
		static_body(gate, Vector3(0.8, 4.0, 0.8), Vector3(side * 2.6, 2.0, 0))
	mesh_node(gate, box_mesh(Vector3(6.0, 0.7, 0.9)), Vector3(0, 3.9, 0),
		mat(Color(0.22, 0.32, 0.54), 0.6, 0.35))
	static_body(gate, Vector3(6.0, 0.7, 0.9), Vector3(0, 3.9, 0))

	# Кострище + свет
	var fire_pos := Vector3(-4.0, 0, 2.0)
	_add_fire(camp, fire_pos)

	# Палатка
	_add_tent(camp, Vector3(5.5, 0, -3.0), 0.6)
	# Навес-верстак
	_add_workbench_stand(camp, Vector3(2.0, 0, 5.0))

	# Ящики и бочки
	for i in 6:
		var p := Vector3(rng.randf_range(-9.0, 9.0), 0.4, rng.randf_range(-9.0, 9.0))
		if p.length() < 3.0:
			continue
		if i % 2 == 0:
			var yaw := rng.randf()
			mesh_node(camp, box_mesh(Vector3(0.9, 0.8, 0.9)), p,
			tex_mat("planks", 1.0, Color(1.0, 0.96, 0.9), 0.9), yaw)
			static_body(camp, Vector3(0.95, 0.85, 0.95), p)
		else:
			mesh_node(camp, cyl_mesh(0.42, 0.95), p,
				tex_mat("metal", 1.5, Color(0.62, 0.78, 0.62), 0.5))
			static_body(camp, Vector3(0.9, 0.95, 0.9), p)

	# Прожектор на мачте
	var mast := Node3D.new()
	mast.position = Vector3(-11.0, 0, -11.0)
	camp.add_child(mast)
	mesh_node(mast, cyl_mesh(0.12, 6.0), Vector3(0, 3.0, 0), mat(Color(0.22, 0.22, 0.22)))
	static_body(mast, Vector3(0.35, 6.0, 0.35), Vector3(0, 3.0, 0))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 6.2, 0)
	lamp.light_color = Color(1.0, 0.82, 0.55)
	lamp.light_energy = 2.0
	lamp.omni_range = 16.0
	mast.add_child(lamp)
	mesh_node(mast, sphere_mesh(0.22, 6, 4), Vector3(0, 6.2, 0), unshaded(Color(1.0, 0.88, 0.6)))

	return camp

static func _add_fire(parent: Node3D, pos: Vector3) -> void:
	var fire := Node3D.new()
	fire.position = pos
	parent.add_child(fire)
	placement_box(fire, Vector3(1.8, 0.7, 1.8), Vector3(0, 0.35, 0))
	for i in 8:
		var ang := TAU * float(i) / 8.0
		mesh_node(fire, sphere_mesh(0.20, 5, 3), Vector3(cos(ang) * 0.66, 0.10, sin(ang) * 0.66),
			mat(Color(0.35, 0.34, 0.32)), 0.0, false)
	for i in 3:
		var log_mi := mesh_node(fire, cyl_mesh(0.08, 1.1), Vector3(0, 0.18, 0),
			mat(Color(0.25, 0.17, 0.11)), float(i) * 1.05)
		log_mi.rotation.z = PI * 0.5
	var flame := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.02
	cone.bottom_radius = 0.34
	cone.height = 0.9
	cone.radial_segments = 7
	flame.mesh = cone
	flame.position = Vector3(0, 0.6, 0)
	flame.material_override = mat(Color(1.0, 0.52, 0.16), 0.0, 1.0, Color(1.0, 0.45, 0.1), 3.0)
	fire.add_child(flame)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.62, 0.28)
	light.light_energy = 2.4
	light.omni_range = 11.0
	light.position = Vector3(0, 1.2, 0)
	light.add_to_group("fire_lights")
	fire.add_child(light)
	_add_embers(fire)

static func _add_embers(parent: Node3D) -> void:
	var p := GPUParticles3D.new()
	p.name = "Embers"
	p.amount = 24
	p.lifetime = 2.2
	p.position = Vector3(0, 0.6, 0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.3
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 20.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 1.4
	pm.gravity = Vector3(0, 0.5, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.0
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.08, 0.08)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.albedo_color = Color(1.0, 0.62, 0.24, 0.9)
	quad.material = qm
	p.draw_pass_1 = quad
	p.add_to_group("gpuparticles")
	parent.add_child(p)

static func _add_tent(parent: Node3D, pos: Vector3, rot: float) -> void:
	var tent := Node3D.new()
	tent.position = pos
	tent.rotation.y = rot
	parent.add_child(tent)
	var body := mesh_node(tent, box_mesh(Vector3(3.2, 1.8, 2.4)), Vector3(0, 0.9, 0),
		mat(Color(0.42, 0.36, 0.24)))
	body.rotation.x = 0.0
	var roof := mesh_node(tent, box_mesh(Vector3(3.5, 0.12, 1.3)), Vector3(0, 1.95, -0.62),
		mat(Color(0.34, 0.30, 0.21)))
	roof.rotation.x = 0.55
	var roof2 := mesh_node(tent, box_mesh(Vector3(3.5, 0.12, 1.3)), Vector3(0, 1.95, 0.62),
		mat(Color(0.34, 0.30, 0.21)))
	roof2.rotation.x = -0.55
	static_body(tent, Vector3(3.2, 1.8, 2.4), Vector3(0, 0.9, 0))

static func _add_workbench_stand(parent: Node3D, pos: Vector3) -> void:
	var stand := Node3D.new()
	stand.position = pos
	parent.add_child(stand)
	static_body(stand, Vector3(2.5, 1.2, 1.2), Vector3(0, 0.6, 0))
	mesh_node(stand, box_mesh(Vector3(2.4, 0.14, 1.1)), Vector3(0, 1.0, 0), mat(Color(0.34, 0.28, 0.20)))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			mesh_node(stand, box_mesh(Vector3(0.12, 1.0, 0.12)),
				Vector3(sx * 1.05, 0.5, sz * 0.42), mat(Color(0.26, 0.22, 0.17)))
	mesh_node(stand, box_mesh(Vector3(0.6, 0.10, 0.30)), Vector3(-0.4, 1.12, 0.1),
		mat(Color(0.55, 0.55, 0.58), 0.7, 0.3))
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(0.45, 0.78, 1.0)
	lamp.light_energy = 1.1
	lamp.omni_range = 5.5
	lamp.position = Vector3(0, 1.6, 0)
	stand.add_child(lamp)

# ---------------------------------------------------------------- утилиты

static func random_point(rng: RandomNumberGenerator, min_r: float, max_r: float) -> Vector3:
	var ang := rng.randf() * TAU
	var dist := rng.randf_range(min_r, max_r)
	return Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)

static func label3d(parent: Node, text: String, pos: Vector3, color: Color,
		size: int = 44) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = size
	label.outline_size = 10
	label.modulate = color
	label.pixel_size = 0.012
	parent.add_child(label)
	return label
