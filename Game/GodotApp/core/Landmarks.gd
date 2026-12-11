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
		# Многослойная скала — физическая граница, не декорация, сквозь которую
		# можно пройти. Коробка немного ужата относительно сферического меша.
		WB.static_body(root, Vector3(w * 1.7, h * 1.5, 8.0),
			Vector3(-6.0 + float(i) * 2.4, h * 0.32 - 2.0, -7.0 - float(i % 2) * 1.5))

	# Сохраняем исходный сплошной бетонный фасад: портал — декорация в скале,
	# а не проход в соседнюю локацию. Физическая форма точно совпадает с мешем.
	var frame_mat := Textures.style("ruin_floor")
	WB.mesh_node(root, WB.box_mesh(Vector3(11.0, 7.4, 1.4)), Vector3(0, 3.7, -1.6), frame_mat)
	var frame_body := WB.static_body(root, Vector3(11.0, 7.4, 1.4), Vector3(0, 3.7, -1.6))
	frame_body.name = "GateFrameCollision"
	for side in [-1.0, 1.0]:
		var fin := WB.mesh_node(root, WB.box_mesh(Vector3(4.4, 5.0, 1.0)),
			Vector3(side * 7.2, 3.2, -1.2), frame_mat)
		fin.rotation.z = side * 0.03
		WB.static_body(root, Vector3(4.4, 5.0, 1.0), Vector3(side * 7.2, 3.2, -1.2))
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
	WB.static_cylinder_body(root, radius, 0.12, Vector3(0, 0.06, 0), false)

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
		var rail_yaw := -ang0 + PI * 0.5
		var rail := WB.mesh_node(root, WB.box_mesh(Vector3(1.05, 0.12, 0.26)),
			p0, stone, rail_yaw, false)
		rail.name = "Rail"
		WB.static_body(root, Vector3(1.05, 0.12, 0.26), p0, true, rail_yaw)

	# Фонари на столбах по кругу: столб + стекло + точечный свет.
	var lamp_mat := Textures.style("metal_rust")
	for i in lights:
		var ang := TAU * float(i) / float(lights) + 0.2
		var base := Vector3(cos(ang) * (radius - 1.9), 0.0, sin(ang) * (radius - 1.9))
		WB.mesh_node(root, WB.cyl_mesh(0.1, 3.0, 6), base + Vector3(0, 1.5, 0), lamp_mat)
		WB.static_body(root, Vector3(0.3, 3.0, 0.3), base + Vector3(0, 1.5, 0),
			true, 0.0, "metal")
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

# ------------------------------------------------------------------ парк-вход

