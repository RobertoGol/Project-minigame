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
const FX := preload("res://core/Fx.gd")

@export var ally_id: String = "naotsugu"
@export var role: String = "tank"
@export var max_hp: float = 140.0
@export var move_speed: float = 4.6
@export var attack_range: float = 2.4
@export var attack_damage: float = 14.0
@export var follow_distance: float = 2.8
@export var gravity: float = 22.0

var command_mode: String = "follow"
var hp: float = 100.0
var down: bool = false
var _player: Node3D = null
var _target: Node3D = null
var _retry: float = 0.0
var _heal_cd: float = 0.0
var _atk_cd: float = 0.0
var _taunt_cd: float = 0.0
var _anim_time: float = 0.0
var _attack_anim: float = 0.0
var _body: Node3D
var _leg_left: Node3D
var _leg_right: Node3D
var _arm_left: Node3D
var _arm_right: Node3D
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
	WB.mark_build_blocker(self)
	command_mode = GuildManager._squad_order(ally_id)
	var stats: Dictionary = ROLE_STATS.get(role, ROLE_STATS["dd"])
	max_hp = float(stats["hp"])
	hp = max_hp
	attack_damage = float(stats["dmg"])
	attack_range = float(stats["range"])
	move_speed = float(stats["speed"])
	_build_body()
	_find_player()
	var saved_vitals := GuildManager._squad_vitals(ally_id)
	if not saved_vitals.is_empty():
		restore_squad_vitals(saved_vitals)
	GameState.log_msg("В отряд встал(а) %s" % _name_of())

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
	var ability := "УДАР"
	var cooldown := _atk_cd
	match role:
		"tank":
			ability = "ПРОВОКАЦИЯ"
			cooldown = _taunt_cd
		"healer":
			ability = "ЛЕЧЕНИЕ"
			cooldown = _heal_cd
		"support":
			ability = "ЗАМЕДЛЕНИЕ"
			cooldown = _heal_cd
	return "%s · ГОТОВО" % ability if cooldown <= 0.0 \
		else "%s · %d с" % [ability, ceili(cooldown)]

func squad_ability_cooldown_ratio() -> float:
	if down or command_mode == "passive":
		return 0.0
	var remaining := _atk_cd
	var duration := 1.3
	match role:
		"tank":
			remaining = _taunt_cd
			duration = 4.5
		"healer":
			remaining = _heal_cd
			duration = 3.0
		"support":
			remaining = _heal_cd
			duration = 4.0
		"dd":
			duration = 0.9
	return clampf(remaining / duration, 0.0, 1.0)

