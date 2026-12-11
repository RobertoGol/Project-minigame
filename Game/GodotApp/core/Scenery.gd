extends RefCounted

## 400+ объектов декора, собранных кодом из 10 базовых мешей и библиотеки
## материалов (core/Textures.gd). Ни одного лишнего файла: всё — примитивы
## с кэшем мешей и материалов, поэтому сборка не растёт, а сцена богатеет.
##
## Принципы производительности:
##  * мелкий декор (камни, щебень, сучья) — MultiMesh, один draw call;
##  * средний декор (ящики, бочки, заборы) — отдельные узлы, но материалы
##    общие, значит батчинг по материалу;
##  * у каждого узла есть `lod_hint` в имени — WorldDirector гасит мелочь
##    на расстоянии;
##  * коллизии есть только у того, во что можно упереться (стены, крупные
##    ящики), у щебня и травы их нет.

const WB := preload("res://core/WorldBuilder.gd")
const Textures := preload("res://core/Textures.gd")

## Сколько объектов каждого типа ставит каждый биом.
const DENSITY := {
	"camp": {"crate": 26, "barrel": 22, "fence": 24, "stone": 64, "log": 22,
		"stump": 18, "bush": 44, "cart": 6, "tent": 4, "rack": 8, "debris": 96,
		"sack": 18, "bucket": 16, "sign": 9, "post": 28},
	"vault_start": {"crate": 14, "barrel": 12, "fence": 18, "stone": 48, "log": 18,
		"stump": 12, "bush": 36, "cart": 2, "tent": 3, "rack": 5, "debris": 72,
		"sack": 12, "bucket": 8, "sign": 6, "post": 20},
	"ruins": {"crate": 16, "barrel": 12, "fence": 12, "stone": 100, "log": 14,
		"stump": 10, "bush": 30, "cart": 9, "tent": 2, "rack": 6, "debris": 150,
		"sack": 8, "bucket": 8, "sign": 6, "post": 24, "wall_chunk": 24},
	# Обочина трассы: много мусора и знаков, мало крупных построек.
	"road": {"crate": 12, "barrel": 18, "fence": 8, "stone": 40, "log": 10,
		"stump": 6, "bush": 36, "cart": 5, "tent": 1, "rack": 4, "debris": 130,
		"sack": 10, "bucket": 10, "sign": 14, "post": 34, "wall_chunk": 8},
}

static var _mesh_cache: Dictionary = {}
## Батчи мелкого декора: ключ -> {"mesh": Mesh, "mat": Material, "xforms": [...],
## "colors": [...]}. В конце populate() каждый батч становится одним
## MultiMeshInstance3D, то есть одна draw call на тип мелочи.
static var _batches: Dictionary = {}

# ------------------------------------------------------------------ меши

static func _crate_mesh(s: float) -> BoxMesh:
	var key := "crate%.2f" % s
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m := BoxMesh.new()
	m.size = Vector3(0.8 * s, 0.62 * s, 0.8 * s)
	_mesh_cache[key] = m
	return m

static func _barrel_mesh(s: float) -> CylinderMesh:
	var key := "barrel%.2f" % s
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m := CylinderMesh.new()
	m.top_radius = 0.34 * s
	m.bottom_radius = 0.36 * s
	m.height = 0.86 * s
	m.radial_segments = 10
	_mesh_cache[key] = m
	return m

static func _stump_mesh(s: float) -> CylinderMesh:
	var key := "stump%.2f" % s
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m := CylinderMesh.new()
	m.top_radius = 0.28 * s
	m.bottom_radius = 0.34 * s
	m.height = 0.42 * s
	m.radial_segments = 8
	_mesh_cache[key] = m
	return m

# ------------------------------------------------------------------ постройка