## Въездные врата парка: две бетонные опоры, красная двойная арка и огромная
## открытая надпись «PARK» над ней (как на вывеске парка развлечений), синяя
## табличка на арке, КПП с окошком, будка билетёра, шлагбаумы, разметка.
## Крупные буквы собраны из объёмных сегментов — читаются силуэтом издалека.
static func build_park_gate(parent: Node3D, pos: Vector3, yaw: float = 0.0) -> Node3D:
	var root := Node3D.new()
	root.name = "ParkGate"
	root.position = pos
	root.rotation.y = yaw
	parent.add_child(root)
	var concrete := Textures.style("ruin_floor_dirty")
	var red := Textures.style("metal_rust")
	var white := Textures.style("metal_snow")
	var blue := Textures.style("tent_blue")
	var letter_mat := WB.unshaded(Color(0.93, 0.86, 0.55))
	var letter_side := Textures.material("metal", 2.0, Color(0.62, 0.28, 0.18), 0.7)

	# Опоры: тяжёлые бетонные тумбы с карнизом и красной полосой.
	for side in [-1.0, 1.0]:
		WB.mesh_node(root, WB.box_mesh(Vector3(2.1, 7.6, 2.1)),
			Vector3(side * 6.4, 3.8, 0), concrete)
		WB.mesh_node(root, WB.box_mesh(Vector3(2.6, 0.3, 2.6)),
			Vector3(side * 6.4, 7.6, 0), concrete)
		WB.mesh_node(root, WB.box_mesh(Vector3(2.18, 0.55, 2.18)),
			Vector3(side * 6.4, 1.6, 0), red)
		WB.static_body(root, Vector3(2.1, 7.6, 2.1), Vector3(side * 6.4, 3.8, 0))

	# Двойная красная арка (две параллельные дуги) — узнаваемый силуэт.
	for depth in [-0.55, 0.55]:
		for ring in [6.9, 5.9]:
			var seg := 11
			for i in seg:
				var t := (float(i) + 0.5) / float(seg)
				var ang := PI * t
				var p := Vector3(-cos(ang) * ring, 7.4 + sin(ang) * 1.9, depth)
				var beam := WB.mesh_node(root, WB.box_mesh(Vector3(1.15, 0.42, 0.42)),
					p, red)
				beam.rotation.z = -ang + PI * 0.5
		for side in [-1.0, 1.0]:
			WB.mesh_node(root, WB.box_mesh(Vector3(0.4, 1.4, 0.4)),
				Vector3(side * 6.9, 6.8, depth), red)

	# Синяя табличка с названием по низу арки.
	var plate := WB.mesh_node(root, WB.box_mesh(Vector3(7.4, 1.05, 0.22)),
		Vector3(0, 6.1, 0.72), blue)
	plate.name = "ParkPlate"
	WB.mesh_node(root, WB.box_mesh(Vector3(7.7, 0.12, 0.1)),
		Vector3(0, 6.66, 0.74), white, 0.0, false)
	WB.mesh_node(root, WB.box_mesh(Vector3(7.7, 0.12, 0.1)),
		Vector3(0, 5.54, 0.74), white, 0.0, false)
	WB.label3d(root, "PIONEER PARK", Vector3(0, 6.1, 0.9), Color(0.95, 0.94, 0.86), 34)

	# Огромная открытая надпись над аркой из объёмных брусков.
	# Буквы крупные и стоят на каркасе, чтобы читались с дороги.
	_open_letters(root, "PARK", Vector3(0, 10.6, 0), 2.3, letter_mat, letter_side)
	# Декоративные «лучи» за буквами — как на старых парковых вывесках.
	for side in [-1.0, 1.0]:
		for i in 3:
			var ray := WB.mesh_node(root, WB.box_mesh(Vector3(1.9, 0.14, 0.14)),
				Vector3(side * (3.4 + float(i) * 0.55), 11.6 + float(i) * 0.75, -0.1),
				letter_side, 0.0, false)
			ray.rotation.z = side * (0.42 + float(i) * 0.16)
	WB.static_body(root, Vector3(13.8, 1.6, 0.6), Vector3(0, 10.2, 0))

	# КПП у левой опоры: павильон с окошком, козырьком и лампой.
	var booth := Node3D.new()
	booth.name = "Booth"
	booth.position = Vector3(-10.4, 0, 1.6)
	root.add_child(booth)
	WB.mesh_node(booth, WB.box_mesh(Vector3(2.9, 3.1, 2.6)), Vector3(0, 1.55, 0), concrete)
	WB.mesh_node(booth, WB.box_mesh(Vector3(1.7, 1.0, 0.12)), Vector3(0, 2.0, 1.32),
		WB.unshaded(Color(0.40, 0.58, 0.64)))
	WB.mesh_node(booth, WB.box_mesh(Vector3(3.5, 0.18, 3.2)), Vector3(0, 3.2, 0), red)
	WB.mesh_node(booth, WB.box_mesh(Vector3(0.9, 0.14, 0.5)), Vector3(0, 3.34, 1.5),
		white, 0.0, false)
	WB.static_body(booth, Vector3(2.9, 3.1, 2.6), Vector3(0, 1.55, 0))
	WB.mesh_node(booth, WB.sphere_mesh(0.15, 6, 4), Vector3(0, 3.42, 1.55),
		WB.unshaded(Color(1.0, 0.9, 0.6)), 0.0, false)

	# Билетная стойка и турникет справа.
	var ticket_pos := Vector3(10.2, 0.58, 1.6)
	WB.mesh_node(root, WB.cyl_mesh(0.95, 1.15, 10), ticket_pos, white)
	WB.static_cylinder_body(root, 0.95, 1.15, ticket_pos, true, "metal")
	WB.mesh_node(root, WB.cyl_mesh(0.55, 0.1, 10), Vector3(10.2, 1.2, 1.6), red)
	for i in 3:
		var turnstile_pos := Vector3(8.9 + float(i) * 0.55, 0.62, -1.8)
		WB.mesh_node(root, WB.cyl_mesh(0.07, 1.25, 6), turnstile_pos, red)
		WB.static_body(root, Vector3(0.14, 1.25, 0.14), turnstile_pos,
			true, 0.0, "metal")

	# Разметка въезда и два шлагбаума (один опущен, второй поднят).
	for i in 9:
		WB.mesh_node(root, WB.box_mesh(Vector3(4.2, 0.04, 0.35)),
			Vector3(0, 0.135, 4.0 + float(i) * 1.15), WB.unshaded(Color(0.90, 0.88, 0.80)),
			0.0, false)
	_barrier(root, Vector3(-3.6, 0, 3.4), -0.16)
	_barrier(root, Vector3(3.6, 0, 3.4), 1.48)

	# Бетонная стена-ограждение по краям, как у настоящего парка.
	for side in [-1.0, 1.0]:
		for i in 4:
			var wall_pos := Vector3(side * (13.5 + float(i) * 3.7), 1.2, -6.0)
			WB.mesh_node(root, WB.box_mesh(Vector3(3.6, 2.4, 0.5)), wall_pos, concrete)
			WB.static_body(root, Vector3(3.6, 2.4, 0.5), wall_pos)
	return root

