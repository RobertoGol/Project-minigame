extends StaticBody3D

## Ядро C.A.M.P.: чинит базу и запускает событие «Оборона лагеря».

signal defense_started
signal repaired

@export var integrity: float = 100.0
var _defense_active: bool = false

const WB := preload("res://core/WorldBuilder.gd")

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("camp_core")
	_build_visual()

func _build_visual() -> void:
	WB.mesh_node(self, WB.cyl_mesh(1.1, 0.4, 12), Vector3(0, 0.2, 0),
		WB.mat(Color(0.30, 0.32, 0.30), 0.5, 0.5))
	WB.mesh_node(self, WB.box_mesh(Vector3(0.7, 1.2, 0.7)), Vector3(0, 1.0, 0),
		WB.mat(Color(0.22, 0.26, 0.24), 0.6, 0.4))
	var crystal := WB.mesh_node(self, WB.sphere_mesh(0.34, 8, 5), Vector3(0, 1.75, 0),
		WB.mat(Color(0.35, 0.95, 0.75), 0.0, 0.2, Color(0.2, 0.9, 0.6), 2.6), 0.0, false)
	crystal.name = "Crystal"
	# Пульсирующее «поле» вокруг ядра: подсказывает, куда бежать при обороне.
	var ring := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.9
	cyl.bottom_radius = 1.9
	cyl.height = 0.04
	cyl.radial_segments = 24
	ring.mesh = cyl
	ring.position = Vector3(0, 0.06, 0)
	ring.material_override = WB.ghost(Color(0.35, 1.0, 0.7), 0.22)
	ring.name = "FieldRing"
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	if get_node_or_null("CollisionShape3D") == null:
		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		var shape := CylinderShape3D.new()
		shape.radius = 1.2
		shape.height = 2.2
		cs.shape = shape
		cs.position = Vector3(0, 1.1, 0)
		add_child(cs)
	var light := OmniLight3D.new()
	light.light_color = Color(0.35, 1.0, 0.75)
	light.light_energy = 1.8
	light.omni_range = 8.0
	light.position = Vector3(0, 1.8, 0)
	add_child(light)

func interact(player: Node3D) -> void:
	if _defense_active:
		GameState.log_msg("Оборона уже идёт!")
		return
	if int(GameState.inventory.get("scrap", 0)) < 3:
		GameState.log_msg("Для запуска обороны нужно 3 хлама.")
		return
	GameState.take_item("scrap", 3)
	integrity = 100.0
	_defense_active = true
	GameState.log_msg("Оборона C.A.M.P. запущена: 3 волны мутантов!")
	emit_signal("defense_started")

func on_wave_cleared() -> void:
	_defense_active = false
	FactionManager.add_rep("vault76", 45)
	GameState.add_xp(120)
	GameState.add_gold(60)
	GameState.log_msg("Оборона завершена: +120 XP, +60 крышек.")

func damage_core(amount: float) -> void:
	integrity = maxf(0.0, integrity - amount)
	if integrity <= 0.0:
		_defense_active = false
		GameState.log_msg("Ядро C.A.M.P. уничтожено! Оборона провалена.")