## Ставит весь декор биома. Возвращает корневой узел (для тестов/LOD).
## materials_seen — сколько различных материалов задействовано (для отчёта).
static func populate(parent: Node3D, rng: RandomNumberGenerator, profile: String = "camp",
		radius: float = 44.0) -> Node3D:
	var root := Node3D.new()
	root.name = "Scenery"
	parent.add_child(root)
	var plan: Dictionary = DENSITY.get(profile, DENSITY["camp"])
	_batches.clear()
	var total := 0
	for kind in plan:
		var count: int = int(plan[kind])
		for i in count:
			var ang := rng.randf() * TAU
			var dist := rng.randf_range(6.0, radius)
			var pos := Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
			# Не застраиваем вход в лагерь и центр (там тропа/кострище).
			if absf(pos.x) < 3.4 and pos.z > 6.0:
				continue
			if pos.length() < 4.5:
				continue
			_place(root, kind, pos, rng)
			total += 1
	# Мелочь (камни, щебень, кусты, сучья, столбы) — в MultiMesh: по одной
	# draw call на батч вместо сотни отдельных MeshInstance3D.
	root.set_meta("batches", flush_batches(root))
	root.set_meta("object_count", total)
	return root

## Добавить мелочь в батч вместо отдельного узла.
static func _batch(mesh: Mesh, mat: Material, xform: Transform3D,
		color: Color = Color.WHITE) -> void:
	var key := "%d|%d" % [mesh.get_instance_id(), mat.get_instance_id()]
	if not _batches.has(key):
		_batches[key] = {"mesh": mesh, "mat": mat, "xforms": [], "colors": []}
	_batches[key]["xforms"].append(xform)
	_batches[key]["colors"].append(color)

## Развернуть все батчи в MultiMeshInstance3D (по одной draw call на батч).
static func flush_batches(parent: Node3D) -> int:
	var created := 0
	for key in _batches:
		var b: Dictionary = _batches[key]
		var xforms: Array = b["xforms"]
		if xforms.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = b["mesh"]
		mm.instance_count = xforms.size()
		for i in xforms.size():
			mm.set_instance_transform(i, xforms[i])
			mm.set_instance_color(i, b["colors"][i])
		var node := MultiMeshInstance3D.new()
		node.name = "Batch"
		node.multimesh = mm
		node.material_override = b["mat"]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)
		created += 1
	_batches.clear()
	return created

