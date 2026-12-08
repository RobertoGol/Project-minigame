extends RefCounted

## Три композиции-локации, собранные из лендмарков (core/Landmarks.gd),
## декора (core/Scenery.gd) и растительности (core/WorldBuilder.gd).
##
## Идея: игрок издалека видит узнаваемый силуэт (врата в скале, арку над
## обрывом, рощу с фонарями), а вблизи — детали (балясины, зубцы, фонари).
## Стоимость кадра держится на батчинге: горы, балясины, кусты — MultiMesh.

const WB := preload("res://core/WorldBuilder.gd")
const LM := preload("res://core/Landmarks.gd")
const Scenery := preload("res://core/Scenery.gd")
const Textures := preload("res://core/Textures.gd")
const Signs := preload("res://core/Signs.gd")

## Осенняя роща: разноцветная листва (жёлтая, красная, рыжая) — три батча
## по цвету, но один материал-альфа; стволы — MultiMesh.
static func build_autumn_grove(parent: Node3D, rng: RandomNumberGenerator,
		center: Vector3, radius: float = 14.0, trees: int = 46) -> Node3D:
	var root := Node3D.new()
	root.name = "AutumnGrove"
	root.position = center
	parent.add_child(root)
	var trunks := MultiMesh.new()
	trunks.transform_format = MultiMesh.TRANSFORM_3D
	trunks.mesh = WB.cyl_mesh(0.14, 1.0, 6)
	trunks.instance_count = trees
	var crowns := MultiMesh.new()
	crowns.transform_format = MultiMesh.TRANSFORM_3D
	crowns.use_colors = true
	crowns.mesh = WB.sphere_mesh(1.0, 7, 5)
	crowns.instance_count = trees
	var autumn_colors := [Color(0.92, 0.66, 0.18), Color(0.78, 0.30, 0.14),
		Color(0.86, 0.52, 0.10), Color(0.70, 0.62, 0.20), Color(0.62, 0.34, 0.24)]
	for i in trees:
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(radius * 0.25, radius)
		var p := Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
		var h := rng.randf_range(2.4, 4.6)
		var trunk_xf := Transform3D(Basis().scaled(Vector3(1, h, 1)), p + Vector3(0, h * 0.5, 0))
		trunks.set_instance_transform(i, trunk_xf)
		var crown_r := rng.randf_range(0.9, 1.7)
		var crown_xf := Transform3D(
			Basis().scaled(Vector3(crown_r, crown_r * 0.82, crown_r)),
			p + Vector3(0, h + crown_r * 0.55, 0))
		crowns.set_instance_transform(i, crown_xf)
		crowns.set_instance_color(i, autumn_colors[rng.randi_range(0, autumn_colors.size() - 1)])
	var trunk_node := MultiMeshInstance3D.new()
	trunk_node.name = "Trunks"
	trunk_node.multimesh = trunks
	trunk_node.material_override = Textures.style("wood_charred")
	root.add_child(trunk_node)
	var crown_mat := StandardMaterial3D.new()
	crown_mat.albedo_color = Color.WHITE
	crown_mat.vertex_color_use_as_albedo = true
	crown_mat.roughness = 0.92
	crown_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	crown_mat.albedo_texture = Textures.texture("blockstone")
	crown_mat.uv1_scale = Vector3(3.0, 3.0, 3.0)
	var crown_node := MultiMeshInstance3D.new()
	crown_node.name = "Crowns"
	crown_node.multimesh = crowns
	crown_node.material_override = crown_mat
	crown_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(crown_node)
	return root

