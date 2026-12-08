extends Area3D

## Радиационная аномалия (Fallout 76 «разлом»): светится, фонит, трещит Гейгер.
## В центре лежит артефакт — его можно забрать один раз.
## Частота тика (1 Гц) и стены радиуса делают зону дешёвой для мобильного CPU.

const WB := preload("res://core/WorldBuilder.gd")

@export var radius: float = 5.0
@export var rad_per_sec: float = 2.5
@export var has_artifact: bool = true
@export var artifact_name: String = "Кварцевый осколок"

var _player: Node3D = null
var _inside: bool = false
var _pulse: float = 0.0
var _core_mesh: MeshInstance3D
var _artifact: Node3D = null
var _geiger_accum: float = 0.0

func _ready() -> void:
	add_to_group("anomaly")
	# Зона опасна для строительства, но не должна становиться физической стеной.
	WB.placement_box(self, Vector3(radius * 2.0, 2.5, radius * 2.0),
		Vector3(0, 1.25, 0))
	if get_node_or_null("CollisionShape3D") == null:
		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		var shape := SphereShape3D.new()
		shape.radius = radius
		cs.shape = shape
		cs.position = Vector3(0, 1.0, 0)
		add_child(cs)
	_body_entered.connect(_on_body_entered)
	_body_exited.connect(_on_body_exited)
	_build_visual()
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.autostart = true
	timer.timeout.connect(_tick)
	add_child(timer)

func _build_visual() -> void:
	# Светящееся кольцо на земле + парящий «разлом».
	var ring := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius * 0.8
	cyl.bottom_radius = radius * 0.8
	cyl.height = 0.03
	cyl.radial_segments = 24
	ring.mesh = cyl
	ring.position = Vector3(0, 0.05, 0)
	ring.material_override = WB.ghost(Color(0.55, 1.0, 0.35), 0.22)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)

	_core_mesh = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.1
	sphere.height = 2.2
	sphere.radial_segments = 10
	sphere.rings = 6
	_core_mesh.mesh = sphere
	_core_mesh.position = Vector3(0, 1.6, 0)
	_core_mesh.material_override = WB.mat(Color(0.65, 1.0, 0.45), 0.0, 0.4,
		Color(0.45, 1.0, 0.3), 3.2)
	_core_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_core_mesh)

	var light := OmniLight3D.new()
	light.light_color = Color(0.6, 1.0, 0.4)
	light.light_energy = 2.4
	light.omni_range = radius * 2.0
	light.position = Vector3(0, 1.6, 0)
	add_child(light)

	if has_artifact:
		_artifact = Node3D.new()
		_artifact.name = "Artifact"
		_artifact.position = Vector3(0, 0.7, 0)
		add_child(_artifact)
		var gem := MeshInstance3D.new()
		var prism := CylinderMesh.new()
		prism.top_radius = 0.0
		prism.bottom_radius = 0.28
		prism.height = 0.7
		prism.radial_segments = 6
		gem.mesh = prism
		gem.material_override = WB.mat(Color(0.85, 1.0, 0.95), 0.2, 0.15,
			Color(0.5, 0.95, 1.0), 3.6)
		gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_artifact.add_child(gem)
		WB.label3d(_artifact, "АРТЕФАКТ", Vector3(0, 0.9, 0), Color(0.7, 1.0, 1.0), 30)

func _process(delta: float) -> void:
	# Только визуальная пульсация, 10 Гц достаточно.
	_pulse += delta
	if _pulse < 0.1:
		return
	_pulse = 0.0
	var t := Time.get_ticks_msec() / 1000.0
	if _core_mesh:
		var s := 1.0 + sin(t * 2.2) * 0.08
		_core_mesh.scale = Vector3(s, s, s)
	if _artifact:
		_artifact.rotation.y += 0.05
		_artifact.position.y = 0.7 + sin(t * 1.8) * 0.12

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player = body
		_inside = true
		GameState.log_msg("Вы вошли в радиационную аномалию! Счётчик Гейгера трещит.")

func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_inside = false
		_player = null

func _tick() -> void:
	if not is_inside_tree():
		return
	if _inside and _player and is_instance_valid(_player):
		var dist := _player.global_position.distance_to(global_position)
		# Ранг «Свободных сталкеров» расширяет зону предупреждения Гейгера.
		var warn := radius * 1.2 + FactionManager.bonus("geiger_range")
		var strength := clampf(1.0 - dist / warn, 0.2, 1.0)
		GameState.add_rads(rad_per_sec * strength)
		_geiger_accum += 1.0
		var interval := 0.35 if strength > 0.6 else 0.9
		if _geiger_accum >= interval:
			_geiger_accum = 0.0
			AudioDirector.play("geiger")
		SurvivalManager.set_rad_zone(true, 0.0)
	else:
		SurvivalManager.set_rad_zone(false)

func interact(player: Node3D) -> void:
	if _artifact == null:
		GameState.log_msg("Аномалия пуста — артефакт уже забрали.")
		return
	GameState.add_item("artifact", 1)
	GameState.add_item("circuits", 2)
	GameState.add_xp(30)
	QuestManager.register_artifact()
	StatsManager.register_artifact()
	FactionManager.register_daily("artifacts")
	ChronicleManager.log_event("first_artifact", "Артефакт «%s» добыт." % artifact_name)
	if PerkManager.has("circuits"):
		GameState.add_item("circuits", 1)
	FactionManager.add_rep("free_stalkers", 15)
	AudioDirector.play("loot")
	GameState.log_msg("Артефакт «%s» добыт! (+2 электроники)" % artifact_name)
	_artifact.queue_free()
	_artifact = null