static func _place(root: Node3D, kind: String, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var seed_value := int(pos.x * 131.0 + pos.z * 17.0) + rng.randi()
	var yaw := rng.randf() * TAU
	match kind:
		"crate":
			var s := rng.randf_range(0.8, 1.3)
			var m := Textures.variant("lightwood", seed_value, 1.0, 0.9)
			var box := WB.mesh_node(root, _crate_mesh(s), pos + Vector3(0, 0.31 * s, 0), m, yaw)
			box.name = "Crate"
			WB.static_body(root, Vector3(0.84 * s, 0.68 * s, 0.84 * s),
				pos + Vector3(0, 0.31 * s, 0), true, yaw, "wood")
			# Обвязка ящика металлической полосой — две детали вместо одной.
			WB.mesh_node(box, WB.box_mesh(Vector3(0.84 * s, 0.06 * s, 0.84 * s)),
				Vector3(0, 0.05, 0), Textures.style("metal_rust"), 0.0, false)
		"barrel":
			var s2 := rng.randf_range(0.9, 1.2)
			var b := WB.mesh_node(root, _barrel_mesh(s2), pos + Vector3(0, 0.43 * s2, 0),
				Textures.variant("metal", seed_value, 1.5, 0.55), yaw)
			b.name = "Barrel"
			WB.static_body(root, Vector3(0.76 * s2, 0.9 * s2, 0.76 * s2),
				pos + Vector3(0, 0.43 * s2, 0), true, yaw, "metal")
			WB.mesh_node(b, WB.cyl_mesh(0.37 * s2, 0.05 * s2, 10), Vector3(0, 0.2 * s2, 0),
				Textures.style("metal_rust"), 0.0, false)
			WB.mesh_node(b, WB.cyl_mesh(0.37 * s2, 0.05 * s2, 10), Vector3(0, -0.2 * s2, 0),
				Textures.style("metal_rust"), 0.0, false)
		"fence":
			var fm := Textures.style("camp_fence")
			for seg in 3:
				var off := Vector3(cos(yaw), 0.0, sin(yaw)) * float(seg) * 0.95
				WB.mesh_node(root, WB.box_mesh(Vector3(0.86, 1.5, 0.14)),
					pos + off + Vector3(0, 0.75, 0), fm, yaw)
			WB.static_body(root, Vector3(2.9, 1.5, 0.4),
				pos + Vector3(0, 0.75, 0), true, yaw, "wood")
		"stone":
			var rock_mesh := WB.sphere_mesh(0.5, 6, 4)
			var s3 := rng.randf_range(0.45, 1.24)
			var xf := Transform3D(
				Basis(Vector3.UP, yaw).scaled(Vector3(s3, s3 * rng.randf_range(0.45, 0.8),
					s3 * rng.randf_range(0.8, 1.2))),
				pos + Vector3(0, 0.12, 0))
			_batch(rock_mesh, Textures.variant("blockstone", seed_value, 1.5, 0.92), xf)
			# Крупный валун батчится визуально, но получает отдельную простую
			# форму: не даём проходить сквозь камень и строить поверх него.
			WB.static_body(root, Vector3(s3, s3 * 0.75, s3),
				pos + Vector3(0, 0.12, 0), true, yaw)
		"log":
			var log_scale := rng.randf_range(0.9, 1.6)
			var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, PI * 0.5)
			basis = basis.scaled(Vector3(1, 1, log_scale))
			_batch(WB.cyl_mesh(0.16, 1.0, 8), Textures.style("wood_charred"),
				Transform3D(basis, pos + Vector3(0, 0.16, 0)))
			WB.static_body(root, Vector3(log_scale + 0.12, 0.4, 0.4),
				pos + Vector3(0, 0.16, 0), true, yaw, "wood")
		"stump":
			var st_sc := rng.randf_range(0.9, 1.4)
			_batch(_stump_mesh(1.0), Textures.style("wood_charred"),
				Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(st_sc, st_sc, st_sc)),
					pos + Vector3(0, 0.2, 0)))
			WB.static_body(root, Vector3(0.68 * st_sc, 0.48 * st_sc, 0.68 * st_sc),
				pos + Vector3(0, 0.2, 0), true, yaw, "wood")
		"bush":
			var bm := Textures.variant("grass", seed_value, 8.0, 0.95)
			for i in 3:
				var off2 := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
				var bs := rng.randf_range(0.56, 0.92)
				_batch(WB.sphere_mesh(0.5, 6, 4), bm,
					Transform3D(Basis().scaled(Vector3(bs, bs * 0.7, bs)),
						pos + off2 + Vector3(0, 0.28, 0)))
			# Кусты остаются проходимыми, но стройка не должна появляться
			# внутри заметного кластера листвы.
			WB.placement_box(root, Vector3(1.8, 0.9, 1.8), pos + Vector3(0, 0.45, 0))
		"cart":
			var cm := Textures.style("hull_wood_old")
			var body := WB.mesh_node(root, WB.box_mesh(Vector3(1.5, 0.4, 2.2)),
				pos + Vector3(0, 0.55, 0), cm, yaw)
			body.name = "Cart"
			for side in [-1.0, 1.0]:
				var wheel := WB.mesh_node(body, WB.cyl_mesh(0.42, 0.12, 10),
					Vector3(side * 0.82, -0.2, 0.55), Textures.style("wood_charred"))
				wheel.rotation.z = PI * 0.5
			WB.static_body(root, Vector3(1.6, 1.0, 2.3),
				pos + Vector3(0, 0.5, 0), true, yaw, "wood")
		"tent":
			var tm := Textures.variant("canvas", seed_value, 2.0, 0.95)
			var tent := WB.mesh_node(root, WB.box_mesh(Vector3(2.2, 0.1, 2.6)),
				pos + Vector3(0, 0.9, 0), tm, yaw)
			tent.name = "Tent"
			for side2 in [-1.0, 1.0]:
				var flap := WB.mesh_node(tent, WB.box_mesh(Vector3(1.15, 0.1, 2.6)),
					Vector3(side2 * 0.55, -0.42, 0), tm)
				flap.rotation.z = side2 * 0.7
			WB.mesh_node(tent, WB.cyl_mesh(0.05, 1.7, 5), Vector3(0, 0.42, 1.25),
				Textures.style("camp_pole"), 0.0, false)
			WB.static_body(root, Vector3(2.2, 1.2, 2.6), pos + Vector3(0, 0.6, 0),
				true, 0.0, "wood")
		"rack":
			var rm := Textures.style("camp_pole")
			WB.static_body(root, Vector3(1.6, 2.0, 0.25),
				pos + Vector3(0, 1.0, 0), true, yaw, "metal")
			WB.mesh_node(root, WB.cyl_mesh(0.06, 1.9, 6), pos + Vector3(-0.6, 0.95, 0), rm)
			WB.mesh_node(root, WB.cyl_mesh(0.06, 1.9, 6), pos + Vector3(0.6, 0.95, 0), rm)
			WB.mesh_node(root, WB.box_mesh(Vector3(1.5, 0.08, 0.08)),
				pos + Vector3(0, 1.85, 0), rm, yaw)
			for i in 3:
				WB.mesh_node(root, WB.box_mesh(Vector3(0.3, 0.7, 0.05)),
					pos + Vector3(-0.4 + float(i) * 0.4, 1.4, 0),
					Textures.variant("canvas", seed_value + i, 2.0, 0.95))
		"debris":
			var dsc := Vector3(rng.randf_range(0.15, 0.45), rng.randf_range(0.06, 0.18),
				rng.randf_range(0.15, 0.45))
			_batch(WB.box_mesh(Vector3.ONE), Textures.style("stone_ash"),
				Transform3D(Basis(Vector3.UP, yaw).scaled(dsc), pos + Vector3(0, 0.06, 0)))
		"sack":
			var sk := WB.mesh_node(root, WB.sphere_mesh(0.26, 6, 4), pos + Vector3(0, 0.26, 0),
				Textures.variant("leather", seed_value, 2.0, 0.85), yaw, false)
			sk.name = "Sack"
			sk.scale = Vector3(0.9, 1.25, 0.9)
			WB.placement_box(root, Vector3(0.52, 0.68, 0.52), pos + Vector3(0, 0.28, 0), yaw)
		"bucket":
			var bk := WB.mesh_node(root, WB.cyl_mesh(0.2, 0.28, 8), pos + Vector3(0, 0.14, 0),
				Textures.style("metal_rust"), yaw, false)
			bk.name = "Bucket"
			WB.placement_box(root, Vector3(0.42, 0.32, 0.42), pos + Vector3(0, 0.16, 0), yaw)
		"sign":
			var sm := Textures.style("camp_planks_old")
			WB.static_body(root, Vector3(0.9, 1.6, 0.2),
				pos + Vector3(0, 0.8, 0), true, yaw, "wood")
			WB.mesh_node(root, WB.cyl_mesh(0.05, 1.4, 5), pos + Vector3(0, 0.7, 0), sm)
			WB.mesh_node(root, WB.box_mesh(Vector3(0.7, 0.34, 0.06)),
				pos + Vector3(0, 1.35, 0), sm, yaw)
		"post":
			_batch(WB.box_mesh(Vector3(0.16, 1.1, 0.16)), Textures.style("camp_fence"),
				Transform3D(Basis(Vector3.UP, yaw), pos + Vector3(0, 0.55, 0)))
			WB.placement_box(root, Vector3(0.24, 1.1, 0.24),
				pos + Vector3(0, 0.55, 0), yaw)
		"wall_chunk":
			var wc := WB.mesh_node(root, WB.box_mesh(Vector3(
				rng.randf_range(1.0, 2.4), rng.randf_range(0.5, 1.6),
				rng.randf_range(0.3, 0.5))), pos + Vector3(0, 0.4, 0),
				Textures.style("block_wall_moss"), yaw)
			wc.name = "WallChunk"
			WB.static_body(root, Vector3(1.6, 1.2, 0.5),
				pos + Vector3(0, 0.6, 0), true, yaw)

