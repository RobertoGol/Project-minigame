extends CharacterBody3D

const REG := preload("res://core/Registry.gd")

## Напарник (Log Horizon: «питомец» гильдии). Идёт следом, стреляет по врагам
## и прячется в транспорте. Экономия CPU: поиск игрока и цели — раз в 0.5 с,
## стрельба — по таймеру, без _process.

signal companion_down
signal companion_revived

const WB := preload("res://core/WorldBuilder.gd")

@export var follow_distance: float = 3.2
@export var max_hp: float = 120.0
@export var fire_interval: float = 1.6
@export var attack_range: float = 14.0

var hp: float = 120.0
var down: bool = false
var _player: Node3D = null
var _target: Node3D = null
var _fire_cd: float = 0.0
var _retry: float = 0.0
var _body: Node3D
var _label: Label3D
var gravity: float = 22.0

func _ready() -> void:
	add_to_group("companion")
	hp = max_hp
	_build_body()
	_find_player()
	call_deferred("_register")

func _register() -> void:
	GameState.log_msg("Напарник «Писец» присоединился к вам.")

func _build_body() -> void:
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	var robe := Color(0.42, 0.38, 0.62)
	WB.mesh_node(_body, WB.box_mesh(Vector3(0.44, 0.9, 0.34)), Vector3(0, 0.95, 0), WB.mat(robe))
	WB.mesh_node(_body, WB.box_mesh(Vector3(0.3, 0.3, 0.3)), Vector3(0, 1.55, 0),
		WB.mat(Color(0.86, 0.68, 0.53)))
	WB.mesh_node(_body, WB.box_mesh(Vector3(0.36, 0.16, 0.36)), Vector3(0, 1.74, 0),
		WB.mat(robe.darkened(0.3)))
	WB.mesh_node(_body, WB.box_mesh(Vector3(0.34, 0.2, 0.34)), Vector3(0, 0.5, 0),
		WB.mat(robe.darkened(0.2)))
	# Посох
	WB.mesh_node(_body, WB.cyl_mesh(0.04, 1.7, 6), Vector3(0.32, 1.0, 0.1),
		WB.mat(Color(0.28, 0.2, 0.14)))
	WB.mesh_node(_body, WB.sphere_mesh(0.1, 6, 4), Vector3(0.32, 1.9, 0.1),
		WB.mat(Color(0.6, 0.85, 1.0), 0.0, 0.3, Color(0.4, 0.7, 1.0), 2.4))
	if get_node_or_null("CollisionShape3D") == null:
		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		var shape := CapsuleShape3D.new()
		shape.radius = 0.3
		shape.height = 1.6
		cs.shape = shape
		cs.position = Vector3(0, 0.8, 0)
		add_child(cs)
	_label = WB.label3d(self, "ПИСЕЦ", Vector3(0, 2.1, 0), Color(0.7, 0.9, 1.0), 30)
	_label.pixel_size = 0.01

func _find_player() -> void:
	_player = REG.node3d(get_tree(), "player")

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	_retry -= delta
	if _retry <= 0.0:
		_retry = 0.5
		_find_player()
		_target = _pick_target()
	if down:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return
	if _player == null or not is_instance_valid(_player):
		move_and_slide()
		return
	if GameState.active_vehicle != null:
		# В транспорте напарник «внутри» машины.
		global_position = GameState.active_vehicle.global_position + Vector3(0.6, 0.3, 0.6)
		visible = false
		move_and_slide()
		return
	visible = true

	var to_player := _player.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()
	if dist > 22.0:
		# Мягкий телепорт: никогда не теряется за текстурами.
		global_position = _player.global_position + Vector3(1.6, 0.4, 1.6)
	elif dist > follow_distance:
		var dir := to_player.normalized()
		var spd := clampf(7.0 * (dist - follow_distance) / 2.0, 1.2, 7.5)
		velocity.x = dir.x * spd
		velocity.z = dir.z * spd
	else:
		velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)

	_fire_cd = maxf(0.0, _fire_cd - delta)
	if _target and is_instance_valid(_target) and _fire_cd <= 0.0:
		var d := global_position.distance_to(_target.global_position)
		if d <= attack_range:
			_fire_cd = fire_interval
			_cast_spell(_target)
	move_and_slide()

func _pick_target() -> Node3D:
	var best: Node3D = null
	var best_dist := attack_range
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		var d := global_position.distance_to((e as Node3D).global_position)
		if d < best_dist:
			best_dist = d
			best = e as Node3D
	return best

func _cast_spell(target: Node3D) -> void:
	var dmg := 10.0 + float(GameState.level) * 2.0
	if FactionManager.bonus("companion_help") > 0.0:
		dmg *= 1.35
	if ProfessionManager.has_spec_bonus("weapon_dmg"):
		dmg *= 1.1
	if target.has_method("take_damage"):
		target.take_damage(dmg, "torso", 12.0, "magic")
	AudioDirector.play("shot")

func take_damage(amount: float) -> void:
	if down:
		return
	hp -= amount
	if hp <= 0.0:
		hp = 0.0
		down = true
		velocity = Vector3.ZERO
		_body.rotation.z = PI * 0.45
		if _label:
			_label.text = "ПИСЕЦ (тяжело ранен)"
			_label.modulate = Color(1.0, 0.45, 0.4)
		GameState.log_msg("Напарник тяжело ранен! Подойдите и нажмите ДЕЙСТВИЕ.")
		companion_down.emit()

func revive() -> void:
	if not down:
		GameState.log_msg("Напарник в порядке.")
		return
	if int(GameState.inventory.get("stimpak", 0)) < 1:
		GameState.log_msg("Нужен 1 стимпак, чтобы поднять напарника.")
		return
	GameState.take_item("stimpak", 1)
	hp = minf(max_hp, max_hp * (0.6 + PerkManager.bonus("companion")))
	down = false
	_body.rotation.z = 0.0
	if _label:
		_label.text = "ПИСЕЦ"
		_label.modulate = Color(0.7, 0.9, 1.0)
	GameState.log_msg("Напарник поднят на ноги.")
	AudioDirector.play("ui")
	companion_revived.emit()

func interact(_player_node: Node3D) -> void:
	if down:
		revive()
	else:
		GameState.log_msg("Писец: «Я прикрою спину, командир».")
