extends StaticBody3D

const REG := preload("res://core/Registry.gd")

## Постройка C.A.M.P. (Fallout 76): баррикада, турель, очиститель воды, прожектор.
##
## Каждый объект привязан к клетке шага 4 м (поле grid_x/grid_z), поэтому
## сохранение в JSON — это просто список {x, z, kind}. Логика дешёвая:
## турель и очиститель тикают по таймеру (не в _process), прожектор — только свет.

const WB := preload("res://core/WorldBuilder.gd")
const FX := preload("res://core/Fx.gd")
const ScultaModels := preload("res://core/ScultaModels.gd")

const KINDS := {
	"wall": {
		"name": "Баррикада",
		"desc": "Блокирует мутантов и даёт укрытие.",
		"cost": {"scrap": 6},
		"hp": 200.0,
		"footprint": Vector3(1.9, 1.5, 0.55),
		"color": Color(0.42, 0.36, 0.28),
	},
	"turret": {
		"name": "Турель",
		"desc": "Автоматически стреляет по мутантам в радиусе 14 м.",
		"cost": {"scrap": 12, "circuits": 2},
		"hp": 120.0,
		# Ствол турели вращается по горизонтали: квадрат покрывает всю дугу дула.
		"footprint": Vector3(1.7, 1.6, 1.7),
		"color": Color(0.32, 0.38, 0.44),
	},
	"purifier": {
		"name": "Очиститель воды",
		"desc": "Раз в 20 секунд добавляет 1 очищенную воду.",
		"cost": {"scrap": 10, "circuits": 1},
		"hp": 100.0,
		"footprint": Vector3(1.5, 1.3, 1.5),
		"color": Color(0.30, 0.44, 0.52),
	},
	"lamp": {
		"name": "Прожектор",
		"desc": "Освещает лагерь ночью и освещает путь.",
		"cost": {"scrap": 4, "circuits": 1},
		"hp": 60.0,
		"footprint": Vector3(0.5, 2.6, 0.5),
		"color": Color(0.50, 0.44, 0.26),
	},
}

@export var kind: String = "wall"
@export var grid_x: int = 0
@export var grid_z: int = 0

var hp: float = 100.0
var max_hp: float = 100.0
var _purifier_timer: float = 0.0
var _head: Node3D

func setup(build_kind: String, gx: int, gz: int) -> void:
	kind = build_kind
	grid_x = gx
	grid_z = gz

func _ready() -> void:
	add_to_group("buildable")
	add_to_group("interactable")
	WB.mark_build_blocker(self)
	var data: Dictionary = KINDS.get(kind, KINDS["wall"])
	max_hp = float(data["hp"]) * (1.0 + PerkManager.bonus("build_hp"))
	hp = max_hp
	_build_visual(data)
	if kind == "turret" or kind == "purifier":
		# Отдельные редкие тики вместо _process — дешево на слабых телефонах.
		var timer := Timer.new()
		timer.name = "Timer"
		timer.wait_time = 1.2 if kind == "turret" else 1.0
		timer.autostart = true
		timer.timeout.connect(_tick)
		add_child(timer)

func _build_visual(data: Dictionary) -> void:
	var color: Color = data["color"]
	var footprint: Vector3 = data["footprint"]
	match kind:
		"wall":
			if not _add_sculta_visual("camp_wall"):
				WB.mesh_node(self, WB.box_mesh(Vector3(1.9, 1.4, 0.45)), Vector3(0, 0.7, 0),
					WB.tex_mat("planks", 1.0, Color(0.9, 0.84, 0.76), 0.9))
				for i in 3:
					WB.mesh_node(self, WB.box_mesh(Vector3(0.35, 1.5, 0.55)),
						Vector3(-0.6 + float(i) * 0.6, 0.75, 0),
						WB.tex_mat("wood_dark", 1.0, Color(0.92, 0.88, 0.84), 0.9))
			_add_collision(footprint, Vector3(0, 0.75, 0))
		"turret":
			if not _add_sculta_turret_visual():
				WB.mesh_node(self, WB.cyl_mesh(0.55, 0.3, 10), Vector3(0, 0.15, 0),
					WB.tex_mat("metal", 1.5, Color(0.72, 0.72, 0.74), 0.5))
				WB.mesh_node(self, WB.cyl_mesh(0.18, 1.1, 8), Vector3(0, 0.75, 0),
					WB.tex_mat("metal", 1.0, color, 0.4))
				_head = Node3D.new()
				_head.position = Vector3(0, 1.35, 0)
				add_child(_head)
				WB.mesh_node(_head, WB.box_mesh(Vector3(0.5, 0.3, 0.5)), Vector3.ZERO,
					WB.tex_mat("metal", 1.0, color.lightened(0.1), 0.4))
				WB.mesh_node(_head, WB.cyl_mesh(0.07, 0.7, 6), Vector3(0, 0.02, -0.45),
					WB.mat(Color(0.18, 0.18, 0.18), 0.7, 0.3)).rotation.x = PI * 0.5
				WB.mesh_node(_head, WB.sphere_mesh(0.08, 5, 3), Vector3(0, 0.2, 0),
					WB.mat(Color(1.0, 0.3, 0.2), 0.0, 1.0, Color(1.0, 0.25, 0.15), 2.4))
			_add_collision(footprint, Vector3(0, 0.8, 0))
		"purifier":
			if not _add_sculta_visual("camp_purifier"):
				WB.mesh_node(self, WB.cyl_mesh(0.7, 1.2, 10), Vector3(0, 0.6, 0),
					WB.tex_mat("metal", 1.5, color, 0.4))
				WB.mesh_node(self, WB.cyl_mesh(0.55, 0.12, 10), Vector3(0, 1.22, 0),
					WB.mat(Color(0.55, 0.75, 0.95), 0.3, 0.3,
						Color(0.3, 0.6, 1.0), 1.6))
				WB.mesh_node(self, WB.box_mesh(Vector3(0.16, 0.9, 0.16)), Vector3(0.55, 0.45, 0),
					WB.tex_mat("metal", 1.0, Color(0.7, 0.7, 0.72), 0.5))
			_add_collision(footprint, Vector3(0, 0.65, 0))
		"lamp":
			if not _add_sculta_visual("camp_lamp"):
				WB.mesh_node(self, WB.cyl_mesh(0.12, 2.4, 8), Vector3(0, 1.2, 0),
					WB.tex_mat("metal", 1.0, Color(0.7, 0.7, 0.72), 0.5))
				WB.mesh_node(self, WB.box_mesh(Vector3(0.45, 0.3, 0.45)), Vector3(0, 2.45, 0),
					WB.mat(Color(1.0, 0.92, 0.65), 0.0, 1.0, Color(1.0, 0.85, 0.5), 2.6))
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.88, 0.62)
			light.light_energy = 2.2
			light.omni_range = 13.0
			light.position = Vector3(0, 2.4, 0)
			add_child(light)
			_add_collision(footprint, Vector3(0, 1.3, 0))
	# Общий «столбик» клетки, чтобы сетка читалась визуально.
	var pad := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.95
	cyl.bottom_radius = 0.95
	cyl.height = 0.04
	cyl.radial_segments = 10
	pad.mesh = cyl
	pad.position = Vector3(0, 0.02, 0)
	pad.material_override = WB.mat(color.darkened(0.4), 0.0, 0.95)
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pad)