## Шлагбаум: тумба и стрела в бело-красную полоску.
static func _barrier(parent: Node3D, pos: Vector3, angle: float) -> void:
	var post := Node3D.new()
	post.position = pos
	parent.add_child(post)
	WB.mesh_node(post, WB.cyl_mesh(0.24, 1.2, 8), Vector3(0, 0.6, 0),
		Textures.style("metal_snow"))
	WB.static_cylinder_body(post, 0.24, 1.2, Vector3(0, 0.6, 0), true, "metal")
	var arm := WB.mesh_node(post, WB.box_mesh(Vector3(6.6, 0.16, 0.16)),
		Vector3(0, 1.06, 0), WB.unshaded(Color(0.95, 0.95, 0.92)))
	for i in 5:
		WB.mesh_node(arm, WB.box_mesh(Vector3(0.52, 0.18, 0.18)),
			Vector3(-2.7 + float(i) * 1.35, 0, 0), WB.unshaded(Color(0.80, 0.19, 0.15)),
			0.0, false)
	arm.rotation.z = angle
	var arm_body := WB.static_body(post, Vector3(6.6, 0.2, 0.2),
		Vector3(0, 1.06, 0), true, 0.0, "metal")
	arm_body.rotation.z = angle

## Открытая объёмная надпись: каждая буква собрана из брусков (P, A, R, K).
## Никаких шрифтов — только геометрия, поэтому силуэт читается на телефоне.
static func _open_letters(parent: Node3D, text: String, origin: Vector3,
		scale_mul: float, face: Material, side_mat: Material) -> void:
	var s := scale_mul
	var bar := 0.19 * s
	var half_h := 0.62 * s
	var advance := 1.36 * s
	for i in text.length():
		var ch := text[i]
		var ox := origin.x + (float(i) - float(text.length() - 1) * 0.5) * advance
		var strokes: Array = []
		match ch:
			"P":
				strokes = [
					[Vector2(0, -half_h), Vector2(0, half_h)],
					[Vector2(0, half_h), Vector2(0.42 * s, half_h)],
					[Vector2(0.42 * s, half_h), Vector2(0.42 * s, 0.12 * s)],
					[Vector2(0.42 * s, 0.12 * s), Vector2(0, 0.12 * s)],
				]
			"A":
				strokes = [
					[Vector2(0, -half_h), Vector2(0.34 * s, half_h)],
					[Vector2(0.34 * s, half_h), Vector2(0.68 * s, -half_h)],
					[Vector2(0.13 * s, -0.12 * s), Vector2(0.55 * s, -0.12 * s)],
				]
			"R":
				strokes = [
					[Vector2(0, -half_h), Vector2(0, half_h)],
					[Vector2(0, half_h), Vector2(0.42 * s, half_h)],
					[Vector2(0.42 * s, half_h), Vector2(0.42 * s, 0.14 * s)],
					[Vector2(0.42 * s, 0.14 * s), Vector2(0, 0.14 * s)],
					[Vector2(0, 0.14 * s), Vector2(0.5 * s, -half_h)],
				]
			"K":
				strokes = [
					[Vector2(0, -half_h), Vector2(0, half_h)],
					[Vector2(0, 0.0), Vector2(0.46 * s, half_h)],
					[Vector2(0, 0.0), Vector2(0.46 * s, -half_h)],
				]
			_:
				strokes = []
		for st in strokes:
			var a: Vector2 = st[0]
			var b: Vector2 = st[1]
			var mid := (a + b) * 0.5
			var d := b - a
			if d.length() < 0.01:
				continue
			var seg_mesh := WB.mesh_node(parent,
				WB.box_mesh(Vector3(d.length(), bar, bar * 1.5)),
				origin + Vector3(ox + mid.x, mid.y, 0), face)
			seg_mesh.rotation.z = atan2(d.y, d.x)
			# Тёмный торец под буквой — читаемость на светлом небе.
			var back := WB.mesh_node(parent,
				WB.box_mesh(Vector3(d.length(), bar * 1.15, 0.08)),
				origin + Vector3(ox + mid.x, mid.y, -0.2), side_mat, 0.0, false)
			back.rotation.z = atan2(d.y, d.x)
	# Каркас под надписью: нижняя обвязка, две ножки-стойки и раскосы.
	var deck_y := origin.y - half_h - 0.3 * s
	var deck_w := 4.4 * s
	WB.mesh_node(parent, WB.box_mesh(Vector3(deck_w, 0.22 * s, 0.22)),
		Vector3(origin.x, deck_y, -0.05), side_mat, 0.0, false)
	# Ножки каркаса опускаются до верха арки, а не сквозь табличку.
	for side in [-1.0, 1.0]:
		var leg_h := 1.5
		WB.mesh_node(parent, WB.box_mesh(Vector3(0.2, leg_h, 0.2)),
			Vector3(origin.x + side * deck_w * 0.42, deck_y - leg_h * 0.5, -0.05),
			side_mat, 0.0, false)
	for i in 4:
		var bx := origin.x - deck_w * 0.33 + float(i) * deck_w * 0.22
		var brace := WB.mesh_node(parent, WB.box_mesh(Vector3(0.14, 1.1 * s, 0.14)),
			Vector3(bx, deck_y - 0.55 * s, -0.05), side_mat, 0.0, false)
		brace.rotation.z = 0.34 if i % 2 == 0 else -0.34

