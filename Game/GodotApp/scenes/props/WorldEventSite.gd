extends Area3D

## Событие мира (как «публичное событие» в Fallout 76): точка, на которой
## появляется задача и награда.
##  * caravan_ambush — караван под обстрелом: зачистите мутантов;
##  * supply_cache  — ядерный чемоданчик: обыщите, но рядом радиоактивный фон;
##  * raid_portal   — «Портал рейда»: голем-страж и свита, награда — Древнее Знание;
##  * pvp_caravan   — караван ПвП-гильдии: убийцы охраняют груз крышек.
##
## Логика по таймеру 1 Гц и без _process: на телефоне событие стоит ровно
## один тик в секунду, пока игрок рядом.

const WB := preload("res://core/WorldBuilder.gd")

signal event_started(id: String)
signal event_finished(id: String)

@export var event_id: String = "caravan_ambush"
@export var radius: float = 9.0
@export var reward_caps: int = 120
@export var reward_xp: int = 150
@export var enemy_count: int = 3

var active: bool = false
var finished: bool = false
var _player: Node3D = null
var _label: Label3D
var _core: Node3D
var _spawned: Array[Node] = []

func _ready() -> void:
	add_to_group("world_event")
	add_to_group("interactable")
	if get_node_or_null("CollisionShape3D") == null:
		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		var shape := SphereShape3D.new()
		shape.radius = radius
		cs.shape = shape
		cs.position = Vector3(0, 1.0, 0)
		add_child(cs)
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)
	_build_visual()
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.autostart = true
	timer.timeout.connect(_tick)
	add_child(timer)

func _build_visual() -> void:
	var color := Color(0.55, 0.85, 1.0) if event_id == "caravan_ambush" \
		else Color(1.0, 0.75, 0.3)
	if event_id == "raid_portal":
		color = Color(0.65, 0.45, 1.0)
		# Каменная арка с рунным свечением — вход в рейд.
		WB.mesh_node(self, WB.box_mesh(Vector3(0.5, 2.6, 0.5)), Vector3(-1.2, 1.3, 0),
			WB.tex_mat("cobble", 1.5, Color(0.72, 0.72, 0.82), 0.9))
		WB.mesh_node(self, WB.box_mesh(Vector3(0.5, 2.6, 0.5)), Vector3(1.2, 1.3, 0),
			WB.tex_mat("cobble", 1.5, Color(0.72, 0.72, 0.82), 0.9))
		WB.mesh_node(self, WB.box_mesh(Vector3(2.9, 0.45, 0.5)), Vector3(0, 2.6, 0),
			WB.tex_mat("cobble", 1.5, Color(0.66, 0.66, 0.76), 0.9))
		_core = WB.mesh_node(self, WB.sphere_mesh(0.5, 8, 6), Vector3(0, 1.3, 0),
			WB.mat(color, 0.0, 0.3, color, 2.4))
	elif event_id == "pvp_caravan":
		color = Color(1.0, 0.45, 0.35)
		WB.mesh_node(self, WB.box_mesh(Vector3(2.0, 1.1, 3.2)), Vector3(0, 0.7, 0),
			WB.mat(Color(0.30, 0.22, 0.20)))
		WB.mesh_node(self, WB.box_mesh(Vector3(2.2, 0.2, 3.4)), Vector3(0, 1.4, 0),
			WB.mat(Color(0.55, 0.18, 0.16)))
		_core = WB.mesh_node(self, WB.box_mesh(Vector3(0.5, 0.4, 0.5)), Vector3(0, 1.7, 0),
			WB.mat(color, 0.0, 0.4, color, 2.0))
	elif event_id == "caravan_ambush":
		# Перевёрнутая повозка как ориентир.
		WB.mesh_node(self, WB.box_mesh(Vector3(2.2, 1.2, 3.6)), Vector3(0, 0.8, 0),
			WB.mat(Color(0.38, 0.30, 0.20)))
		WB.mesh_node(self, WB.cyl_mesh(0.55, 0.2, 10), Vector3(1.1, 0.35, 1.2),
			WB.mat(Color(0.22, 0.20, 0.18))).rotation.z = PI * 0.5
		WB.mesh_node(self, WB.cyl_mesh(0.55, 0.2, 10), Vector3(-1.1, 0.35, 1.2),
			WB.mat(Color(0.22, 0.20, 0.18))).rotation.z = PI * 0.5
	else:
		# Контейнер с мигалкой.
		WB.mesh_node(self, WB.box_mesh(Vector3(1.6, 1.0, 1.2)), Vector3(0, 0.5, 0),
			WB.mat(Color(0.30, 0.34, 0.28), 0.5, 0.4))
		_core = WB.mesh_node(self, WB.sphere_mesh(0.16, 6, 4), Vector3(0, 1.2, 0),
			WB.mat(color, 0.0, 0.4, color, 3.0))
		var light := OmniLight3D.new()
		light.light_color = color
		light.light_energy = 1.6
		light.omni_range = 7.0
		light.position = Vector3(0, 1.4, 0)
		add_child(light)
	_label = WB.label3d(self, _event_title(), Vector3(0, 2.4, 0), color, 34)
	_label.pixel_size = 0.011

