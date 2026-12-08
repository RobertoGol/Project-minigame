extends RefCounted

## Придорожные вывески, указатели и билборды — то, что делает подъезд к локации
## «обжитым»: стрелочные щиты на столбах, высокая рекламная вышка-указатель
## (доминанта кадра), щиты с рекламой, киоски, телефонные столбы с проводами.
##
## Всё из примитивов и материалов библиотеки. Тексты — Label3D: шрифт движка,
## ноль байт в репозитории. Буквы читаются на телефоне, потому что щит —
## отдельная плоскость с контрастной краской, а не надпись на стене.
##
## Батчинг: столбы и раскосы рекламной вышки идут в одном MultiMesh, если
## вызывающий передаёт их пачкой (build_billboard собирает их сам).

const WB := preload("res://core/WorldBuilder.gd")
const Textures := preload("res://core/Textures.gd")

## Палитра «красок щита»: (стиль, цвет текста).
const PAINTS := {
	"blue": ["sign_blue", Color(0.97, 0.97, 0.93)],
	"green": ["sign_green", Color(0.96, 0.98, 0.92)],
	"yellow": ["sign_yellow", Color(0.24, 0.19, 0.12)],
	"white": ["sign_white", Color(0.22, 0.20, 0.17)],
	"red": ["sign_red", Color(0.96, 0.94, 0.90)],
}

# ---------------------------------------------------------------- стрелки

## Стрелочный указатель: столб + 1..4 щита с надписями и стрелкой.
## boards = [ {text, dir, paint} ], dir: -1 влево, 1 вправо, 0 прямо.
static func build_arrow_sign(parent: Node3D, pos: Vector3, yaw: float,
		boards: Array) -> Node3D:
	var root := Node3D.new()
	root.name = "ArrowSign"
	root.position = pos
	root.rotation.y = yaw
	parent.add_child(root)

	var post_h := 3.4 + float(boards.size()) * 0.5
	WB.mesh_node(root, WB.cyl_mesh(0.11, post_h, 8), Vector3(0, post_h * 0.5, 0),
		Textures.style("sign_post"))
	# Бетонное основание.
	WB.mesh_node(root, WB.cyl_mesh(0.26, 0.4, 8), Vector3(0, 0.2, 0), Textures.style("ruin_floor"))
	WB.static_body(root, Vector3(0.6, post_h, 0.6), Vector3(0, post_h * 0.5, 0))

	var y := post_h - 0.55
	for i in boards.size():
		var board: Dictionary = boards[i]
		var paint := String(board.get("paint", "blue"))
		var style_name := String(PAINTS.get(paint, PAINTS["blue"])[0])
		var text_col: Color = PAINTS.get(paint, PAINTS["blue"])[1]
		var dir := int(board.get("dir", 0))
		var w := 2.6 + float(String(board.get("text", "")).length()) * 0.10
		var h := 0.62
		# Щит смещён в сторону стрелки: так читается, куда ехать.
		var off := float(dir) * w * 0.5
		WB.mesh_node(root, WB.box_mesh(Vector3(w, h, 0.09)),
			Vector3(off, y, 0.08), Textures.style(style_name))
		# Наконечник стрелки (торчит из щита).
		if dir != 0:
			var tip := WB.mesh_node(root, WB.box_mesh(Vector3(0.44, 0.44, 0.08)),
				Vector3(off + float(dir) * (w * 0.5 + 0.18), y, 0.08),
				Textures.style(style_name))
			tip.rotation.z = PI * 0.25
		# Тёмная окантовка снизу и сверху — щит читается на любом фоне.
		for edge in [-1.0, 1.0]:
			WB.mesh_node(root, WB.box_mesh(Vector3(w + 0.06, 0.05, 0.11)),
				Vector3(off, y + edge * h * 0.5, 0.08),
				WB.unshaded(Color(0.20, 0.18, 0.16)), 0.0, false)
		WB.label3d(root, String(board.get("text", "")),
			Vector3(off + float(dir) * 0.12, y, 0.16), text_col, 30)
		y -= h + 0.24
	return root

# ---------------------------------------------------------------- билборд