func restore_squad_vitals(state: Dictionary) -> void:
	var hp_ratio := clampf(float(state.get("hp_ratio", 1.0)), 0.0, 1.0)
	down = bool(state.get("down", false)) or hp_ratio <= 0.0
	hp = 0.0 if down else max_hp * hp_ratio
	if _body:
		_body.rotation.z = PI * 0.45 if down else 0.0
	if _label:
		_label.text = _short_name() + " (пал)" if down else _short_name()
		_label.modulate = Color(1.0, 0.5, 0.45) if down else Color(0.85, 0.95, 0.85)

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
	_leg_left = Node3D.new()
	_leg_left.position = Vector3(-0.15, 0.8, 0)
	_body.add_child(_leg_left)
	WB.mesh_node(_leg_left, WB.box_mesh(Vector3(0.14, 0.8, 0.14)), Vector3(0, -0.4, 0),
		WB.mat(color.darkened(0.3)))
	_leg_right = Node3D.new()
	_leg_right.position = Vector3(0.15, 0.8, 0)
	_body.add_child(_leg_right)
	WB.mesh_node(_leg_right, WB.box_mesh(Vector3(0.14, 0.8, 0.14)), Vector3(0, -0.4, 0),
		WB.mat(color.darkened(0.3)))
	_arm_left = Node3D.new()
	_arm_left.position = Vector3(-0.3, 1.35, 0)
	_body.add_child(_arm_left)
	WB.mesh_node(_arm_left, WB.box_mesh(Vector3(0.13, 0.55, 0.14)), Vector3(0, -0.25, 0),
		WB.mat(color.darkened(0.22)))
	_arm_right = Node3D.new()
	_arm_right.position = Vector3(0.3, 1.35, 0)
	_body.add_child(_arm_right)
	WB.mesh_node(_arm_right, WB.box_mesh(Vector3(0.13, 0.55, 0.14)), Vector3(0, -0.25, 0),
		WB.mat(color.darkened(0.22)))
	match role:
		"tank":
			WB.mesh_node(_arm_left, WB.box_mesh(Vector3(0.72, 0.62, 0.10)),
				Vector3(0.30, -0.30, 0.28),
				WB.mat(Color(0.46, 0.50, 0.44), 0.7, 0.35))
			for sx in [-0.28, 0.28]:
				WB.mesh_node(_body, WB.sphere_mesh(0.14, 6, 4), Vector3(sx, 1.28, 0),
					WB.mat(Color(0.50, 0.52, 0.46), 0.8, 0.3))
		"dd":
			for sx in [-0.26, 0.26]:
				var side := float(sx)
				var hand: Node3D = _arm_left if side < 0.0 else _arm_right
				var local_x := side + 0.3 if side < 0.0 else side - 0.3
				var blade := WB.mesh_node(hand, WB.box_mesh(Vector3(0.05, 0.62, 0.05)),
					Vector3(local_x, -0.35, 0.16), WB.mat(Color(0.78, 0.80, 0.86), 0.9, 0.2))
				blade.rotation.x = 0.35
		"healer":
			WB.mesh_node(_arm_right, WB.cyl_mesh(0.035, 1.5, 6), Vector3(-0.04, -0.35, 0.1),
				WB.mat(Color(0.42, 0.30, 0.18)))
			WB.mesh_node(_arm_right, WB.sphere_mesh(0.1, 6, 4), Vector3(-0.04, 0.45, 0.1),
				WB.mat(Color(0.6, 1.0, 0.7), 0.0, 0.3, Color(0.4, 1.0, 0.6), 2.6))
		"support":
			WB.mesh_node(_arm_right, WB.cyl_mesh(0.035, 1.4, 6), Vector3(-0.06, -0.35, 0.1),
				WB.mat(Color(0.28, 0.26, 0.20)))
			WB.mesh_node(_arm_right, WB.sphere_mesh(0.09, 6, 4), Vector3(-0.06, 0.37, 0.1),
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

func _formation_position() -> Vector3:
	var right := _player.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	var back := _player.global_transform.basis.z
	back.y = 0.0
	back = back.normalized()
	var member_ids := GuildManager.party_member_ids()
	var count := maxi(member_ids.size(), 1)
	var slot := maxi(member_ids.find(ally_id), 0)
	var row := int(slot / 3)
	var row_count := mini(3, count - row * 3)
	var column := slot % 3
	var side := float(column) - float(row_count - 1) * 0.5
	var lateral_offset := right * side * 1.5
	var rear_offset := back * (3.4 + float(row) * 1.35) + Vector3.UP * 0.12
	return _player.global_position + lateral_offset + rear_offset

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	_retry -= delta
	if _retry <= 0.0:
		_retry = 0.5
		if not is_instance_valid(_player):
			_find_player()
		_target = _pick_target()
	if down:
		if GameState.active_vehicle != null and is_instance_valid(GameState.active_vehicle):
			var down_slot := maxi(GuildManager.members.find(ally_id), 0)
			var down_angle := TAU * float(down_slot) \
				/ maxf(1.0, float(GuildManager.members.size()))
			global_position = GameState.active_vehicle.global_position \
				+ Vector3(cos(down_angle), 0.35, sin(down_angle)) * 1.15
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
		var slot := maxi(GuildManager.members.find(ally_id), 0)
		var angle := TAU * float(slot) / maxf(1.0, float(GuildManager.members.size()))
		global_position = GameState.active_vehicle.global_position \
			+ Vector3(cos(angle), 0.35, sin(angle)) * 1.15
		visible = false
		move_and_slide()
		return
	visible = true

	_heal_cd = maxf(0.0, _heal_cd - delta)
	_atk_cd = maxf(0.0, _atk_cd - delta)
	_taunt_cd = maxf(0.0, _taunt_cd - delta)
	if role == "healer" and _heal_cd <= 0.0:
		_heal_cd = 3.0
		_try_heal()
	elif role == "support" and _target and is_instance_valid(_target) and _heal_cd <= 0.0:
		_heal_cd = 4.0
		_slow_target()
	if role == "tank" and _taunt_cd <= 0.0 and _target \
			and is_instance_valid(_target) and _target.has_method("taunt"):
		if global_position.distance_to(_target.global_position) <= 7.0:
			_target.call("taunt", self, 3.5)
			var fx_parent := get_parent() as Node3D
			if fx_parent:
				FX.hit_sparks(get_tree(), fx_parent,
					_target.global_position + Vector3.UP * 0.9, Color(1.0, 0.55, 0.22), 7)
			_taunt_cd = 4.5

	var formation_target := _formation_position()
	var to_formation := formation_target - global_position
	to_formation.y = 0.0
	var formation_distance := to_formation.length()
	if formation_distance > 24.0 and command_mode != "hold":
		global_position = formation_target
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		_animate_body(delta)
		return

	if command_mode == "hold":
		velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
		if _target and is_instance_valid(_target) and role != "healer":
			var hold_dist := global_position.distance_to(_target.global_position)
			if hold_dist <= attack_range:
				_attack(_target)
	elif _target and is_instance_valid(_target):
		var to_target := _target.global_position - global_position
		to_target.y = 0.0
		var tdist := to_target.length()
		if role == "healer":
			if formation_distance > follow_distance:
				var support_dir := to_formation.normalized()
				var support_speed := clampf(
					move_speed * (formation_distance - follow_distance) * 0.5, 1.0, move_speed)
				velocity.x = support_dir.x * support_speed
				velocity.z = support_dir.z * support_speed
				_face(support_dir)
			else:
				velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
				velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
		elif tdist <= attack_range:
			velocity.x = 0.0
			velocity.z = 0.0
			_attack(_target)
		else:
			var dir := to_target.normalized()
			if role == "dd":
				var flank_sign := -1.0 if ally_id == "akatsuki" else 1.0
				var tangent := dir.cross(Vector3.UP) * flank_sign
				dir = (dir + tangent * 0.35).normalized()
			velocity.x = dir.x * move_speed
			velocity.z = dir.z * move_speed
			_face(dir)
	elif formation_distance > follow_distance:
		var dir := to_formation.normalized()
		var spd := clampf(move_speed * (formation_distance - follow_distance) * 0.5,
			1.0, move_speed)
		velocity.x = dir.x * spd
		velocity.z = dir.z * spd
		_face(dir)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
	move_and_slide()
	_animate_body(delta)

func _animate_body(delta: float) -> void:
	if _body == null:
		return
	_anim_time += delta
	_attack_anim = maxf(0.0, _attack_anim - delta * 3.0)
	var moving := clampf(Vector2(velocity.x, velocity.z).length() / maxf(1.0, move_speed),
		0.0, 1.0)
	_body.position.y = absf(sin(_anim_time * 8.0)) * 0.045 * moving \
		+ sin(_anim_time * 2.0) * 0.012
	var lean := clampf(-velocity.x / maxf(1.0, move_speed) * 0.1, -0.1, 0.1)
	var gait := sin(_anim_time * 9.0) * moving * 0.55
	_body.rotation.x = lerp_angle(_body.rotation.x, -_attack_anim * 0.2, delta * 8.0)
	_body.rotation.z = lerp_angle(_body.rotation.z, lean, delta * 7.0)
	_leg_left.rotation.x = gait
	_leg_right.rotation.x = -gait
	var offhand_attack := -_attack_anim * 0.5 if role == "dd" else 0.0
	_arm_left.rotation.x = -gait * 0.55 + offhand_attack
	_arm_right.rotation.x = gait * 0.55 - _attack_anim * 0.9

func _face(dir: Vector3) -> void:
	if _body and dir.length() > 0.01:
		_body.rotation.y = lerp_angle(_body.rotation.y, atan2(dir.x, dir.z), 0.2)

func _attack(target: Node3D) -> void:
	if _atk_cd > 0.0:
		return
	_atk_cd = 0.9 if role == "dd" else 1.3
	_attack_anim = 1.0
	var dmg := attack_damage + float(GameState.level) * 1.5
	if GuildManager.has_member("shiroe"):
		dmg *= 1.10
	if target.has_method("take_damage"):
		# Лекари гильдии бьют магией, бойцы — сталью.
		var dtype := "magic" if role == "healer" else "heavy"
		var source := "magic" if role == "healer" else "melee"
		target.take_damage(dmg, "torso", 20.0, dtype, source)
	AudioDirector.play("shot")

func _pick_target() -> Node3D:
	if command_mode == "passive":
		return null
	var best: Node3D = null
	var best_d := 18.0
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.is_queued_for_deletion() or float(e.get("hp")) <= 0.0:
			continue
		var d := global_position.distance_to((e as Node3D).global_position)
		if d < best_d:
			best_d = d
			best = e as Node3D
	return best

func _try_heal() -> void:
	var best_node: Node = null
	var player_distance := global_position.distance_to(_player.global_position)
	var best_ratio := GameState.hp / maxf(1.0, GameState.effective_max_hp()) \
		if player_distance <= 12.0 else 1.0
	for group_name in ["ally", "companion"]:
		for member in get_tree().get_nodes_in_group(group_name):
			if not is_instance_valid(member) or bool(member.get("down")) \
					or not member.has_method("heal"):
				continue
			var friend := member as Node3D
			if global_position.distance_to(friend.global_position) > 12.0:
				continue
			var friend_ratio := float(member.get("hp")) / maxf(1.0, float(member.get("max_hp")))
			if friend_ratio < best_ratio:
				best_ratio = friend_ratio
				best_node = member
	if best_ratio >= 0.9:
		return
	var amount := 18.0 * (1.0 + GuildManager.building_bonus("heal"))
	var heal_position := _player.global_position + Vector3.UP * 0.9
	if best_node:
		best_node.heal(amount)
		var friend := best_node as Node3D
		heal_position = friend.global_position + Vector3.UP * 0.9
		GameState.log_msg("%s лечит %s." % [_short_name(),
			String(best_node.call("_short_name")) if best_node.is_in_group("ally")
			else "Писца"])
	else:
		GameState.heal(amount)
		GameState.log_msg("%s подлечивает вас." % _short_name())
	var fx_parent := get_parent() as Node3D
	if fx_parent:
		FX.hit_sparks(get_tree(), fx_parent, heal_position, Color(0.48, 1.0, 0.62), 8)

func heal(amount: float) -> void:
	if down:
		return
	hp = minf(max_hp, hp + maxf(0.0, amount))
	GuildManager._record_squad_vitals(ally_id, hp / maxf(1.0, max_hp), false)

func _slow_target() -> void:
	if _target == null or not is_instance_valid(_target):
		return
	if _target.has_method("apply_slow"):
		_target.apply_slow(0.6, 2.5)
		var fx_parent := get_parent() as Node3D
		if fx_parent:
			FX.hit_sparks(get_tree(), fx_parent,
				_target.global_position + Vector3.UP * 0.9, Color(0.4, 0.75, 1.0), 6)

func hit_surface() -> String:
	return "armor" if role == "tank" else "flesh"

func take_damage(amount: float, damage_type: String = "physical",
		source_type: String = "") -> void:
	if down:
		return
	# Танк держит удар: -35% входящего урона.
	hp = maxf(0.0, hp - amount * (0.65 if role == "tank" else 1.0))
	if hp <= 0.0:
		_down()
	else:
		GuildManager._record_squad_vitals(ally_id, hp / maxf(1.0, max_hp), false)
	FX.hit_impact(get_tree(), get_parent() as Node3D,
		global_position + Vector3.UP * 0.9, hit_surface(), damage_type, source_type)

func _down() -> void:
	down = true
	velocity = Vector3.ZERO
	if _body:
		_body.rotation.z = PI * 0.45
	if _label:
		_label.text = _short_name() + " (пал)"
		_label.modulate = Color(1.0, 0.5, 0.45)
	GuildManager._record_squad_vitals(ally_id, 0.0, true)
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
	GuildManager._record_squad_vitals(ally_id, hp / maxf(1.0, max_hp), false)
	GameState.log_msg("%s снова в строю!" % _short_name())
	return true

func interact(_player_node: Node3D) -> void:
	if down:
		revive_with_stimpak()
	else:
		GameState.log_msg("%s: «Держись рядом, командир»." % _short_name())