func _event_title() -> String:
	match event_id:
		"caravan_ambush":
			return "КАРАВАН ПОД ОБСТРЕЛОМ"
		"supply_cache":
			return "ЯДЕРНЫЙ ЧЕМОДАНЧИК"
		"raid_portal":
			return "ПОРТАЛ РЕЙДА: ДРЕВНЕЕ ЗНАНИЕ"
		"pvp_caravan":
			return "КАРАВАН ПВП-ГИЛЬДИИ"
	return "СОБЫТИЕ"

func _on_enter(body: Node3D) -> void:
	if not body.is_in_group("player") or finished:
		return
	_player = body
	if not active:
		_start()

func _on_exit(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player = null

func _start() -> void:
	active = true
	if event_id == "caravan_ambush" or event_id == "raid_portal" or event_id == "pvp_caravan":
		_spawn_ambush()
	GameState.log_msg("СОБЫТИЕ: %s — %s" % [_event_title(), _goal_text()])
	AudioDirector.play("ui")
	event_started.emit(event_id)

func _spawn_ambush() -> void:
	var EnemyScript = load("res://scenes/enemies/Enemy.gd")
	# Состав стражи зависит от события: портал держит голем, караван — убийцы.
	var kinds: Array = ["scorched"]
	if event_id == "raid_portal":
		kinds = ["golem", "hound", "scorched"]
	elif event_id == "pvp_caravan":
		kinds = ["assassin", "assassin", "hound"]
	var total := enemy_count if event_id == "caravan_ambush" \
		else int(round(float(enemy_count) * DifficultyManager.enemy_count_mult()))
	for i in total:
		var enemy: Node3D = EnemyScript.new()
		enemy.set("enemy_id", kinds[i % kinds.size()])
		var ang := TAU * float(i) / float(total)
		enemy.position = Vector3(cos(ang) * 5.0, 0.3, sin(ang) * 5.0)
		add_child(enemy)
		_spawned.append(enemy)

func _goal_text() -> String:
	match event_id:
		"caravan_ambush":
			return "отбейте атаку мутантов"
		"raid_portal":
			return "победите стража портала и заберите знание"
		"pvp_caravan":
			return "отбейте караван у убийц и заберите крышки"
	return "обыщите контейнер и уйдите от фона"

func _tick() -> void:
	if finished or not active or not is_inside_tree():
		return
	if not is_instance_valid(_player):
		return
	if event_id == "caravan_ambush" or event_id == "raid_portal" or event_id == "pvp_caravan":
		var alive := 0
		for e in _spawned:
			if is_instance_valid(e) and not e.is_queued_for_deletion():
				alive += 1
		if alive == 0:
			_finish()
	elif event_id == "supply_cache":
		# Пассивная радиация рядом с контейнером, пока его не вскрыли.
		if _core != null:
			GameState.add_rads(0.8)
	# Пульсация ядра/рун — дешёвая анимация на 1 Гц вместо _process.
	if _core != null:
		var pulse := 1.0 + 0.12 * sin(float(Time.get_ticks_msec()) * 0.002)
		_core.scale = Vector3.ONE * pulse

func interact(_player_node: Node3D) -> void:
	if finished:
		GameState.log_msg("Событие уже завершено.")
		return
	if event_id != "caravan_ambush" and event_id != "raid_portal" and event_id != "pvp_caravan":
		_finish()
	else:
		GameState.log_msg("Сначала зачистите охрану: %s." % _goal_text())

func _finish() -> void:
	finished = true
	active = false
	QuestManager.register_world_event(event_id)
	var caps_bonus := 1.0 + PerkManager.bonus("trade") * 0.5
	var caps := int(round(float(reward_caps) * caps_bonus))
	GameState.add_gold(caps)
	GameState.add_xp(reward_xp)
	GameState.add_item("ammo", 12)
	# Разные события — разные награды и разная репутация.
	if event_id == "raid_portal":
		GameState.add_item("circuits", 6)
		GameState.add_xp(80)
		GuildManager.add_xp(60)
		FactionManager.add_rep("round_table", 30)
	elif event_id == "pvp_caravan":
		GameState.add_gold(80)
		FactionManager.add_rep("free_stalkers", 40)
	else:
		FactionManager.add_rep("free_stalkers", 25)
	GameState.log_msg("СОБЫТИЕ ЗАВЕРШЕНО: %s (+%d крышек, +%d XP)" % [
		_event_title(), caps, reward_xp])
	AudioDirector.play("levelup")
	if _label:
		_label.text = "ЗАВЕРШЕНО"
		_label.modulate = Color(0.6, 1.0, 0.6)
	FactionManager.register_daily("events")
	ChronicleManager.log_event("first_event", "Событие мира завершено: %s." % _event_title())
	event_finished.emit(event_id)