## Высокая рекламная вышка-указатель вроде «Camden Park»: сужающийся корпус,
## макушка-доминанта, три цветных щита снизу и паутина проводов вокруг.
## Это «дальний силуэт» подъезда — виден за 60 м и сразу читается.
static func build_billboard_tower(parent: Node3D, pos: Vector3, yaw: float,
		title: String, subtitle: String, boards: Array,
		scale_mul: float = 1.0) -> Node3D:
	var root := Node3D.new()
	root.name = "BillboardTower"
	root.position = pos
	root.rotation.y = yaw
	root.scale = Vector3.ONE * scale_mul
	parent.add_child(root)

	var board_mat := Textures.style("sign_board")
	var board_old := Textures.style("sign_board_old")

	# Корпус-«вывеска»: сужается кверху, собран из трёх блоков. Каждый блок —
	# дощатое полотно с цветной полосой и надписью: издалека это цветные
	# ярусы, вблизи читается текст (как на щитах у дороги).
	var cx := 0.0
	# Сверху вниз: главное название, затем второстепенные строки.
	var tiers := [
		["ЛАГЕРЬ · ТОРГ", "white"],
		["ПАРК · РУИНЫ", "yellow"],
		["КАМЕНЬ МИРА", "green"],
	]
	for i in 3:
		var w := 4.2 - float(i) * 0.4
		var h := 1.35
		var y_tier := 6.0 + float(i) * (h + 0.08)
		WB.mesh_node(root, WB.box_mesh(Vector3(w, h, 0.5)),
			Vector3(cx, y_tier, 0), board_mat)
		# Цветная полоса-плашка во весь ярус.
		var tide: Array = tiers[i]
		var style_name := String(PAINTS.get(String(tide[1]), PAINTS["green"])[0])
		var text_col: Color = PAINTS.get(String(tide[1]), PAINTS["green"])[1]
		WB.mesh_node(root, WB.box_mesh(Vector3(w - 0.16, h * 0.62, 0.1)),
			Vector3(cx, y_tier, 0.26), Textures.style(style_name))
		WB.label3d(root, String(tide[0]), Vector3(cx, y_tier, 0.36), text_col, 46)
	# Тёмная обвязка по краям корпуса.
	for edge in [-1.0, 1.0]:
		WB.mesh_node(root, WB.box_mesh(Vector3(0.18, 4.3, 0.62)),
			Vector3(edge * 2.15, 8.1, 0), Textures.style("sign_post"))
	WB.mesh_node(root, WB.box_mesh(Vector3(4.6, 0.22, 0.64)), Vector3(0, 10.3, 0),
		Textures.style("sign_post"))
	WB.mesh_node(root, WB.box_mesh(Vector3(4.6, 0.22, 0.64)), Vector3(0, 5.95, 0),
		Textures.style("sign_post"))

	# Макушка: красная фигурная надстройка с названием — доминанта кадра.
	var crown := WB.mesh_node(root, WB.box_mesh(Vector3(4.8, 2.0, 0.55)),
		Vector3(0, 11.45, 0), Textures.style("sign_red"))
	crown.name = "Crown"
	WB.mesh_node(root, WB.box_mesh(Vector3(5.05, 0.12, 0.6)), Vector3(0, 12.5, 0),
		WB.unshaded(Color(0.94, 0.90, 0.78)), 0.0, false)
	WB.label3d(root, title, Vector3(0, 11.45, 0.34), Color(0.98, 0.95, 0.85), 72)
	if subtitle != "":
		WB.label3d(root, subtitle, Vector3(0, 10.42, 0.34), Color(0.55, 0.52, 0.44), 24)

	# Три цветных щита-стрелки под корпусом.
	var y := 5.1
	for i in boards.size():
		var b: Dictionary = boards[i]
		var paint := String(b.get("paint", "blue"))
		var style_name := String(PAINTS.get(paint, PAINTS["blue"])[0])
		var text_col: Color = PAINTS.get(paint, PAINTS["blue"])[1]
		var dir := int(b.get("dir", 0))
		var w := 2.9 + float(String(b.get("text", "")).length()) * 0.09
		var off := float(dir) * w * 0.42
		WB.mesh_node(root, WB.box_mesh(Vector3(w, 0.58, 0.16)),
			Vector3(off, y, 0.12), Textures.style(style_name))
		if dir != 0:
			var tip := WB.mesh_node(root, WB.box_mesh(Vector3(0.42, 0.42, 0.14)),
				Vector3(off + float(dir) * (w * 0.5 + 0.14), y, 0.12),
				Textures.style(style_name))
			tip.rotation.z = PI * 0.25
		WB.label3d(root, String(b.get("text", "")), Vector3(off, y, 0.24), text_col, 26)
		y -= 0.72

	# Опоры: две наклонные ноги + поперечины (дерево, тёмное от времени).
	for side in [-1.0, 1.0]:
		var leg := WB.mesh_node(root, WB.box_mesh(Vector3(0.38, 6.4, 0.38)),
			Vector3(side * 1.5, 3.2, 0), board_old)
		leg.rotation.z = side * 0.055
		WB.static_body(root, Vector3(0.4, 6.4, 0.4), Vector3(side * 1.5, 3.2, 0))
	for i in 3:
		WB.mesh_node(root, WB.box_mesh(Vector3(3.1, 0.18, 0.2)),
			Vector3(0, 1.4 + float(i) * 2.0, 0), Textures.style("sign_post"))
	# Бетонное основание.
	WB.mesh_node(root, WB.box_mesh(Vector3(3.6, 0.45, 1.1)),
		Vector3(0, 0.2, 0), Textures.style("ruin_floor_dirty"))
	return root

