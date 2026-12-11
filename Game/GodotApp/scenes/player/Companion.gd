extends CharacterBody3D

const REG := preload("res://core/Registry.gd")

## Напарник (Log Horizon: «питомец» гильдии). Идёт следом, стреляет по врагам
## и прячется в транспорте. Экономия CPU: поиск игрока и цели — раз в 0.5 с,
## стрельба — по таймеру, без _process.

signal companion_down
signal companion_revived

const WB := preload("res://core/WorldBuilder.gd")
const FX := preload("res://core/Fx.gd")

@export var follow_distance: float = 3.2
@export var max_hp: float = 120.0
@export var fire_interval: float = 1.6
@export var attack_range: float = 14.0

var squad_id: String = "scribe"
var command_mode: String = "follow"
var hp: float = 120.0
var down: bool = false
var _player: Node3D = null
var _target: Node3D = null
var _fire_cd: float = 0.0
var _retry: float = 0.0
var _anim_time: float = 0.0
var _cast_anim: float = 0.0
var _body: Node3D
var _leg_left: Node3D
var _leg_right: Node3D
var _arm_left: Node3D
var _arm_right: Node3D
var _label: Label3D
var gravity: float = 22.0

func _ready() -> void:
	add_to_group("companion")
	WB.mark_build_blocker(self)
	command_mode = GuildManager._squad_order(squad_id)
	hp = max_hp
	_build_body()
	_find_player()
	var saved_vitals := GuildManager._squad_vitals(squad_id)
	if not saved_vitals.is_empty():
		restore_squad_vitals(saved_vitals)
	call_deferred("_register")

func set_command_mode(mode: String) -> void:
	if mode not in GuildManager.SQUAD_ORDERS:
		return
	command_mode = mode
	_target = null

func squad_status_text() -> String:
	if down:
		return ""
	if command_mode == "passive":
		return "ПАССИВНЫЙ ПРИКАЗ"
	return "ЗАКЛИНАНИЕ · ГОТОВО" if _fire_cd <= 0.0 \
		else "ЗАКЛИНАНИЕ · %d с" % ceili(_fire_cd)

func squad_ability_cooldown_ratio() -> float:
	if down or command_mode == "passive":
		return 0.0
	return clampf(_fire_cd / maxf(0.01, fire_interval), 0.0, 1.0)

func restore_squad_vitals(state: Dictionary) -> void:
	var hp_ratio := clampf(float(state.get("hp_ratio", 1.0)), 0.0, 1.0)
	down = bool(state.get("down", false)) or hp_ratio <= 0.0
	hp = 0.0 if down else max_hp * hp_ratio
	if _body:
		_body.rotation.z = PI * 0.45 if down else 0.0
	if _label:
		_label.text = "ПИСЕЦ (тяжело ранен)" if down else "ПИСЕЦ"
		_label.modulate = Color(1.0, 0.45, 0.4) if down else Color(0.7, 0.9, 1.0)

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
	_leg_left = Node3D.new()
	_leg_left.position = Vector3(-0.14, 0.8, 0)
	_body.add_child(_leg_left)
	WB.mesh_node(_leg_left, WB.box_mesh(Vector3(0.13, 0.72, 0.14)), Vector3(0, -0.36, 0),
		WB.mat(robe.darkened(0.28)))
	_leg_right = Node3D.new()
	_leg_right.position = Vector3(0.14, 0.8, 0)
	_body.add_child(_leg_right)
	WB.mesh_node(_leg_right, WB.box_mesh(Vector3(0.13, 0.72, 0.14)), Vector3(0, -0.36, 0),
		WB.mat(robe.darkened(0.28)))
	_arm_left = Node3D.new()
	_arm_left.position = Vector3(-0.3, 1.35, 0)
	_body.add_child(_arm_left)
	WB.mesh_node(_arm_left, WB.box_mesh(Vector3(0.13, 0.52, 0.14)), Vector3(0, -0.24, 0),
		WB.mat(robe))
	_arm_right = Node3D.new()
	_arm_right.position = Vector3(0.3, 1.35, 0)
	_body.add_child(_arm_right)
	WB.mesh_node(_arm_right, WB.box_mesh(Vector3(0.13, 0.52, 0.14)), Vector3(0, -0.24, 0),
		WB.mat(robe))
	# Посох закреплён в руке и качается вместе с анимацией заклинания.
	WB.mesh_node(_arm_right, WB.cyl_mesh(0.04, 1.7, 6), Vector3(0, -0.3, 0.1),
		WB.mat(Color(0.28, 0.2, 0.14)))
	WB.mesh_node(_arm_right, WB.sphere_mesh(0.1, 6, 4), Vector3(0, 0.6, 0.1),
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

func _formation_position() -> Vector3:
	var right := _player.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	var back := _player.global_transform.basis.z
	back.y = 0.0
	back = back.normalized()
	return _player.global_position + right * 1.25 + back * 3.6 + Vector3.UP * 0.12

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	_retry -= delta
	if _retry <= 0.0:
		_retry = 0.5
		_find_player()
		_target = _pick_target()
	if down:
		if GameState.active_vehicle != null and is_instance_valid(GameState.active_vehicle):
			global_position = GameState.active_vehicle.global_position + Vector3(0.6, 0.3, 0.6)
			visible = false
		else:
			visible = true
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return
	if _player == null or not is_instance_valid(_player):
		if GameState.active_vehicle == null or not is_instance_valid(GameState.active_vehicle):
			visible = true
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return
	if GameState.active_vehicle != null and is_instance_valid(GameState.active_vehicle):
		# В транспорте напарник «внутри» машины.
		global_position = GameState.active_vehicle.global_position + Vector3(0.6, 0.3, 0.6)
		visible = false
		move_and_slide()
		return
	visible = true

	var formation_target := _formation_position()
	var to_formation := formation_target - global_position
	to_formation.y = 0.0
	var formation_distance := to_formation.length()
	if command_mode == "hold":
		velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
	elif formation_distance > 22.0:
		# Мягкий телепорт в свою точку строя: Писец не пропадает за препятствиями.
		global_position = formation_target
		velocity.x = 0.0
		velocity.z = 0.0
		_face(to_formation.normalized())
	elif formation_distance > follow_distance:
		var dir := to_formation.normalized()
		var spd := clampf(7.0 * (formation_distance - follow_distance) / 2.0, 1.2, 7.5)
		velocity.x = dir.x * spd
		velocity.z = dir.z * spd
		_face(dir)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)

	_fire_cd = maxf(0.0, _fire_cd - delta)
	if _target and is_instance_valid(_target):
		var to_target := _target.global_position - global_position
		to_target.y = 0.0
		if to_target.length() <= attack_range:
			_face(to_target.normalized())
			if _fire_cd <= 0.0:
				_fire_cd = fire_interval
				_cast_spell(_target)
	move_and_slide()
	_animate_body(delta)