## Парковка: асфальт, разметка мест, фонари, брошенные машины и ограждение.
static func build_parking_lot(parent: Node3D, pos: Vector3, cols: int = 6,
		rows: int = 3) -> Node3D:
	var root := Node3D.new()
	root.name = "ParkingLot"
	root.position = pos
	parent.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31337
	var w := float(cols) * 3.0
	var d := float(rows) * 5.6
	# Асфальт одним мешем.
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(w + 2.0, d + 2.0)
	mi.mesh = plane
	mi.material_override = Textures.style("ground_waste", 2.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Asphalt"
	root.add_child(mi)
	WB.static_body(root, Vector3(w + 2.0, 0.1, d + 2.0), Vector3(0, -0.05, 0), false)
	# Разметка: линии между местами (MultiMesh, одна draw call).
	var lines := MultiMesh.new()
	lines.transform_format = MultiMesh.TRANSFORM_3D
	lines.mesh = WB.box_mesh(Vector3(0.12, 0.03, 4.4))
	lines.instance_count = (cols + 1) * rows
	var idx := 0
	for row in rows:
		for c in cols + 1:
			var x := -w * 0.5 + float(c) * 3.0
			var z := -d * 0.5 + float(row) * 5.6 + 2.8
			lines.set_instance_transform(idx, Transform3D(Basis(), Vector3(x, 0.02, z)))
			idx += 1
	var line_node := MultiMeshInstance3D.new()
	line_node.name = "Markings"
	line_node.multimesh = lines
	line_node.material_override = WB.unshaded(Color(0.86, 0.85, 0.78))
	line_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(line_node)
	# Фонари по краю.
	for i in 4:
		var lx := -w * 0.5 + float(i) * (w / 3.0)
		WB.mesh_node(root, WB.cyl_mesh(0.1, 4.2, 6), Vector3(lx, 2.1, d * 0.5 + 1.0),
			Textures.style("metal_rust"))
		WB.mesh_node(root, WB.box_mesh(Vector3(0.7, 0.18, 0.4)), Vector3(lx, 4.2, d * 0.5 + 1.0),
			WB.unshaded(Color(1.0, 0.9, 0.66)), 0.0, false)
	# Брошенные машины: 2-3 кузова из примитивов.
	for i in 3:
		var cx := -w * 0.5 + rng.randf_range(2.0, w - 2.0)
		var cz := -d * 0.5 + rng.randf_range(2.0, d - 2.0)
		var car := Node3D.new()
		car.position = Vector3(cx, 0, cz)
		car.rotation.y = rng.randf_range(-0.5, 0.5) + (PI * 0.5 if i % 2 == 0 else 0.0)
		root.add_child(car)
		var body_col: Color = [Color(0.55, 0.30, 0.24), Color(0.30, 0.38, 0.42),
			Color(0.44, 0.44, 0.38)][i]
		WB.mesh_node(car, WB.box_mesh(Vector3(1.9, 0.7, 4.2)), Vector3(0, 0.6, 0),
			Textures.material("metal", 2.0, body_col, 0.6))
		WB.mesh_node(car, WB.box_mesh(Vector3(1.7, 0.6, 2.0)), Vector3(0, 1.2, -0.2),
			Textures.material("metal", 1.5, body_col.lightened(0.1), 0.5))
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var wheel := WB.mesh_node(car, WB.cyl_mesh(0.42, 0.3, 10),
					Vector3(sx * 0.95, 0.42, sz * 1.45), Textures.style("metal_charred"))
				wheel.rotation.z = PI * 0.5
	# Павильон-навес у дальнего края: бетонная крыша на столбах и вывеска.
	var shelter := Node3D.new()
	shelter.name = "Shelter"
	shelter.position = Vector3(0, 0, -d * 0.5 - 4.2)
	root.add_child(shelter)
	WB.mesh_node(shelter, WB.box_mesh(Vector3(9.0, 0.3, 3.4)), Vector3(0, 3.0, 0),
		Textures.style("ruin_floor_dirty"))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			WB.mesh_node(shelter, WB.box_mesh(Vector3(0.3, 3.0, 0.3)),
				Vector3(sx * 4.2, 1.5, sz * 1.4), Textures.style("metal_rust"))
	WB.mesh_node(shelter, WB.box_mesh(Vector3(3.2, 0.9, 0.12)),
		Vector3(0, 3.8, 1.2), Textures.style("tent_blue"))
	WB.label3d(shelter, "ВХОД В ПАРК", Vector3(0, 3.8, 1.4), Color(0.95, 0.94, 0.86), 28)
	# Мусор у машин: бочки и покрышки (дешёвые примитивы, много характера).
	for i in 4:
		var px := rng.randf_range(-w * 0.5, w * 0.5)
		var pz := rng.randf_range(-d * 0.5, d * 0.5)
		if i % 2 == 0:
			WB.mesh_node(root, WB.cyl_mesh(0.32, 0.9, 8), Vector3(px, 0.45, pz),
				Textures.style("metal_rust"))
		else:
			var tire := WB.mesh_node(root, WB.cyl_mesh(0.36, 0.22, 12),
				Vector3(px, 0.2, pz), Textures.style("metal_charred"))
			tire.rotation.z = PI * 0.5
	# Остановка/столбики вдоль дороги к парковке.
	for i in 6:
		WB.mesh_node(root, WB.cyl_mesh(0.06, 0.85, 5),
			Vector3(-w * 0.5 - 1.6, 0.42, -d * 0.5 + float(i) * (d / 5.0)),
			WB.unshaded(Color(0.78, 0.74, 0.62)), 0.0, false)
	return root
