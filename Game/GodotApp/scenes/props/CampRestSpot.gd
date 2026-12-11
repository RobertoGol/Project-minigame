extends Area3D

## Костёр: отдых (лагерный бафф «Отдохнувший»), лечение и заряд сверхнавыка.

const WB := preload("res://core/WorldBuilder.gd")
const ScultaModels := preload("res://core/ScultaModels.gd")

func _ready() -> void:
	add_to_group("interactable")
	# Detailed static ring/log/fire model; retain the procedural fallback if an
	# import is temporarily unavailable during editor resource scanning.
	var model := ScultaModels.make_model("campfire")
	if model:
		add_child(model)
	else:
		var flame := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.02
		cone.bottom_radius = 0.36
		cone.height = 0.95
		cone.radial_segments = 7
		flame.mesh = cone
		flame.position = Vector3(0, 0.55, 0)
		flame.material_override = WB.mat(Color(1.0, 0.52, 0.16), 0.0, 1.0,
			Color(1.0, 0.45, 0.1), 3.0)
		add_child(flame)
		for i in 6:
			var ang := TAU * float(i) / 6.0
			var coal := MeshInstance3D.new()
			coal.mesh = WB.sphere_mesh(0.16, 5, 3)
			coal.position = Vector3(cos(ang) * 0.5, 0.08, sin(ang) * 0.5)
			coal.material_override = WB.mat(Color(0.3, 0.28, 0.26))
			coal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(coal)
	if get_node_or_null("CollisionShape3D") == null:
		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		var shape := SphereShape3D.new()
		shape.radius = 1.5
		cs.shape = shape
		cs.position = Vector3(0, 0.6, 0)
		add_child(cs)

func interact(_player: Node3D) -> void:
	var bonus := 1.0 + PerkManager.bonus("rest")
	GameState.heal(25.0 * bonus)
	ProfessionManager.apply_camp_rest(60.0)
	ProfessionManager.add_overskill_charge(20.0)
	AudioDirector.play("ui")
	GameState.log_msg("Вы отдохнули у костра: +%d HP, +10%% опыта на минуту." % int(25.0 * bonus))