## Опавшая листва на земле: плоские пятна-«блины» в MultiMesh.
static func build_leaf_litter(parent: Node3D, rng: RandomNumberGenerator,
		center: Vector3, radius: float = 18.0, patches: int = 140) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var plane := CylinderMesh.new()
	plane.top_radius = 1.0
	plane.bottom_radius = 1.0
	plane.height = 0.02
	plane.radial_segments = 8
	mm.mesh = plane
	mm.instance_count = patches
	var colors := [Color(0.86, 0.58, 0.16), Color(0.72, 0.30, 0.12), Color(0.64, 0.44, 0.18)]
	for i in patches:
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(2.0, radius)
		var p := center + Vector3(cos(ang) * dist, 0.015, sin(ang) * dist)
		var s := rng.randf_range(0.7, 2.6)
		mm.set_instance_transform(i, Transform3D(
			Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, 1.0, s * rng.randf_range(0.6, 1.3))),
			p))
		mm.set_instance_color(i, colors[rng.randi_range(0, colors.size() - 1)])
	var node := MultiMeshInstance3D.new()
	node.name = "LeafLitter"
	node.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

# ------------------------------------------------------------------ локации

## «Врата»: площадь у подножия скалы, гигантские врата, балюстрада,
## фонари, осенняя роща по бокам. Центральная локация для скриншота.
static func build_gate_plaza(parent: Node3D, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "LocationGatePlaza"
	parent.add_child(root)
	LM.build_mountain_rings(root, rng)
	LM.build_plaza(root, Vector3(0, 0, 14), 15.0, 10)
	LM.build_cliff_gate(root, Vector3(0, 0, -2), 1.0)
	build_autumn_grove(root, rng, Vector3(-24, 0, 10), 12.0, 34)
	build_autumn_grove(root, rng, Vector3(24, 0, 12), 12.0, 30)
	build_leaf_litter(root, rng, Vector3(0, 0, 14), 20.0, 160)
	# Дорожка от площади к вратам: светлые плиты в два ряда.
	for i in 7:
		var z := 3.0 + float(i) * 1.6
		WB.mesh_node(root, WB.box_mesh(Vector3(0.5, 0.04, 1.4)), Vector3(-0.6, 0.14, z),
			WB.unshaded(Color(0.92, 0.9, 0.84)), 0.0, false)
		WB.mesh_node(root, WB.box_mesh(Vector3(0.5, 0.04, 1.4)), Vector3(0.6, 0.14, z),
			WB.unshaded(Color(0.92, 0.9, 0.84)), 0.0, false)
	return root

## «Обзор»: арка над обрывом, уходящие в дымку горы, фонари вдоль парапета.
static func build_overlook(parent: Node3D, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "LocationOverlook"
	parent.add_child(root)
	LM.build_mountain_rings(root, rng)
	LM.build_plaza(root, Vector3(0, 0, 0), 11.0, 8)
	LM.build_overlook_arch(root, Vector3(0, 0, -6), 0.0, "КРАЙ ЗЕМЛИ")
	build_autumn_grove(root, rng, Vector3(-17, 0, -4), 9.0, 26)
	build_leaf_litter(root, rng, Vector3(0, 0, 0), 16.0, 120)
	return root

## «Лагерь у пруда»: пруд, настил, кострище, роща — тихая домашняя база.
static func build_lakeside_camp(parent: Node3D, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "LocationLakesideCamp"
	parent.add_child(root)
	LM.build_mountain_rings(root, rng)
	Scenery.build_pond(root, Vector3(-10, 0, -6), 7.0)
	# Настил к воде.
	for i in 5:
		WB.mesh_node(root, WB.box_mesh(Vector3(0.6, 0.1, 1.2)),
			Vector3(-3.5 - float(i) * 1.2, 0.12, -2.0),
			Textures.style("hull_wood"), 0.0, false)
	build_autumn_grove(root, rng, Vector3(13, 0, 6), 11.0, 30)
	build_leaf_litter(root, rng, Vector3(4, 0, 4), 16.0, 110)
	LM.build_plaza(root, Vector3(6, 0, 2), 8.0, 5)
	return root


## «Парк»: въездные врата, парковка, дорога, осенняя роща по краям.
## Композиция для профиля park — вид на локацию с подъезда.
static func build_park_entrance(parent: Node3D, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "LocationParkEntrance"
	parent.add_child(root)
	LM.build_mountain_rings(root, rng)
	# Врата стоят поперёк дороги на z=6, парковка — сразу за ними.
	LM.build_park_gate(root, Vector3(0, 0, 6), 0.0)
	LM.build_parking_lot(root, Vector3(-2, 0, 24), 6, 3)
	# Дорога от врат к парковке: полосы и обочины.
	for i in 10:
		var z := 10.0 + float(i) * 1.5
		WB.mesh_node(root, WB.box_mesh(Vector3(0.35, 0.04, 0.9)), Vector3(0, 0.12, z),
			WB.unshaded(Color(0.90, 0.88, 0.80)), 0.0, false)
	# Подъездная дорога от врат к парковке и дальше к горизонту.
	WB.mesh_node(root, WB.box_mesh(Vector3(9.0, 0.06, 26.0)), Vector3(0, 0.08, 20.0),
		Textures.style("ground_waste", 3.0), 0.0, false)
	WB.mesh_node(root, WB.box_mesh(Vector3(7.0, 0.05, 22.0)), Vector3(0, 0.07, -8.0),
		Textures.style("ground_waste", 3.0), 0.0, false)
	# Обочины: редкие столбики и кучи гравия.
	for i in 6:
		var side := -1.0 if i % 2 == 0 else 1.0
		WB.mesh_node(root, WB.cyl_mesh(0.07, 0.9, 5),
			Vector3(side * 4.6, 0.45, -2.0 + float(i) * 4.0),
			WB.unshaded(Color(0.80, 0.77, 0.66)), 0.0, false)
	build_autumn_grove(root, rng, Vector3(19, 0, 20), 10.0, 26)
	build_autumn_grove(root, rng, Vector3(-21, 0, 22), 10.0, 24)
	build_leaf_litter(root, rng, Vector3(0, 0, 16), 20.0, 160)
	return root

## Развилка у старой трассы: высокая рекламная вышка-указатель (доминанта,
## видна за 60 м), стрелочные указатели к соседним местам, рекламный щит,
## касса-киоск, телефонная линия с проводами и гирлянда лампочек.
## Главное — «дорога живёт»: силуэт читается издалека, а вблизи видно
## потёртую краску, провода и ржавые рамы.
static func build_roadside_stop(parent: Node3D, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "LocationRoadsideStop"
	parent.add_child(root)
	LM.build_mountain_rings(root, rng)

	# 1) Асфальт трассы с разметкой: две полосы, осевая и обочины.
	var road_len := 76.0
	WB.mesh_node(root, WB.box_mesh(Vector3(9.0, 0.06, road_len)), Vector3(0, 0.05, 0),
		Textures.style("ground_waste", 3.0), 0.0, false)
	for i in 26:
		WB.mesh_node(root, WB.box_mesh(Vector3(0.34, 0.04, 1.4)),
			Vector3(0, 0.12, -road_len * 0.5 + 1.6 + float(i) * 2.9),
			WB.unshaded(Color(0.86, 0.82, 0.62)), 0.0, false)
	for side in [-1.0, 1.0]:
		WB.mesh_node(root, WB.box_mesh(Vector3(0.18, 0.04, road_len)),
			Vector3(side * 4.3, 0.11, 0), WB.unshaded(Color(0.80, 0.78, 0.66)),
			0.0, false)

	# 2) Доминанта: высокая вышка-указатель справа от дороги.
	Signs.build_billboard_tower(root, Vector3(9.5, 0, -2), deg_to_rad(-20.0),
		"КАМЕНЬ МИРА", "ПАРК · РУИНЫ · ЛАГЕРЬ", [
			{"text": "ПАРК", "dir": -1, "paint": "yellow"},
			{"text": "ТОРГОВЫЕ РЯДЫ", "dir": 1, "paint": "white"},
			{"text": "ПРИЮТ ПУТНИКА", "dir": 0, "paint": "green"},
		], 1.25)

	# 3) Стрелочный указатель у развилки, слева, лицом к водителю.
	Signs.build_arrow_sign(root, Vector3(-8.5, 0, -6), deg_to_rad(14.0), [
		{"text": "КАМЕНЬ МИРА", "dir": 1, "paint": "green"},
		{"text": "СУТОН · ВОКЗАЛ", "dir": -1, "paint": "blue"},
		{"text": "ВЫШКА · 2 МИЛИ", "dir": 0, "paint": "yellow"},
	])
	# Ещё один — у съезда на грунтовку.
	Signs.build_arrow_sign(root, Vector3(9.0, 0, -13), deg_to_rad(-32.0), [
		{"text": "ФЕРМА МАРЛО", "dir": 1, "paint": "white"},
		{"text": "БРОД", "dir": 1, "paint": "blue"},
	])

	# 4) Рекламный щит на двух столбах за дорогой.
	Signs.build_board_sign(root, Vector3(-14.0, 0, 10), deg_to_rad(28.0),
		"ПОСМОТРИ ВЫШЕ", ["работает «Камень мира»", "новые фракции у ворот"],
		"white")
	Signs.build_board_sign(root, Vector3(16.0, 0, 18), deg_to_rad(-18.0),
		"ТЕПЛО У ОГНЯ", ["чай и ночлег у «Приюта»", "проводник до парка"], "red")

	# 5) Киоск-касса и гирлянда: место обжитое, людей нет, но вещи их.
	var kiosk := Signs.build_kiosk(root, Vector3(-15.0, 0, -1.0), deg_to_rad(72.0),
		"БИЛЕТЫ")
	Signs.build_string_lights(root, kiosk.position + Vector3(-1.2, 2.4, 0.9),
		Vector3(-10.0, 2.2, -1.4), 12)

	# 6) Телефонная линия вдоль дороги — силуэт «жилой» трассы.
	Signs.build_utility_line(root, Vector3(-7.0, 0, -34.0), Vector3(-7.5, 0, 22.0), 5)
	Signs.build_utility_line(root, Vector3(-7.5, 0, 22.0), Vector3(10.0, 0, 34.0), 3)

	# 7) Бетонные барьеры, покрышки и бочки: дорожная «грязь» и укрытия.
	for i in 5:
		var bx := -5.2 + float(i) * 1.9
		WB.mesh_node(root, WB.box_mesh(Vector3(1.8, 0.8, 0.55)),
			Vector3(bx, 0.4, 21.0), Textures.style("ruin_floor_dirty"))
		WB.static_body(root, Vector3(1.8, 0.8, 0.55), Vector3(bx, 0.4, 21.0))
	for i in 7:
		var tire := WB.mesh_node(root, WB.cyl_mesh(0.36, 0.24, 12),
			Vector3(rng.randf_range(-8.0, 8.0), 0.12, rng.randf_range(-20.0, 18.0)),
			Textures.style("metal_charred"))
		tire.rotation.x = PI * 0.5 if i % 2 == 0 else 0.0
	for i in 4:
		WB.mesh_node(root, WB.cyl_mesh(0.32, 0.9, 8),
			Vector3(rng.randf_range(-12.0, 12.0), 0.45, rng.randf_range(-8.0, 20.0)),
			Textures.style("metal_rust"))

	# 8) Осенняя роща по обочинам и листва на асфальте.
	build_autumn_grove(root, rng, Vector3(-22.0, 0, 14.0), 9.0, 22)
	build_autumn_grove(root, rng, Vector3(20.0, 0, -18.0), 8.0, 18)
	build_leaf_litter(root, rng, Vector3(0, 0, 0), 24.0, 130)
	return root
