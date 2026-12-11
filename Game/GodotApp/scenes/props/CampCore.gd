extends StaticBody3D

## Ядро C.A.M.P.: чинит базу и показывает состояние обороны.
## Сама оборона — редкое событие, запускается только вручную из гильдии.

signal defense_started
signal repaired

@export var integrity: float = 100.0
var _defense_active: bool = false

const WB := preload("res://core/WorldBuilder.gd")
const ScultaModels := preload("res://core/ScultaModels.gd")

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("camp_core")
	WB.mark_build_blocker(self)
	restore_integrity()
	_build_visual()

func restore_integrity() -> void:
	integrity = clampf(GameState.camp_core_integrity, 0.0, 100.0)

func _build_visual() -> void:
	var model := ScultaModels.make_model("camp_core")
	if model:
		add_child(model)
	else:
		WB.mesh_node(self, WB.cyl_mesh(1.1, 0.4, 12), Vector3(0, 0.2, 0),
			WB.tex_mat("metal", 2.0, Color(0.52, 0.56, 0.52), 0.55))
		WB.mesh_node(self, WB.box_mesh(Vector3(0.7, 1.2, 0.7)), Vector3(0, 1.0, 0),
			WB.tex_mat("metal", 1.0, Color(0.5, 0.58, 0.54), 0.45))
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

func interact(_player: Node3D) -> void:
	# Никакого автозапуска: оборона — событие гильдии, а не кнопка у ядра.
	GameState.log_msg("Ядро C.A.M.P. (прочность %d%%). Оборона: %s" % [
		int(integrity), GuildManager.cooldown_text()])

func on_wave_cleared() -> void:
	_defense_active = false
	FactionManager.add_rep("vault76", 45)
	GameState.add_xp(120)
	GameState.add_gold(60)
	GameState.log_msg("Оборона завершена: +120 XP, +60 крышек.")

func damage_core(amount: float) -> void:
	if not Vector3(amount, 0.0, 0.0).is_finite() or amount <= 0.0 or integrity <= 0.0:
		return
	integrity = maxf(0.0, integrity - amount)
	GameState.camp_core_integrity = integrity
	if integrity <= 0.0:
		_defense_active = false
		GameState.log_msg("Ядро C.A.M.P. уничтожено! Оборона провалена.")

func repair(amount: float = 100.0) -> bool:
	if not Vector3(amount, 0.0, 0.0).is_finite() or amount <= 0.0 or integrity >= 100.0:
		return false
	integrity = minf(100.0, integrity + amount)
	GameState.camp_core_integrity = integrity
	repaired.emit()
	return true
