extends RefCounted

## Крупные лендмарки локаций — то, что видно с первого кадра и по чему
## место узнаётся: скала с гигантскими вратами в склоне, мощёный двор с
## балюстрадой и фонарями, обзорная арка над ущельем, слоистые горы в дымке.
##
## Всё из примитивов и материалов библиотеки (core/Textures.gd), поэтому
## локация «стоит» ноль байт в репозитории. Геометрия по возможности
## батчится: склоны гор и балюстрада — MultiMesh, крупные объёмы — узлы.

const WB := preload("res://core/WorldBuilder.gd")
const Textures := preload("res://core/Textures.gd")

# ------------------------------------------------------------------ горы

## Слоистые горы по горизонту: 3 кольца конусов, каждое дальше и бледнее
## (дымка добирается туманом сцены). Один MultiMesh на слой = 3 draw call.
static func build_mountain_rings(parent: Node3D, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "Mountains"
	parent.add_child(root)
	var rings := [
		{"radius": 150.0, "count": 26, "height": [26.0, 46.0], "tint": Color(0.52, 0.55, 0.58)},
		{"radius": 220.0, "count": 22, "height": [38.0, 64.0], "tint": Color(0.60, 0.62, 0.68)},
		{"radius": 300.0, "count": 18, "height": [52.0, 84.0], "tint": Color(0.68, 0.70, 0.76)},
	]
	for ring in rings:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 1.0
		cone.height = 1.0
		cone.radial_segments = 7
		mm.mesh = cone
		mm.instance_count = int(ring["count"])
		var r: float = ring["radius"]
		for i in mm.instance_count:
			var ang := TAU * float(i) / float(mm.instance_count) + rng.randf_range(-0.06, 0.06)
			var rr: float = r * rng.randf_range(0.92, 1.12)
			var h: float = rng.randf_range(ring["height"][0], ring["height"][1])
			var wide: float = h * rng.randf_range(0.55, 0.95)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(wide, h, wide))
			mm.set_instance_transform(i, Transform3D(basis,
				Vector3(cos(ang) * rr, h * 0.5 - 6.0, sin(ang) * rr)))
		var node := MultiMeshInstance3D.new()
		node.name = "Ring"
		node.multimesh = mm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = ring["tint"]
		mat.roughness = 0.98
		mat.disable_receive_shadows = true
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(node)
	return root

# ------------------------------------------------------------------ врата