func _add_sculta_visual(model_id: String) -> bool:
	var model := ScultaModels.make_model(model_id)
	if model == null:
		return false
	add_child(model)
	return true

func _add_sculta_turret_visual() -> bool:
	var model := ScultaModels.make_model("camp_turret")
	if model == null:
		return false
	_head = Node3D.new()
	_head.name = "TurretHead"
	_head.position = Vector3(0, 0.92, 0)
	add_child(_head)
	for child in model.get_children().duplicate():
		var part := child as Node3D
		if part == null:
			continue
		var local_transform := part.transform
		model.remove_child(part)
		if part.name in ["turret_plinth", "turret_bearing"]:
			add_child(part)
			part.transform = local_transform
		else:
			_head.add_child(part)
			local_transform.origin -= _head.position
			part.transform = local_transform
	model.free()
	return true

func _add_collision(size: Vector3, pos: Vector3) -> void:
	if get_node_or_null("CollisionShape3D") != null:
		return
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = pos
	add_child(cs)

# ---------------------------------------------------------------- логика

func _tick() -> void:
	if not is_inside_tree() or hp <= 0.0:
		return
	if kind == "turret":
		_shoot()
	elif kind == "purifier":
		_purifier_timer += 1.0 * maxf(1.0, PerkManager.bonus("purifier"))
		if _purifier_timer >= 20.0:
			_purifier_timer = 0.0
			GameState.add_item("water", 1)

func _shoot() -> void:
	var best: Node3D = null
	var best_dist := 14.0
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		var d := global_position.distance_to((e as Node3D).global_position)
		if d < best_dist:
			best_dist = d
			best = e as Node3D
	if best == null:
		return
	if _head:
		var to := best.global_position - _head.global_position
		_head.rotation.y = atan2(-to.x, -to.z)
	var dmg := 9.0 + float(GameState.level) * 1.5
	if best.has_method("take_damage"):
		best.take_damage(dmg, "torso", 25.0, "bullet", "projectile")

func interact(player: Node3D) -> void:
	var hud := REG.node(get_tree(), "hud")
	if hud and hud.has_method("open_build"):
		hud.open_build()
	elif player:
		GameState.log_msg("%s: прочность %d/%d." % [String(KINDS[kind]["name"]), int(hp), int(max_hp)])

func hit_surface() -> String:
	return "wood" if kind == "wall" else "metal"

func take_damage(amount: float, damage_type: String = "physical",
		source_type: String = "") -> void:
	if amount <= 0.0 or hp <= 0.0:
		return
	hp -= amount
	if hp <= 0.0:
		GameState.log_msg("Постройка «%s» уничтожена!" % String(KINDS[kind]["name"]))
		var builder := get_parent()
		if builder and builder.has_method("release_buildable"):
			builder.release_buildable(grid_x, grid_z, self)
		else:
			GameState.camp_objects = GameState.camp_objects.filter(func(entry):
				if typeof(entry) != TYPE_DICTIONARY:
					return false
				return int(entry.get("x", 0)) != grid_x or int(entry.get("z", 0)) != grid_z)
		queue_free()
	FX.hit_impact(get_tree(), get_parent() as Node3D,
		global_position + Vector3.UP * 0.7, hit_surface(), damage_type, source_type)

static func kind_data(build_kind: String) -> Dictionary:
	return KINDS.get(build_kind, KINDS["wall"])
