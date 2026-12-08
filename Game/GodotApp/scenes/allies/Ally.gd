extends CharacterBody3D

## Союзник-со-партиец из гильдии (Log Horizon): Наоцугу, Акацуки, Минори,
## Тэтора, Нянта. Держится рядом с игроком, бьёт врагов по роли:
##  * tank    — перетягивает агро и получает меньше урона;
##  * dd      — бьёт чаще и сильнее;
##  * healer  — лечит игрока и себя;
##  * support — замедляет врагов.
##
## Оптимизация: поиск цели/игрока — 2 раза в секунду, лечение — раз в 3 с,
## никакого _process.

const WB := preload("res://core/WorldBuilder.gd")

@export var ally_id: String = "naotsugu"
@export var role: String = "tank"
@export var max_hp: float = 140.0
@export var move_speed: float = 4.6
@export var attack_range: float = 2.4
@export var attack_damage: float = 14.0
@export var follow_distance: float = 2.8
@export var gravity: float = 22.0

var hp: float = 100.0
var down: bool = false
var _player: Node3D = null
var _target: Node3D = null
var _retry: float = 0.0
var _heal_cd: float = 0.0
var _atk_cd: float = 0.0
var _body: Node3D
var _label: Label3D

const ROLE_STATS := {
	"tank": {"hp": 180.0, "dmg": 11.0, "range": 2.6, "speed": 4.2},
	"dd": {"hp": 110.0, "dmg": 20.0, "range": 2.2, "speed": 5.2},
	"healer": {"hp": 95.0, "dmg": 7.0, "range": 8.0, "speed": 4.4},
	"support": {"hp": 100.0, "dmg": 9.0, "range": 9.0, "speed": 4.4},
}

const COLORS := {
	"naotsugu": Color(0.42, 0.40, 0.30),
	"akatsuki": Color(0.24, 0.22, 0.30),
	"minori": Color(0.62, 0.66, 0.72),
	"tetora": Color(0.66, 0.58, 0.36),
	"nyanta": Color(0.30, 0.34, 0.42),
}

func setup(id: String, ally_role: String) -> void:
	ally_id = id
	role = ally_role

func _ready() -> void:
	add_to_group("ally")
	add_to_group("interactable")
	var stats: Dictionary = ROLE_STATS.get(role, ROLE_STATS["dd"])
	max_hp = float(stats["hp"])
	hp = max_hp
	attack_damage = float(stats["dmg"])
	attack_range = float(stats["range"])
	move_speed = float(stats["speed"])
	_build_body()
	_find_player()
	GameState.log_msg("В отряд встал(а) %s" % _name_of())

func _name_of() -> String:
	for m in GuildManager.MEMBERS:
		if String(m["id"]) == ally_id:
			return "%s (%s)" % [String(m["name"]), String(m["class"])]
	return ally_id

func _build_body() -> void:
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	var color: Color = COLORS.get(ally_id, Color(0.5, 0.5, 0.5))
	WB.mesh_node(_body, WB.box_mesh(Vector3(0.44, 0.9, 0.32)), Vector3(0, 0.95, 0),
		WB.mat(color))
	WB.mesh_node(_body, WB.box_mesh(Vector3(0.28, 0.28, 0.28)), Vector3(0, 1.55, 0),
		WB.mat(Color(0.86, 0.68, 0.53)))
	WB.mesh_node(_body, WB.box_mesh(Vector3(0.34, 0.18, 0.34)), Vector3(0, 1.74, 0),
		WB.mat(color.darkened(0.35)))
	WB.mesh_node(_body, WB.box_mesh(Vector3(0.14, 0.8, 0.14)), Vector3(-0.15, 0.4, 0),
		WB.mat(color.darkened(0.3)))
	WB.mesh_node(_body, WB.box_mesh(Vector3(0.14, 0.8, 0.14)), Vector3(0.15, 0.4, 0),
		WB.mat(color.darkened(0.3)))
	match role:
		"tank":
			WB.mesh_node(_body, WB.box_mesh(Vector3(0.72, 0.62, 0.10)),
				Vector3(0, 1.05, 0.28), WB.mat(Color(0.46, 0.50, 0.44), 0.7, 0.35))
			for sx in [-0.28, 0.28]:
				WB.mesh_node(_body, WB.sphere_mesh(0.14, 6, 4), Vector3(sx, 1.28, 0),
					WB.mat(Color(0.50, 0.52, 0.46), 0.8, 0.3))
		"dd":
			for sx in [-0.26, 0.26]:
				var blade := WB.mesh_node(_body, WB.box_mesh(Vector3(0.05, 0.62, 0.05)),
					Vector3(sx, 1.0, 0.16), WB.mat(Color(0.78, 0.80, 0.86), 0.9, 0.2))
				blade.rotation.x = 0.35
		"healer":
			WB.mesh_node(_body, WB.cyl_mesh(0.035, 1.5, 6), Vector3(0.26, 1.0, 0.1),
				WB.mat(Color(0.42, 0.30, 0.18)))
			WB.mesh_node(_body, WB.sphere_mesh(0.1, 6, 4), Vector3(0.26, 1.8, 0.1),
				WB.mat(Color(0.6, 1.0, 0.7), 0.0, 0.3, Color(0.4, 1.0, 0.6), 2.6))
		"support":
			WB.mesh_node(_body, WB.cyl_mesh(0.035, 1.4, 6), Vector3(0.24, 1.0, 0.1),
				WB.mat(Color(0.28, 0.26, 0.20)))
			WB.mesh_node(_body, WB.sphere_mesh(0.09, 6, 4), Vector3(0.24, 1.72, 0.1),
				WB.mat(Color(0.9, 0.8, 0.4), 0.0, 0.3, Color(0.95, 0.8, 0.35), 2.4))
	if get_node_or_null("CollisionShape3D") == null:
		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		var shape := CapsuleShape3D.new()
		shape.radius = 0.32
		shape.height = 1.6
		cs.shape = shape
		cs.position = Vector3(0, 0.8, 0)
		add_child(cs)
	_label = WB.label3d(self, _short_name(), Vector3(0, 2.05, 0),
		Color(0.85, 0.95, 0.85), 26)
	_label.pixel_size = 0.009