# ---------------------------------------------------------------- щиты

## Рекламный щит на двух столбах (то, что в референсе за дорогой).
static func build_board_sign(parent: Node3D, pos: Vector3, yaw: float,
		title: String, lines: Array, paint: String = "white") -> Node3D:
	var root := Node3D.new()
	root.name = "BoardSign"
	root.position = pos
	root.rotation.y = yaw
	parent.add_child(root)
	var style_name := String(PAINTS.get(paint, PAINTS["white"])[0])
	var text_col: Color = PAINTS.get(paint, PAINTS["white"])[1]
	var w := 4.6
	var h := 2.2
	WB.mesh_node(root, WB.box_mesh(Vector3(w, h, 0.14)), Vector3(0, 2.9, 0),
		Textures.style(style_name))
	# Ржавая рама.
	for edge in [-1.0, 1.0]:
		WB.mesh_node(root, WB.box_mesh(Vector3(w + 0.14, 0.12, 0.2)),
			Vector3(0, 2.9 + edge * h * 0.5, 0), Textures.style("metal_rust"))
		WB.mesh_node(root, WB.box_mesh(Vector3(0.12, h, 0.2)),
			Vector3(edge * w * 0.5, 2.9, 0), Textures.style("metal_rust"))
	# Столбы.
	for side in [-1.0, 1.0]:
		WB.mesh_node(root, WB.cyl_mesh(0.14, 3.6, 8),
			Vector3(side * w * 0.36, 1.8, -0.16), Textures.style("sign_post"))
		WB.static_body(root, Vector3(0.3, 3.6, 0.3), Vector3(side * w * 0.36, 1.8, -0.16))
	WB.label3d(root, title, Vector3(0, 3.35, 0.14), text_col, 40)
	for i in lines.size():
		WB.label3d(root, String(lines[i]), Vector3(0, 2.85 - float(i) * 0.4, 0.14),
			text_col, 22)
	return root

## Киоск-палткасса: крашеный лоток с навесом и стойкой. Дёшево, а место
## сразу выглядит обжитым (это то, что в референсе у входа в парк).
static func build_kiosk(parent: Node3D, pos: Vector3, yaw: float,
		sign_text: String = "") -> Node3D:
	var root := Node3D.new()
	root.name = "Kiosk"
	root.position = pos
	root.rotation.y = yaw
	parent.add_child(root)
	# Корпус и полка-прилавок.
	WB.mesh_node(root, WB.box_mesh(Vector3(2.4, 1.1, 1.3)), Vector3(0, 0.55, 0),
		Textures.style("sign_board"))
	WB.mesh_node(root, WB.box_mesh(Vector3(2.6, 0.1, 1.5)), Vector3(0, 1.15, 0.06),
		Textures.style("sign_post"))
	# Навес на двух стойках, полосатый тент.
	WB.mesh_node(root, WB.box_mesh(Vector3(2.9, 0.12, 1.9)), Vector3(0, 2.5, 0.1),
		Textures.style("sign_red"))
	for side in [-1.0, 1.0]:
		WB.mesh_node(root, WB.cyl_mesh(0.05, 1.4, 6), Vector3(side * 1.25, 1.8, 0.9),
			Textures.style("sign_post"))
	# Задняя стенка и вывеска.
	WB.mesh_node(root, WB.box_mesh(Vector3(2.4, 1.4, 0.08)), Vector3(0, 1.9, -0.6),
		Textures.style("sign_board_old"))
	if sign_text != "":
		WB.label3d(root, sign_text, Vector3(0, 2.55, 0.6), Color(0.96, 0.94, 0.86), 26)
	WB.static_body(root, Vector3(2.6, 1.2, 1.4), Vector3(0, 0.6, 0))
	return root