## Скала в склоне с гигантскими вратами: массивная каменная плита-стрела,
## бетонное обрамление, зубчатое колесо и вращающийся диск с эмблемой.
static func build_cliff_gate(parent: Node3D, pos: Vector3, scale_mul: float = 1.0) -> Node3D:
	var root := Node3D.new()
	root.name = "CliffGate"
	root.position = pos
	root.scale = Vector3.ONE * scale_mul
	parent.add_child(root)

	# Скала позади: несколько глыб, чтобы силуэт не был плоским.
	var rock_mat := Textures.style("block_wall")
	for i in 7:
		var w := 12.0 + float(i) * 3.0
		var h := 10.0 + float(i % 3) * 4.0
		var node := WB.mesh_node(root, WB.sphere_mesh(1.0, 7, 5),
			Vector3(-6.0 + float(i) * 2.4, h * 0.32 - 2.0, -7.0 - float(i % 2) * 1.5),
			rock_mat, float(i) * 0.7)
		node.scale = Vector3(w, h, 5.0)

	# Бетонная рама врат: две боковые «губы» и корпус.
	var frame_mat := Textures.style("ruin_floor")
	WB.mesh_node(root, WB.box_mesh(Vector3(11.0, 7.4, 1.4)), Vector3(0, 3.7, -1.6), frame_mat)
	for side in [-1.0, 1.0]:
		var fin := WB.mesh_node(root, WB.box_mesh(Vector3(4.4, 5.0, 1.0)),
			Vector3(side * 7.2, 3.2, -1.2), frame_mat)
		fin.rotation.z = side * 0.03
		# Три горизонтальные прорези в «губах» — характерный силуэт врат.
		for k in 3:
			WB.mesh_node(root, WB.box_mesh(Vector3(3.6, 0.55, 0.2)),
				Vector3(side * 7.2, 1.9 + float(k) * 1.15, -0.75),
				Textures.style("metal_plate"), 0.0, false)

	# Диск врат с зубчатым венцом.
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 3.1
	cyl.bottom_radius = 3.1
	cyl.height = 0.8
	cyl.radial_segments = 24
	disc.mesh = cyl
	disc.rotation.x = PI * 0.5
	disc.position = Vector3(0, 3.7, -0.7)
	disc.material_override = Textures.style("metal_snow")
	disc.name = "GateDisc"
	root.add_child(disc)
	# Зубцы венца.
	for k in 12:
		var ang := TAU * float(k) / 12.0
		var tooth := WB.mesh_node(root, WB.box_mesh(Vector3(0.75, 0.75, 0.5)),
			Vector3(cos(ang) * 3.35, 3.7 + sin(ang) * 3.35, -0.5),
			Textures.style("metal_rust"), 0.0, false)
		tooth.rotation.z = ang
	# Центральная эмблема: тёмный круг и латунное «ядро».
	var emblem := WB.mesh_node(root, WB.cyl_mesh(1.5, 0.16, 18), Vector3(0, 3.7, -0.2),
		Textures.style("metal_charred"), 0.0, false)
	emblem.rotation.x = PI * 0.5
	var core := WB.mesh_node(root, WB.cyl_mesh(1.05, 0.2, 18), Vector3(0, 3.7, -0.1),
		WB.mat(Color(0.72, 0.55, 0.22), 0.85, 0.35, Color(0.9, 0.7, 0.3), 0.35), 0.0, false)
	core.rotation.x = PI * 0.5
	core.name = "Emblem"
	# Фары над вратами.
	for side2 in [-1.0, 1.0]:
		WB.mesh_node(root, WB.box_mesh(Vector3(0.9, 0.22, 0.3)),
			Vector3(side2 * 2.6, 7.6, -1.2),
			WB.unshaded(Color(1.0, 0.92, 0.7)), 0.0, false)
	return root

# ------------------------------------------------------------------ двор