func _short_name() -> String:
	for m in GuildManager.MEMBERS:
		if String(m["id"]) == ally_id:
			return String(m["name"])
	return ally_id

func _find_player() -> void:
	_player = get_tree().get_first_node_in_group("player") as Node3D

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	_retry -= delta
	if _retry <= 0.0:
		_retry = 0.5
		if not is_instance_valid(_player):
			_find_player()
		_target = _pick_target()
	if down or _player == null or not is_instance_valid(_player):
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	_heal_cd = maxf(0.0, _heal_cd - delta)
	_atk_cd = maxf(0.0, _atk_cd - delta)
	if role == "healer" and _heal_cd <= 0.0:
		_heal_cd = 3.0
		_try_heal()
	elif role == "support" and _target and _heal_cd <= 0.0:
		_heal_cd = 4.0
		_slow_target()

	var to_player := _player.global_position - global_position
	to_player.y = 0.0
	var pdist := to_player.length()
	if pdist > 24.0:
		global_position = _player.global_position + Vector3(1.4, 0.3, 1.4)
		move_and_slide()
		return

	if _target and is_instance_valid(_target):
		var to_target := _target.global_position - global_position
		to_target.y = 0.0
		var tdist := to_target.length()
		if tdist <= attack_range and role != "healer":
			velocity.x = 0.0
			velocity.z = 0.0
			_attack(_target)
		else:
			var dir := to_target.normalized()
			velocity.x = dir.x * move_speed
			velocity.z = dir.z * move_speed
			_face(dir)
	elif pdist > follow_distance:
		var dir := to_player.normalized()
		var spd := clampf(move_speed * (pdist - follow_distance) * 0.5, 1.0, move_speed)
		velocity.x = dir.x * spd
		velocity.z = dir.z * spd
		_face(dir)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
	move_and_slide()

func _face(dir: Vector3) -> void:
	if _body and dir.length() > 0.01:
		_body.rotation.y = lerp_angle(_body.rotation.y, atan2(dir.x, dir.z), 0.2)

func _attack(target: Node3D) -> void:
	if _atk_cd > 0.0:
		return
	_atk_cd = 0.9 if role == "dd" else 1.3
	var dmg := attack_damage + float(GameState.level) * 1.5
	if GuildManager.has_member("shiroe"):
		dmg *= 1.10
	if target.has_method("take_damage"):
		# Лекари гильдии бьют магией, бойцы — сталью.
		var dtype := "magic" if role == "healer" else "heavy"
		target.take_damage(dmg, "torso", 20.0, dtype)
	AudioDirector.play("shot")

func _pick_target() -> Node3D:
	var best: Node3D = null
	var best_d := 18.0
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		var d := global_position.distance_to((e as Node3D).global_position)
		if d < best_d:
			best_d = d
			best = e as Node3D
	return best

func _try_heal() -> void:
	if GameState.hp < GameState.effective_max_hp() * 0.55:
		GameState.heal(18.0)
		GameState.log_msg("%s подлечивает вас." % _short_name())
	elif hp < max_hp * 0.5:
		hp = minf(max_hp, hp + 20.0)

func _slow_target() -> void:
	if _target == null or not is_instance_valid(_target):
		return
	if _target.has_method("apply_slow"):
		_target.apply_slow(0.6, 2.5)

func take_damage(amount: float) -> void:
	if down:
		return
	# Танк держит удар: -35% входящего урона.
	hp = maxf(0.0, hp - amount * (0.65 if role == "tank" else 1.0))
	if hp <= 0.0:
		_down()

func _down() -> void:
	down = true
	velocity = Vector3.ZERO
	if _body:
		_body.rotation.z = PI * 0.45
	if _label:
		_label.text = _short_name() + " (пал)"
		_label.modulate = Color(1.0, 0.5, 0.45)
	GameState.log_msg("%s выведен(а) из боя. Подойдите и поднимите (1 стимпак)." % _short_name())

func revive_with_stimpak() -> bool:
	if not down:
		return false
	if int(GameState.inventory.get("stimpak", 0)) < 1:
		GameState.log_msg("Нужен стимпак, чтобы поднять %s." % _short_name())
		return false
	GameState.take_item("stimpak", 1)
	hp = max_hp * 0.7
	down = false
	if _body:
		_body.rotation.z = 0.0
	if _label:
		_label.text = _short_name()
		_label.modulate = Color(0.85, 0.95, 0.85)
	GameState.log_msg("%s снова в строю!" % _short_name())
	return true

func interact(_player_node: Node3D) -> void:
	if down:
		revive_with_stimpak()
	else:
		GameState.log_msg("%s: «Держись рядом, командир»." % _short_name())
