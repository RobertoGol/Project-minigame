extends StaticBody3D

## Гилд-холл «Акибы» (Log Horizon) в центре лагеря.
##
## Вокруг стола стоят участники гильдии (Нянта, Наоцугу, Акацуки, Минори,
## Сироэ, Тэтора) — появляются по мере роста уровня гильдии. У стола можно:
##  * открыть экран гильдии (здания, казна, участники);
##  * начать рейд «Оборона Акибы».
##
## Всё стоит на таймере 1 Гц — в _process гилд-холл не делает ничего.

const WB := preload("res://core/WorldBuilder.gd")

var _labels: Dictionary = {}
var _members_root: Node3D
var _banner: MeshInstance3D

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("guild_hall")
	WB.mark_build_blocker(self)
	_build_hall()
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.autostart = true
	timer.timeout.connect(_tick)
	add_child(timer)
	GuildManager.guild_changed.connect(_refresh_members)
	_refresh_members()

func _build_hall() -> void:
	# Навес на четырёх столбах.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			WB.mesh_node(self, WB.cyl_mesh(0.12, 3.2, 8),
				Vector3(sx * 2.6, 1.6, sz * 2.2),
				WB.tex_mat("wood_dark", 1.0, Color(1.0, 0.96, 0.92), 0.9))
	WB.mesh_node(self, WB.box_mesh(Vector3(6.0, 0.18, 5.2)), Vector3(0, 3.2, 0),
		WB.tex_mat("planks", 3.0, Color(0.92, 0.88, 0.84), 0.9))
	# Большой круглый стол — как в гильд-холле аниме.
	WB.mesh_node(self, WB.cyl_mesh(1.5, 0.14, 16), Vector3(0, 1.0, 0),
		WB.tex_mat("wood_dark", 2.0, Color(1.0, 0.9, 0.8), 0.75))
	WB.mesh_node(self, WB.cyl_mesh(0.28, 1.0, 10), Vector3(0, 0.5, 0),
		WB.tex_mat("wood_dark", 1.0, Color(0.8, 0.74, 0.7), 0.9))
	# Карта мира на столе.
	WB.mesh_node(self, WB.box_mesh(Vector3(1.2, 0.03, 0.8)), Vector3(0, 1.1, 0),
		WB.mat(Color(0.82, 0.75, 0.56), 0.0, 0.9))
	# Знамя гильдии.
	var pole := WB.mesh_node(self, WB.cyl_mesh(0.07, 4.2, 6), Vector3(-3.0, 2.1, -2.0),
		WB.mat(Color(0.24, 0.20, 0.16)))
	_banner = WB.mesh_node(self, WB.box_mesh(Vector3(1.5, 2.0, 0.06)),
		Vector3(-2.2, 3.0, -2.0), WB.mat(Color(0.30, 0.22, 0.52), 0.0, 0.8))
	_banner.rotation.y = 0.2
	WB.mesh_node(self, WB.sphere_mesh(0.18, 6, 4), Vector3(-3.0, 4.25, -2.0),
		WB.mat(Color(1.0, 0.85, 0.45), 0.0, 0.4, Color(1.0, 0.8, 0.4), 2.2))
	WB.label3d(self, "ГИЛЬДИЯ", Vector3(0, 4.4, 0), Color(0.85, 0.8, 1.0), 38)
	_members_root = Node3D.new()
	_members_root.name = "Members"
	add_child(_members_root)
	# Свет над столом.
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.88, 0.62)
	light.light_energy = 1.8
	light.omni_range = 9.0
	light.position = Vector3(0, 2.8, 0)
	add_child(light)
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = Vector3(5.6, 3.2, 4.6)
	cs.shape = shape
	cs.position = Vector3(0, 1.6, 0)
	add_child(cs)

## Фигурки участников: дешёвые капсулы разных цветов + подпись с ролью.
func _refresh_members() -> void:
	if _members_root == null:
		return
	for child in _members_root.get_children():
		child.queue_free()
	var idx := 0
	for member_id in GuildManager.members:
		var member := _member_data(String(member_id))
		if member.is_empty():
			continue
		var ang := TAU * float(idx) / 6.0 - PI * 0.5
		var pos := Vector3(cos(ang) * 2.7, 0.0, sin(ang) * 2.0)
		var fig := Node3D.new()
		fig.name = "Member_" + String(member_id)
		fig.position = pos
		_members_root.add_child(fig)
		var color := _member_color(String(member_id))
		WB.mesh_node(fig, WB.box_mesh(Vector3(0.34, 0.9, 0.26)), Vector3(0, 0.9, 0),
			WB.mat(color))
		WB.mesh_node(fig, WB.box_mesh(Vector3(0.26, 0.26, 0.26)), Vector3(0, 1.5, 0),
			WB.mat(Color(0.85, 0.68, 0.53)))
		# Плащ/капюшон по классу.
		var hood := String(member["class"])
		var hood_color := color.darkened(0.35)
		if hood == "Друид" or hood == "Жрец":
			hood_color = Color(0.86, 0.88, 0.82)
		WB.mesh_node(fig, WB.box_mesh(Vector3(0.4, 0.22, 0.32)), Vector3(0, 1.7, 0),
			WB.mat(hood_color))
		var label := WB.label3d(fig, String(member["name"]), Vector3(0, 1.95, 0),
			Color(0.95, 0.9, 0.75), 28)
		label.pixel_size = 0.009
		_labels[String(member_id)] = label
		idx += 1

func _member_data(id: String) -> Dictionary:
	for m in GuildManager.MEMBERS:
		if String(m["id"]) == id:
			return m
	return {}

func _member_color(id: String) -> Color:
	match id:
		"nyanta":
			return Color(0.30, 0.34, 0.42)
		"naotsugu":
			return Color(0.42, 0.40, 0.30)
		"akatsuki":
			return Color(0.24, 0.22, 0.30)
		"minori":
			return Color(0.62, 0.66, 0.72)
		"shiroe":
			return Color(0.28, 0.26, 0.40)
		"tetora":
			return Color(0.66, 0.58, 0.36)
	return Color(0.5, 0.5, 0.5)

func _tick() -> void:
	# Знамя чуть покачивается: единственное движение, 1 Гц.
	if _banner:
		_banner.rotation.y = 0.2 + sin(Time.get_ticks_msec() / 1000.0) * 0.05

func interact(_player: Node3D) -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("open_screen"):
		hud.open_screen("guild")
	else:
		GameState.log_msg(GuildManager.summary_line())