func _face(direction: Vector3) -> void:
	if _body and direction.length() > 0.01:
		var target_yaw := atan2(direction.x, direction.z)
		_body.rotation.y = lerp_angle(_body.rotation.y, target_yaw, 0.22)

func _animate_body(delta: float) -> void:
	if _body == null:
		return
	_anim_time += delta
	_cast_anim = maxf(0.0, _cast_anim - delta * 2.5)
	var moving := clampf(Vector2(velocity.x, velocity.z).length() / 7.5, 0.0, 1.0)
	_body.position.y = absf(sin(_anim_time * 7.5)) * 0.04 * moving \
		+ sin(_anim_time * 1.8) * 0.015
	_body.rotation.x = lerp_angle(_body.rotation.x, -_cast_anim * 0.24, delta * 7.0)
	var gait := sin(_anim_time * 8.5) * moving * 0.48
	_leg_left.rotation.x = gait
	_leg_right.rotation.x = -gait
	_arm_left.rotation.x = -gait * 0.5
	_arm_right.rotation.x = gait * 0.5 - _cast_anim * 0.85

func _pick_target() -> Node3D:
	if command_mode == "passive":
		return null
	var best: Node3D = null
	var best_dist := attack_range
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.is_queued_for_deletion() or float(e.get("hp")) <= 0.0:
			continue
		var d := global_position.distance_to((e as Node3D).global_position)
		if d < best_dist:
			best_dist = d
			best = e as Node3D
	return best

func _cast_spell(target: Node3D) -> void:
	_cast_anim = 1.0
	var dmg := 10.0 + float(GameState.level) * 2.0
	if FactionManager.bonus("companion_help") > 0.0:
		dmg *= 1.35
	if ProfessionManager.has_spec_bonus("weapon_dmg"):
		dmg *= 1.1
	if target.has_method("take_damage"):
		target.take_damage(dmg, "torso", 12.0, "magic", "magic")
	AudioDirector.play("shot")

func heal(amount: float) -> void:
	if down:
		return
	hp = minf(max_hp, hp + maxf(0.0, amount))
	GuildManager._record_squad_vitals(squad_id, hp / maxf(1.0, max_hp), false)

func hit_surface() -> String:
	return "flesh"

func take_damage(amount: float, damage_type: String = "physical",
		source_type: String = "") -> void:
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
		GuildManager._record_squad_vitals(squad_id, 0.0, true)
		GameState.log_msg("Напарник тяжело ранен! Подойдите и нажмите ДЕЙСТВИЕ.")
		companion_down.emit()
	else:
		GuildManager._record_squad_vitals(squad_id, hp / maxf(1.0, max_hp), false)
	FX.hit_impact(get_tree(), get_parent() as Node3D,
		global_position + Vector3.UP * 0.9, hit_surface(), damage_type, source_type)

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
	GuildManager._record_squad_vitals(squad_id, hp / maxf(1.0, max_hp), false)
	GameState.log_msg("Напарник поднят на ноги.")
	AudioDirector.play("ui")
	companion_revived.emit()

func interact(_player_node: Node3D) -> void:
	if down:
		revive()
	else:
		GameState.log_msg("Писец: «Я прикрою спину, командир».")