## Мощёный двор: плиточный пол, каменная балюстрада по краю, фонари на
## столбах и разметка. Подходит и для лагеря, и для площади у врат.
static func build_plaza(parent: Node3D, pos: Vector3, radius: float = 16.0,
		lights: int = 8) -> Node3D:
	var root := Node3D.new()
	root.name = "Plaza"
	root.position = pos
	parent.add_child(root)

	# Пол: широкий диск мощения (отдельный тайл, не путается с грунтом).
	var floor_mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 0.12
	cyl.radial_segments = 28
	floor_mi.mesh = cyl
	floor_mi.position = Vector3(0, 0.06, 0)
	floor_mi.material_override = Textures.style("plaza_paving")
	floor_mi.name = "Paving"
	root.add_child(floor_mi)
	WB.static_body(root, Vector3(radius * 1.9, 0.12, radius * 1.9), Vector3(0, 0.06, 0))

	# Балюстрада: балясины в MultiMesh (одна draw call), поручень — цилиндрами.
	var baluster := MultiMesh.new()
	baluster.transform_format = MultiMesh.TRANSFORM_3D
	baluster.mesh = WB.cyl_mesh(0.09, 0.72, 6)
	var count := 64
	baluster.instance_count = count
	var stone := Textures.style("stone_cold")
	for i in count:
		var ang := TAU * float(i) / float(count)
		var p := Vector3(cos(ang) * (radius - 0.6), 0.48, sin(ang) * (radius - 0.6))
		baluster.set_instance_transform(i, Transform3D(Basis(), p))
	var bal := MultiMeshInstance3D.new()
	bal.name = "Balusters"
	bal.multimesh = baluster
	bal.material_override = stone
	bal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bal)

	# Поручень: 28 сегментов, но материал общий -> батчинг по материалу.
	var seg := 28
	for i in seg:
		var ang0 := TAU * float(i) / float(seg)
		var p0 := Vector3(cos(ang0) * (radius - 0.6), 0.9, sin(ang0) * (radius - 0.6))
		var rail := WB.mesh_node(root, WB.box_mesh(Vector3(1.05, 0.12, 0.26)),
			p0, stone, -ang0 + PI * 0.5, false)
		rail.name = "Rail"

	# Фонари на столбах по кругу: столб + стекло + точечный свет.
	var lamp_mat := Textures.style("metal_rust")
	for i in lights:
		var ang := TAU * float(i) / float(lights) + 0.2
		var base := Vector3(cos(ang) * (radius - 1.9), 0.0, sin(ang) * (radius - 1.9))
		WB.mesh_node(root, WB.cyl_mesh(0.1, 3.0, 6), base + Vector3(0, 1.5, 0), lamp_mat)
		var head := WB.mesh_node(root, WB.sphere_mesh(0.26, 6, 4), base + Vector3(0, 3.1, 0),
			WB.unshaded(Color(1.0, 0.88, 0.62)), 0.0, false)
		head.name = "LampGlass"
		var light := OmniLight3D.new()
		light.position = base + Vector3(0, 3.15, 0)
		light.light_color = Color(1.0, 0.86, 0.6)
		light.light_energy = 1.35
		light.omni_range = 9.0
		light.shadow_enabled = false
		root.add_child(light)
	return root

# ------------------------------------------------------------------ арка

## Обзорная арка над обрывом: две опоры, ферма и щит с названием локации.
static func build_overlook_arch(parent: Node3D, pos: Vector3, yaw: float,
		title: String) -> Node3D:
	var root := Node3D.new()
	root.name = "OverlookArch"
	root.position = pos
	root.rotation.y = yaw
	parent.add_child(root)
	var metal := Textures.style("metal_rust")
	var stone := Textures.style("stone_cold")
	for side in [-1.0, 1.0]:
		WB.mesh_node(root, WB.box_mesh(Vector3(0.7, 4.6, 0.7)), Vector3(side * 3.4, 2.3, 0), stone)
		WB.static_body(root, Vector3(0.8, 4.6, 0.8), Vector3(side * 3.4, 2.3, 0))
	# Ферма: верхняя балка и раскосы.
	WB.mesh_node(root, WB.box_mesh(Vector3(7.8, 0.3, 0.3)), Vector3(0, 4.6, 0), metal)
	WB.mesh_node(root, WB.box_mesh(Vector3(7.8, 0.22, 0.22)), Vector3(0, 3.9, 0), metal)
	for k in 5:
		var x := -2.8 + float(k) * 1.4
		var brace := WB.mesh_node(root, WB.box_mesh(Vector3(0.16, 0.85, 0.16)),
			Vector3(x, 4.25, 0), metal, 0.0, false)
		brace.rotation.z = 0.55 if k % 2 == 0 else -0.55
	# Щит с названием.
	var shield := WB.mesh_node(root, WB.box_mesh(Vector3(4.6, 1.5, 0.18)),
		Vector3(0, 5.4, 0), Textures.style("metal_gate"))
	shield.name = "Shield"
	WB.label3d(root, title, Vector3(0, 5.45, 0.3), Color(0.98, 0.86, 0.35), 46)
	# Фонари на опорах.
	for side2 in [-1.0, 1.0]:
		WB.mesh_node(root, WB.sphere_mesh(0.18, 6, 4), Vector3(side2 * 3.4, 4.95, 0.35),
			WB.unshaded(Color(1.0, 0.9, 0.66)), 0.0, false)
	return root