# ------------------------------------------------------------------ вода/лава/снег

## Пруд: полупрозрачная вода с отражённым небом, блик по солнцу и медленное
## «дыхание» UV. На мобиле без экранных отражений — это самый дешёвый способ
## получить читаемую воду (1 плоскость + 1 материал, ~2 draw call).
static func build_pond(parent: Node3D, pos: Vector3, radius: float = 5.0) -> Node3D:
	var root := Node3D.new()
	root.name = "Pond"
	root.position = pos
	parent.add_child(root)
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius * 0.96
	disc.height = 0.06
	disc.radial_segments = 20
	# Берега: тёмная земля по кромке, чтобы вода не «висела» в воздухе.
	var bank := MeshInstance3D.new()
	bank.mesh = disc
	bank.position = Vector3(0, 0.02, 0)
	bank.material_override = Textures.style("ground_waste", 0.5)
	root.add_child(bank)
	var water := MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = radius * 0.94
	wm.bottom_radius = radius * 0.94
	wm.height = 0.02
	wm.radial_segments = 20
	water.mesh = wm
	water.position = Vector3(0, 0.07, 0)
	var mat := Textures.style("pond_water")
	mat.rim_enabled = true
	mat.rim = 0.6
	mat.clearcoat_enabled = false
	water.material_override = mat
	water.name = "Water"
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(water)
	# Круглая низкая плита совпадает с уровнем воды: игрок может пересечь
	# мелкий пруд, но строительство за его видимую кромку не уходит.
	WB.static_cylinder_body(root, radius * 0.95, 0.08, Vector3(0, 0.04, 0))
	return root

