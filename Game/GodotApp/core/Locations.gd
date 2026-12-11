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
		var blocker_size := Vector3(crown_r * 2.4, h + crown_r * 1.5, crown_r * 2.4)
		WB.placement_box(root, blocker_size, p + Vector3(0, blocker_size.y * 0.5, 0))
		# У батченного ствола нет собственной коллизии: отдельный узкий
		# физический бокс, не дублирующий строительный запрет кроны.
		WB.static_body(root, Vector3(0.28, h, 0.28), p + Vector3(0, h * 0.5, 0),
			false, 0.0, "wood")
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
	WB.placement_box(root, Vector3(9.0, 0.12, 26.0), Vector3(0, 0.08, 20.0))
	WB.mesh_node(root, WB.box_mesh(Vector3(7.0, 0.05, 22.0)), Vector3(0, 0.07, -8.0),
		Textures.style("ground_waste", 3.0), 0.0, false)
	WB.placement_box(root, Vector3(7.0, 0.12, 22.0), Vector3(0, 0.07, -8.0))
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
	WB.placement_box(root, Vector3(9.0, 0.12, road_len), Vector3(0, 0.05, 0))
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

## Стартовая зона в духе Fallout 76: выход из убежища в лесах Appalachia,
## временный лагерь наблюдателя, мост через ручей и поселение Responders.
## Геометрия проекта оригинальная и собирается из дешёвых примитивов,
## чтобы позднее заменить материалы/меши без перестройки логики мира.
static func build_vault76_start(parent: Node3D, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "LocationVault76ForestStart"
	parent.add_child(root)
	LM.build_mountain_rings(root, rng)

	# Северный склон и бронедверь — игрок выходит из убежища на лесную тропу.
	var cliff := WB.mesh_node(root, WB.sphere_mesh(1.0, 10, 6), Vector3(0, 5.0, -40.0),
		Textures.style("block_wall", 3.0))
	cliff.scale = Vector3(17.0, 8.0, 7.0)
	cliff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Скала и облицовка — закрытая физическая граница убежища: игрок не должен
	# проходить сквозь огромный меш и дверь только потому, что это декорация.
	var cliff_body := WB.static_body(root, Vector3(30.0, 13.0, 12.0),
		Vector3(0.0, 5.0, -40.0))
	cliff_body.name = "VaultCliffCollision"
	WB.mesh_node(root, WB.box_mesh(Vector3(13.0, 9.0, 1.2)), Vector3(0, 4.5, -33.0),
		Textures.style("ruin_floor"))
	var door_body := WB.static_body(root, Vector3(13.0, 9.0, 1.2),
		Vector3(0.0, 4.5, -33.0), true, 0.0, "metal")
	door_body.name = "VaultDoorCollision"
	var vault_ring := WB.mesh_node(root, WB.cyl_mesh(3.7, 0.7, 32), Vector3(0, 4.5, -32.0),
		WB.mat(Color(0.26, 0.32, 0.35), 0.75, 0.45))
	vault_ring.rotation.x = PI * 0.5
	var vault_door := WB.mesh_node(root, WB.cyl_mesh(3.15, 0.75, 32), Vector3(0, 4.5, -31.45),
		WB.mat(Color(0.12, 0.28, 0.34), 0.72, 0.3))
	vault_door.rotation.x = PI * 0.5
	var door_hub := WB.mesh_node(root, WB.cyl_mesh(0.54, 0.82, 16), Vector3(0, 4.5, -30.95),
		WB.mat(Color(0.74, 0.64, 0.37), 0.7, 0.15))
	door_hub.rotation.x = PI * 0.5
	for i in 8:
		var angle := TAU * float(i) / 8.0
		var spoke := WB.mesh_node(root, WB.box_mesh(Vector3(0.10, 2.6, 0.10)),
			Vector3(cos(angle) * 1.72, 4.5 + sin(angle) * 1.72, -30.96),
			WB.mat(Color(0.72, 0.67, 0.52), 0.55))
		spoke.rotation.z = angle
	WB.label3d(root, "76", Vector3(0, 8.0, -31.0), Color(0.9, 0.82, 0.55), 68)
	WB.label3d(root, "THE FOREST · APPALACHIA", Vector3(0, 10.2, -33.0), Color(0.8, 0.86, 0.77), 24)
	for side in [-1.0, 1.0]:
		WB.mesh_node(root, WB.box_mesh(Vector3(0.75, 0.5, 0.75)),
			Vector3(side * 7.5, 0.25, -30.0), Textures.style("ruin_floor"))
		var post := WB.mesh_node(root, WB.box_mesh(Vector3(0.12, 4.5, 0.12)),
			Vector3(side * 6.0, 2.25, -30.5), Textures.style("metal_rust"))
		post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Старая грунтовая дорога от убежища к первому лагерю и Flatwoods.
	WB.mesh_node(root, WB.box_mesh(Vector3(7.2, 0.08, 72.0)), Vector3(0, 0.06, 5.0),
		Textures.style("ground_waste", 3.0), 0.0, false)
	for side in [-1.0, 1.0]:
		for i in 8:
			var z := -24.0 + float(i) * 8.0
			var stone := WB.mesh_node(root, WB.sphere_mesh(0.28, 5, 3),
				Vector3(side * rng.randf_range(4.3, 7.0), 0.16, z + rng.randf_range(-2.0, 2.0)),
				Textures.style("block_wall"))
			stone.scale = Vector3(rng.randf_range(1.1, 2.2), 0.55, rng.randf_range(1.2, 2.5))
			stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Лесная тропа: редкие хвойные и лиственные деревья, открытая ось обзора.
	build_autumn_grove(root, rng, Vector3(-22, 0, 3), 12.0, 20)
	build_autumn_grove(root, rng, Vector3(23, 0, 4), 12.0, 18)
	build_leaf_litter(root, rng, Vector3(0, 0, 6), 25.0, 120)

	# Полевой лагерь наблюдателя у тропы — карта, костёр, палатка и припасы.
	var table := WB.mesh_node(root, WB.box_mesh(Vector3(2.8, 0.16, 1.1)), Vector3(-8.0, 0.95, -8.0),
		Textures.style("camp_planks"))
	table.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for leg_x in [-1.1, 1.1]:
		for leg_z in [-0.35, 0.35]:
			WB.mesh_node(root, WB.box_mesh(Vector3(0.12, 0.9, 0.12)),
				Vector3(-8.0 + leg_x, 0.46, -8.0 + leg_z), Textures.style("camp_fence"))
	WB.mesh_node(root, WB.box_mesh(Vector3(2.1, 0.06, 1.4)), Vector3(-8.0, 1.06, -8.0),
		WB.mat(Color(0.45, 0.55, 0.42))) # rough paper map on the table
	var tent := WB.mesh_node(root, WB.box_mesh(Vector3(3.2, 1.7, 2.5)),
		Vector3(-12.0, 0.95, -7.0), Textures.style("tent"))
	tent.rotation.y = -0.2
	WB.mesh_node(root, WB.box_mesh(Vector3(3.7, 0.16, 2.9)), Vector3(-12.0, 1.85, -7.0),
		Textures.style("tent_red"))
	var lantern := WB.mesh_node(root, WB.sphere_mesh(0.16, 6, 4), Vector3(-7.0, 2.2, -8.0),
		WB.mat(Color(1.0, 0.72, 0.29), 0.0, 2.0))
	lantern.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	WB.label3d(root, "FIELD CAMP", Vector3(-8.0, 2.7, -8.0), Color(0.92, 0.82, 0.56), 20)

	# Малый городок у ручья: зал помощи, гостиница, мастерская и кухня Responders.
	_starter_building(root, Vector3(-8.0, 0.0, 33.0), Vector3(8.0, 4.0, 7.0),
		Color(0.47, 0.42, 0.32), Color(0.28, 0.24, 0.19), "RESPONDER HALL")
	_starter_building(root, Vector3(7.0, 0.0, 34.0), Vector3(8.0, 3.5, 7.0),
		Color(0.57, 0.45, 0.32), Color(0.34, 0.22, 0.15), "GREEN COUNTRY INN")
	_starter_building(root, Vector3(0.0, 0.0, 43.0), Vector3(6.0, 3.0, 5.0),
		Color(0.46, 0.47, 0.42), Color(0.25, 0.28, 0.27), "FIELD REPAIR")

	# Ручей, деревянный мост и настил. Вода — один простой меш, не частицы.
	var river := WB.mesh_node(root, WB.box_mesh(Vector3(42.0, 0.045, 4.6)),
		Vector3(0.0, 0.03, 20.0), Textures.style("pond_water", 2.0), 0.0, false)
	river.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	WB.mesh_node(root, WB.box_mesh(Vector3(5.8, 0.30, 7.0)), Vector3(0.0, 0.28, 20.0),
		Textures.style("camp_planks"))
	for x in range(-2, 3):
		WB.mesh_node(root, WB.box_mesh(Vector3(0.12, 0.45, 0.12)),
			Vector3(float(x) * 1.25, 0.22, 16.8), Textures.style("camp_fence"))
		WB.mesh_node(root, WB.box_mesh(Vector3(0.12, 0.45, 0.12)),
			Vector3(float(x) * 1.25, 0.22, 23.2), Textures.style("camp_fence"))
	# Примитивные кипятильник и тренировочная доска как локальные точки интереса.
	WB.mesh_node(root, WB.cyl_mesh(0.65, 0.12, 10), Vector3(11.0, 0.06, 31.0),
		Textures.style("metal_rust"))
	WB.mesh_node(root, WB.cyl_mesh(0.36, 0.7, 8), Vector3(11.0, 0.42, 31.0),
		WB.mat(Color(0.18, 0.19, 0.18), 0.25))
	for i in 3:
		var kiosk := WB.mesh_node(root, WB.box_mesh(Vector3(0.75, 1.5, 0.35)),
			Vector3(-14.0 + float(i) * 1.2, 0.75, 27.0), Textures.style("metal_plate"))
		kiosk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		WB.mesh_node(root, WB.box_mesh(Vector3(0.56, 0.32, 0.06)),
			Vector3(-14.0 + float(i) * 1.2, 1.35, 26.78),
			WB.mat(Color(0.30, 0.70, 0.48), 0.0, 0.35))
	WB.label3d(root, "RESPONDERS · TRAINING", Vector3(-13.0, 2.2, 27.0),
		Color(0.77, 0.92, 0.74), 18)
	return root

static func _starter_building(parent: Node3D, center: Vector3, size: Vector3,
		wall_color: Color, roof_color: Color, sign_text: String) -> void:
	var body := WB.mesh_node(parent, WB.box_mesh(size), center + Vector3(0, size.y * 0.5, 0),
		WB.mat(wall_color))
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var roof := WB.mesh_node(parent, WB.box_mesh(Vector3(size.x + 0.9, 0.34, size.z + 0.9)),
		center + Vector3(0, size.y + 0.17, 0), WB.mat(roof_color))
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	WB.mesh_node(parent, WB.box_mesh(Vector3(size.x * 0.72, size.y * 0.5, 0.10)),
		center + Vector3(0, size.y * 0.28, size.z * 0.51),
		WB.mat(Color(0.20, 0.25, 0.24), 0.0, 0.08))
	WB.label3d(parent, sign_text, center + Vector3(0, size.y + 0.9, size.z * 0.5 + 0.1),
		Color(0.88, 0.78, 0.52), 20)
	WB.static_body(parent, size, center + Vector3(0, size.y * 0.5, 0))