## Телефонный столб с перекладиной и провисающими проводами.
## Провода — тонкие боксы между столбами: дёшево, а силуэт «обжитой дороги».
static func build_utility_line(parent: Node3D, from_pos: Vector3, to_pos: Vector3,
		posts: int = 3) -> Node3D:
	var root := Node3D.new()
	root.name = "UtilityLine"
	parent.add_child(root)
	var dir := to_pos - from_pos
	var span := dir.length()
	if span < 1.0 or posts < 2:
		return root
	var perp := Vector2(-dir.z, dir.x).normalized()
	for i in posts:
		var t := float(i) / float(posts - 1)
		var p := from_pos + dir * t
		WB.mesh_node(root, WB.cyl_mesh(0.13, 6.4, 8), p + Vector3(0, 3.2, 0),
			Textures.style("sign_post"))
		# Перекладина с двумя изоляторами.
		var cross := WB.mesh_node(root, WB.box_mesh(Vector3(2.0, 0.1, 0.1)),
			p + Vector3(0, 6.0, 0), Textures.style("sign_post"))
		cross.rotation.y = atan2(perp.x, perp.y)
		for s in [-0.8, 0.8]:
			WB.mesh_node(root, WB.cyl_mesh(0.07, 0.16, 6),
				p + Vector3(perp.x * s, 6.1, perp.y * s),
				WB.unshaded(Color(0.30, 0.42, 0.36)), 0.0, false)
		if i == 0:
			continue
		# Провода: 3 сегмента с провисом, между соседними столбами.
		var prev := from_pos + dir * (float(i - 1) / float(posts - 1))
		for strand in 2:
			var lateral := perp * (-0.8 + float(strand) * 1.6)
			var segs := 3
			for k in segs:
				var a := prev + dir / float(posts - 1) * (float(k) / float(segs))
				var b := prev + dir / float(posts - 1) * (float(k + 1) / float(segs))
				var sag_a := 0.35 * sin(PI * float(k) / float(segs))
				var sag_b := 0.35 * sin(PI * float(k + 1) / float(segs))
				var pa := Vector3(a.x + lateral.x, 6.05 - sag_a, a.z + lateral.y)
				var pb := Vector3(b.x + lateral.x, 6.05 - sag_b, b.z + lateral.y)
				var d := pb - pa
				if d.length() < 0.01:
					continue
				# Базис строим сами: look_at() требует ноду в дереве, а мы
				# собираем сцену до add_child.
				var basis := _basis_from_dir(d)
				var wire := MeshInstance3D.new()
				wire.mesh = WB.box_mesh(Vector3(0.045, 0.045, d.length()))
				wire.material_override = WB.unshaded(Color(0.16, 0.15, 0.14))
				wire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				wire.transform = Transform3D(basis, (pa + pb) * 0.5)
				root.add_child(wire)
	return root

## Гирлянда из лампочек между двумя точками (у кассы, у входа) — 1 MultiMesh.
static func build_string_lights(parent: Node3D, from_pos: Vector3, to_pos: Vector3,
		count: int = 10) -> Node3D:
	var root := Node3D.new()
	root.name = "StringLights"
	parent.add_child(root)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = WB.sphere_mesh(0.075, 5, 3)
	mm.instance_count = count
	for i in count:
		var t := (float(i) + 0.5) / float(count)
		var p := from_pos.lerp(to_pos, t)
		p.y -= 0.55 * sin(PI * t)
		mm.set_instance_transform(i, Transform3D(Basis(), p))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = WB.unshaded(Color(1.0, 0.86, 0.52))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)
	return root

## Базис, у которого ось Z смотрит вдоль dir (для проводов и балок).
static func _basis_from_dir(dir: Vector3) -> Basis:
	var z := dir.normalized()
	var up := Vector3.UP if absf(z.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	var x := up.cross(z).normalized()
	var y := z.cross(x).normalized()
	return Basis(x, y, z)