## Разлив лавы: светящаяся поверхность + точечный свет, чтобы подсвечивала
## обломки вокруг. Урон/радиация — на стороне RadiationAnomaly.
static func build_lava(parent: Node3D, pos: Vector3, radius: float = 2.4) -> Node3D:
	var root := Node3D.new()
	root.name = "LavaPool"
	root.position = pos
	parent.add_child(root)
	var pool := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius * 0.9
	cyl.height = 0.04
	cyl.radial_segments = 14
	pool.mesh = cyl
	pool.position = Vector3(0, 0.03, 0)
	pool.material_override = Textures.style("lava_pool")
	pool.name = "Lava"
	root.add_child(pool)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 0.9, 0)
	light.light_color = Color(1.0, 0.48, 0.16)
	light.light_energy = 1.6
	light.omni_range = radius * 3.0
	root.add_child(light)
	return root

## Снежный участок: плоский диск со снежным тайлом (зимняя локация/погода).
static func build_snow_patch(parent: Node3D, pos: Vector3, radius: float = 7.0) -> Node3D:
	var root := Node3D.new()
	root.name = "SnowPatch"
	root.position = pos
	parent.add_child(root)
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius * 0.95
	cyl.height = 0.05
	cyl.radial_segments = 16
	mi.mesh = cyl
	mi.position = Vector3(0, 0.03, 0)
	mi.material_override = Textures.style("snow_ground")
	mi.name = "Snow"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return root
