extends CharacterBody3D

const REG := preload("res://core/Registry.gd")

## Мутант-враг с простым преследованием (Log Horizon «enmity»-стиль).
## Типы: scorched, hound, supermutant, behemoth.
## Кэш игрока: 1 поиск в _ready и повторно раз в 2 секунды, а не каждый кадр.

signal died(enemy: Node3D)

@export_enum("scorched", "hound", "supermutant", "behemoth", "golem", "griffin", "assassin")
var enemy_id: String = "scorched"
@export var max_hp: float = 60.0
@export var move_speed: float = 3.0
@export var attack_damage: float = 8.0
@export var detect_range: float = 14.0
@export var scale_mult: float = 1.0
@export var is_boss: bool = false

var hp: float = 60.0
var aggro: float = 0.0
var stagger: float = 0.0
var gravity: float = 22.0
var _taunt_target: Node3D = null
var _taunt_time: float = 0.0
var _player: Node3D = null
var _retry: float = 0.0
var _attack_cd: float = 0.0
var _comp_check: float = 0.0
var _companion: Node3D = null
var slow_timer: float = 0.0
var slow_factor: float = 1.0
var burn_timer: float = 0.0
var burn_dps: float = 0.0
var _burn_tick: float = 0.0
var _anim_t: float = 0.0
var time_since_last_hit: float = 1.0
## Тактика: melee (обычный), slam (голем — удар по площади),
## dive (грифон — пикирует и держит высоту), circle (убийца — кружит за спиной).
var _style: String = "melee"
var _hover: float = 0.0
var _hover_now: float = 0.0
var _circle_dir: float = 1.0
var _body: Node3D
var _hp_label: Label3D
var _mesh_parts: Array[Node3D] = []

const WB := preload("res://core/WorldBuilder.gd")
const FX := preload("res://core/Fx.gd")

## Цвет «крови» каждого типа — искры попадания берут его, а не белый.
const HIT_COLOR := {
	"scorched": Color(0.9, 0.5, 0.25),
	"hound": Color(0.75, 0.2, 0.18),
	"supermutant": Color(0.5, 0.85, 0.4),
	"behemoth": Color(0.5, 0.85, 0.4),
	"golem": Color(0.6, 0.85, 1.0),
	"griffin": Color(0.95, 0.85, 0.45),
	"assassin": Color(0.85, 0.3, 0.55),
}

func _ready() -> void:
	WB.mark_build_blocker(self)
	add_to_group("enemies")
	# Сложность применяется до построения тела: HP/урон масштабируются один раз.
	max_hp *= DifficultyManager.enemy_hp_mult()
	attack_damage *= DifficultyManager.enemy_damage_mult()
	hp = max_hp
	_build_body()
	_find_player()
	_body.scale = Vector3.ONE * scale_mult

func _find_player() -> void:
	if is_instance_valid(_player):
		return
	_player = REG.node3d(get_tree(), "player")

func _build_body() -> void:
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	var tint := Color(0.52, 0.46, 0.36)
	match enemy_id:
		"scorched":
			tint = Color(0.46, 0.36, 0.28)
			WB.mesh_node(_body, WB.box_mesh(Vector3(0.5, 0.5, 0.3)), Vector3(0, 0.9, 0), WB.mat(tint))
			WB.mesh_node(_body, WB.box_mesh(Vector3(0.28, 0.28, 0.28)), Vector3(0, 1.35, 0), WB.mat(tint.darkened(0.15)))
			WB.mesh_node(_body, WB.box_mesh(Vector3(0.14, 0.78, 0.14)), Vector3(-0.16, 0.4, 0), WB.mat(tint.darkened(0.25)))
			WB.mesh_node(_body, WB.box_mesh(Vector3(0.14, 0.78, 0.14)), Vector3(0.16, 0.4, 0), WB.mat(tint.darkened(0.25)))
		"hound":
			move_speed = 4.6
			attack_damage = 6.0
			max_hp = maxf(max_hp, 40.0)
			hp = max_hp
			tint = Color(0.35, 0.28, 0.22)
			WB.mesh_node(_body, WB.box_mesh(Vector3(0.36, 0.36, 0.9)), Vector3(0, 0.52, 0), WB.mat(tint))
			WB.mesh_node(_body, WB.box_mesh(Vector3(0.28, 0.26, 0.34)), Vector3(0, 0.78, -0.5), WB.mat(tint.darkened(0.2)))
			for i in 4:
				WB.mesh_node(_body, WB.box_mesh(Vector3(0.1, 0.36, 0.1)),
					Vector3(0.14 if i % 2 == 0 else -0.14, 0.2, -0.3 if i < 2 else 0.3), WB.mat(tint.darkened(0.3)))
		"supermutant":
			move_speed = 2.6
			attack_damage = 14.0
			max_hp = maxf(max_hp, 120.0)
			hp = max_hp
			tint = Color(0.40, 0.50, 0.32)
			WB.mesh_node(_body, WB.box_mesh(Vector3(0.9, 0.9, 0.55)), Vector3(0, 1.2, 0), WB.mat(tint))
			WB.mesh_node(_body, WB.box_mesh(Vector3(0.4, 0.4, 0.4)), Vector3(0, 1.9, 0), WB.mat(tint.darkened(0.2)))
			WB.mesh_node(_body, WB.box_mesh(Vector3(0.24, 0.9, 0.24)), Vector3(-0.28, 0.5, 0), WB.mat(tint.darkened(0.3)))
			WB.mesh_node(_body, WB.box_mesh(Vector3(0.24, 0.9, 0.24)), Vector3(0.28, 0.5, 0), WB.mat(tint.darkened(0.3)))
			WB.mesh_node(_body, WB.box_mesh(Vector3(0.2, 0.8, 0.2)), Vector3(-0.6, 1.15, 0), WB.mat(tint.darkened(0.25)))
			WB.mesh_node(_body, WB.box_mesh(Vector3(0.2, 0.8, 0.2)), Vector3(0.6, 1.15, 0), WB.mat(tint.darkened(0.25)))
		"golem":
			# Голем Эльдореса: медленный, но очень прочный и бьёт по площади.
			_style = "slam"
			move_speed = 2.0
			attack_damage = 16.0
			max_hp = maxf(max_hp, 260.0)
			hp = max_hp
			tint = Color(0.44, 0.46, 0.50)
			WB.mesh_node(_body, WB.box_mesh(Vector3(1.0, 1.2, 0.8)), Vector3(0, 1.2, 0), WB.mat(tint))
			WB.mesh_node(_body, WB.box_mesh(Vector3(0.55, 0.5, 0.5)), Vector3(0, 2.0, 0), WB.mat(tint.darkened(0.15)))
			for side in [-1.0, 1.0]:
				WB.mesh_node(_body, WB.box_mesh(Vector3(0.34, 1.0, 0.34)), Vector3(side * 0.62, 1.1, 0), WB.mat(tint.darkened(0.25)))
				WB.mesh_node(_body, WB.box_mesh(Vector3(0.3, 0.9, 0.3)), Vector3(side * 0.36, 0.45, 0), WB.mat(tint.darkened(0.3)))
			WB.mesh_node(_body, WB.sphere_mesh(0.14, 6, 4), Vector3(0, 2.1, 0.28),
				WB.mat(Color(0.55, 0.85, 1.0), 0.0, 0.3, Color(0.4, 0.8, 1.0), 3.0))
		"griffin":
			# Грифон: летает, быстрый, атакует пикированием.
			_style = "dive"
			_hover = 1.15
			move_speed = 6.0
			attack_damage = 12.0
			max_hp = maxf(max_hp, 90.0)
			hp = max_hp
			tint = Color(0.62, 0.50, 0.32)
			WB.mesh_node(_body, WB.box_mesh(Vector3(0.5, 0.45, 1.0)), Vector3(0, 0.9, 0), WB.mat(tint))
			WB.mesh_node(_body, WB.box_mesh(Vector3(0.3, 0.3, 0.4)), Vector3(0, 1.1, -0.6), WB.mat(tint.darkened(0.2)))
			for side in [-1.0, 1.0]:
				var wing := WB.mesh_node(_body, WB.box_mesh(Vector3(1.1, 0.08, 0.6)),
					Vector3(side * 0.8, 1.15, 0), WB.mat(tint.lightened(0.1)))
				wing.rotation.z = side * 0.35
			WB.mesh_node(_body, WB.box_mesh(Vector3(0.12, 0.5, 0.12)), Vector3(0.16, 0.45, 0), WB.mat(tint.darkened(0.3)))
			WB.mesh_node(_body, WB.box_mesh(Vector3(0.12, 0.5, 0.12)), Vector3(-0.16, 0.45, 0), WB.mat(tint.darkened(0.3)))
		"assassin":
			_style = "circle"
			# «Убийца» из гильдии ПвП: скрытный, бьёт в спину.
			move_speed = 5.4
			attack_damage = 18.0
			max_hp = maxf(max_hp, 110.0)
			hp = max_hp
			detect_range = 20.0
			tint = Color(0.26, 0.24, 0.30)
			WB.mesh_node(_body, WB.box_mesh(Vector3(0.4, 0.95, 0.28)), Vector3(0, 0.95, 0), WB.mat(tint))
			WB.mesh_node(_body, WB.box_mesh(Vector3(0.26, 0.26, 0.26)), Vector3(0, 1.55, 0), WB.mat(Color(0.7, 0.55, 0.45)))
			WB.mesh_node(_body, WB.box_mesh(Vector3(0.36, 0.2, 0.36)), Vector3(0, 1.73, 0), WB.mat(tint.darkened(0.4)))
			for side in [-1.0, 1.0]:
				var dagger := WB.mesh_node(_body, WB.box_mesh(Vector3(0.04, 0.4, 0.04)),
					Vector3(side * 0.24, 1.0, 0.14), WB.mat(Color(0.8, 0.82, 0.9), 0.9, 0.2))
				dagger.rotation.x = 0.5
			WB.mesh_node(_body, WB.box_mesh(Vector3(0.5, 0.1, 0.4)), Vector3(0, 1.5, -0.02), WB.mat(tint.lightened(0.15)))
		"behemoth":
			is_boss = true
			move_speed = 2.2
			attack_damage = 22.0
			max_hp = maxf(max_hp, 420.0)
			hp = max_hp
			tint = Color(0.36, 0.48, 0.30)
			WB.mesh_node(_body, WB.box_mesh(Vector3(1.4, 1.4, 0.9)), Vector3(0, 1.8, 0), WB.mat(tint))
			WB.mesh_node(_body, WB.box_mesh(Vector3(0.6, 0.6, 0.6)), Vector3(0, 2.8, 0), WB.mat(tint.darkened(0.2)))
			for side in [-1.0, 1.0]:
				WB.mesh_node(_body, WB.box_mesh(Vector3(0.36, 1.3, 0.36)), Vector3(side * 0.42, 0.7, 0), WB.mat(tint.darkened(0.3)))
				WB.mesh_node(_body, WB.box_mesh(Vector3(0.3, 1.2, 0.3)), Vector3(side * 0.95, 1.7, 0), WB.mat(tint.darkened(0.25)))
			WB.mesh_node(_body, WB.cyl_mesh(0.12, 1.6, 6), Vector3(1.1, 2.4, 0.2), WB.mat(Color(0.25, 0.25, 0.25), 0.7, 0.4))

	# CharacterBody3D без CollisionShape3D проходит сквозь мир и не участвует
	# в запросах попадания. Размеры ниже охватывают торс, но не оружие/крылья.
	var radius := 0.32
	var height := 1.7
	match enemy_id:
		"hound":
			radius = 0.34
			height = 1.0
		"supermutant":
			radius = 0.56
			height = 2.2
		"golem":
			radius = 0.66
			height = 2.5
		"griffin":
			radius = 0.48
			height = 1.5
		"behemoth":
			radius = 0.9
			height = 3.2
	var body_scale := maxf(0.1, scale_mult)
	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius * body_scale
	capsule.height = maxf(height * body_scale, capsule.radius * 2.0)
	collision.shape = capsule
	var hover_offset := _hover * body_scale if enemy_id == "griffin" else 0.0
	collision.position = Vector3(0, height * body_scale * 0.5 + hover_offset, 0)
	add_child(collision)
	_hp_label = WB.label3d(self, "", Vector3(0, 2.1 * maxf(body_scale, 1.0), 0),
		Color(1.0, 0.55, 0.45) if not is_boss else Color(1.0, 0.80, 0.35))
	_refresh_hp_label()

func _label_text() -> String:
	return "%s  %d/%d" % [enemy_id.to_upper(), maxi(0, int(hp)), int(max_hp)]

func _refresh_hp_label() -> void:
	if _hp_label:
		_hp_label.text = "" if hp >= max_hp else _label_text()

func add_aggro(amount: float) -> void:
	aggro = maxf(0.0, aggro + amount)

func taunt(attacker: Node3D, duration: float = 3.2) -> void:
	if not is_instance_valid(attacker) or bool(attacker.get("down")):
		return
	_taunt_target = attacker
	_taunt_time = maxf(_taunt_time, duration)
	aggro = maxf(aggro, 20.0)

## Слабости (Log Horizon: у каждого монстра свой тип): голем уязвим к магии
## (посох/MP-оружие), грифон — к дальнему бою, «убийца» — к тяжёлому оружию.
func _weakness_mult(damage_type: String) -> float:
	match enemy_id:
		"golem":
			if damage_type == "magic":
				return 1.6
			if damage_type == "physical":
				return 0.8
		"griffin":
			if damage_type in ["arrow", "bullet"]:
				return 1.4
		"assassin":
			if damage_type in ["heavy", "magic"]:
				return 1.35
		"scorched":
			if damage_type == "fire":
				return 1.3
	return 1.0

func take_damage(amount: float, part: String = "torso", aggro_gain: float = 20.0,
		damage_type: String = "physical") -> void:
	if name == "GameplayKillProbe":
		print("[GameplayTest] take_damage entered: hp=%.1f part=%s" % [hp, part])
	if hp <= 0.0 or is_queued_for_deletion():
		return
	var dmg := amount * _weakness_mult(damage_type)
	if part == "head":
		dmg *= 1.5
	hp -= dmg
	if name == "GameplayKillProbe":
		print("[GameplayTest] damage applied: hp=%.1f" % hp)
	_refresh_hp_label()
	if name == "GameplayKillProbe":
		print("[GameplayTest] hp label refreshed")
	var emit_hit_sparks := time_since_last_hit > 0.14
	if emit_hit_sparks:
		time_since_last_hit = 0.0
	aggro += aggro_gain
	stagger = minf(stagger + 0.12, 0.35)
	if hp <= 0.0:
		if name == "GameplayKillProbe":
			print("[GameplayTest] lethal branch: hp=%.1f in_tree=%s queued=%s" % [
				hp, str(is_inside_tree()), str(is_queued_for_deletion())])
		_die()
	# Preserve the hit spark on lethal hits too; gameplay/death state is committed first.
	if emit_hit_sparks:
		if name == "GameplayKillProbe":
			print("[GameplayTest] calling FX.hit_sparks")
		FX.hit_sparks(get_tree(), get_parent(), global_position + Vector3(0, 1.0, 0),
			HIT_COLOR.get(enemy_id, Color(1.0, 0.72, 0.30)),
			10 if damage_type != "physical" else 6)
		if name == "GameplayKillProbe":
			print("[GameplayTest] FX.hit_sparks returned")
	if name == "GameplayKillProbe":
		print("[GameplayTest] hit FX complete")

func _die() -> void:
	if name == "GameplayKillProbe":
		print("[GameplayTest] entered Enemy._die")
	GameState.register_kill()
	CodexManager.register_kill(enemy_id)
	QuestManager.register_kill(is_boss)
	StatsManager.register_kill(is_boss)
	FactionManager.register_daily("kills")
	ChronicleManager.log_event("first_boss" if is_boss else "first_kill",
		"Победа над боссом." if is_boss else "Первая победа в бою.")
	FactionManager.add_rep("vault76", 6 if not is_boss else 45)
	var scrap := randi_range(4, 8)
	if enemy_id == "golem":
		GameState.add_item("circuits", 2)
		scrap += 4
	elif enemy_id == "griffin":
		GameState.add_item("food", 1)
	elif enemy_id == "assassin":
		GameState.add_item("ammo", 8)
	if CodexManager.has_bonus("boss_loot") and is_boss:
		GameState.add_item("fusion_core", 1)
	GameState.add_item("scrap", scrap)
	GameState.log_msg("Мутант повержен: +%d хлама." % scrap)
	AudioDirector.play("loot")
	_spawn_loot()
	emit_signal("died", self)
	queue_free()
	if name == "GameplayKillProbe":
		print("[GameplayTest] death handler complete: queued=%s" % str(is_queued_for_deletion()))
	# Run cosmetic death FX only after rewards/signals/deletion are committed.
	FX.death_puff(get_tree(), get_parent(), global_position,
		HIT_COLOR.get(enemy_id, Color(0.55, 0.5, 0.42)), 14 if is_boss else 9)

func _spawn_loot() -> void:
	var scene: PackedScene = load("res://scenes/props/LootItem.tscn")
	if scene == null:
		return
	var loot := scene.instantiate() as Node3D
	loot.position = global_position + Vector3(0.4, 0.5, 0)
	loot.set("scrap_amount", randi_range(2, 5))
	loot.set("ammo_amount", randi_range(2, 6))
	get_parent().add_child(loot)

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	_tick_status_effects(delta)
	if hp <= 0.0 or is_queued_for_deletion():
		return

	_retry -= delta
	if _retry <= 0.0:
		_retry = 2.0
		_find_player()

	if _player == null or not is_instance_valid(_player):
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	stagger = maxf(0.0, stagger - delta)
	time_since_last_hit += delta
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_taunt_time = maxf(0.0, _taunt_time - delta)
	if _taunt_time <= 0.0 or not is_instance_valid(_taunt_target) \
			or bool(_taunt_target.get("down")) or not bool(_taunt_target.get("visible")):
		_taunt_target = null
		_taunt_time = 0.0

	var to_player := _player.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()
	# Акацуки в гильдии: скрытность работает с большего расстояния.
	var stealth_bonus := GuildManager.building_bonus("detect") \
		+ PerkManager.bonus("detect") * 10.0 + ProfessionManager.spec_value("stealth")
	var forced_taunt := _taunt_target != null and _taunt_time > 0.0
	var hidden := GameState.is_crouching and dist > detect_range * 0.55 + stealth_bonus \
		and not forced_taunt

	if dist < detect_range and not hidden:
		aggro = maxf(aggro, 8.0)

	var target_node: Node3D = _taunt_target if forced_taunt else _player
	if forced_taunt:
		to_player = _taunt_target.global_position - global_position
		to_player.y = 0.0
		dist = to_player.length()
	# Ссылку на напарника обновляем 4 раза/сек, а не каждый физический кадр.
	_comp_check -= delta
	if _comp_check <= 0.0:
		_comp_check = 0.25
		_companion = _find_intercept_target()
	if aggro > 0.0 and not hidden:
		# Напарник перехватывает агро, если он ближе и жив.
		var companion := _companion
		if not forced_taunt and companion and is_instance_valid(companion) \
				and not bool(companion.get("down")) and bool(companion.get("visible")):
			var cd := global_position.distance_to(companion.global_position)
			if cd < dist * 0.7 and cd < 6.0:
				target_node = companion
				to_player = companion.global_position - global_position
				to_player.y = 0.0
				dist = to_player.length()
		var dir := to_player.normalized()
		_body.rotation.y = lerp_angle(_body.rotation.y, atan2(dir.x, dir.z), 8.0 * delta)
		# Тактика по типу: голем идёт напрямик, грифон держит высоту,
		# убийца кружит сбоку, чтобы ударить в спину.
		if _style == "circle" and dist > 2.0 and dist < 9.0:
			dir = (dir + dir.cross(Vector3.UP) * _circle_dir * 0.9).normalized()
		var stop_dist := 2.0 * scale_mult
		if _style == "dive":
			stop_dist = 1.4
		if dist > stop_dist:
			var slow := slow_factor if slow_timer > 0.0 else 1.0
			var spd := move_speed * (0.35 if stagger > 0.0 else 1.0) * slow
			velocity.x = dir.x * spd
			velocity.z = dir.z * spd
		else:
			velocity.x = 0.0
			velocity.z = 0.0
			if _attack_cd <= 0.0:
				_attack_cd = 1.6 if not is_boss else 2.4
				if target_node != _player and target_node != null and target_node.has_method("take_damage"):
					target_node.take_damage(attack_damage)
					GameState.log_msg("Мутант атакует напарника!")
				else:
					_strike()
	else:
		velocity.x = move_toward(velocity.x, 0.0, 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 8.0 * delta)

	_animate(delta)
	move_and_slide()

## Замедление от союзника-саппорта или крио-оружия.
func apply_slow(factor: float, duration: float) -> void:
	slow_factor = minf(slow_factor, clampf(factor, 0.2, 1.0))
	slow_timer = maxf(slow_timer, duration)

## Горение: периодический урон, максимальный активный DPS, без частых нод/таймеров.
func apply_burn(dps: float, duration: float) -> void:
	burn_dps = maxf(burn_dps, maxf(0.0, dps))
	burn_timer = maxf(burn_timer, duration)

func _tick_status_effects(delta: float) -> void:
	slow_timer = maxf(0.0, slow_timer - delta)
	if slow_timer <= 0.0: slow_factor = 1.0
	burn_timer = maxf(0.0, burn_timer - delta)
	if burn_timer <= 0.0:
		burn_dps = 0.0
		_burn_tick = 0.0
		return
	_burn_tick += delta
	if _burn_tick >= 1.0:
		_burn_tick -= 1.0
		hp -= burn_dps
		_refresh_hp_label()
		if hp <= 0.0:
			_die()

## Ближайший живой союзник из отряда в радиусе 7 м.
func _find_intercept_target() -> Node3D:
	var target := REG.node3d(get_tree(), "companion")
	var ally := _closest_ally()
	if ally == null:
		return target
	if (target == null or not is_instance_valid(target) or target.is_queued_for_deletion()
			or bool(target.get("down"))
			or not bool(target.get("visible"))):
		return ally
	var ally_distance := global_position.distance_squared_to(ally.global_position)
	var target_distance := global_position.distance_squared_to(target.global_position)
	return ally if ally_distance < target_distance else target

func _closest_ally() -> Node3D:
	var best: Node3D = null
	var best_d := 7.0
	for a in get_tree().get_nodes_in_group("ally"):
		if (not is_instance_valid(a) or a.is_queued_for_deletion()
				or bool(a.get("down")) or not bool(a.get("visible"))):
			continue
		var d := global_position.distance_to((a as Node3D).global_position)
		if d < best_d:
			best_d = d
			best = a as Node3D
	return best

func _strike() -> void:
	var dmg := attack_damage
	# Голем бьёт по площади: задевает игрока и союзников рядом.
	if _style == "slam":
		var radius := 3.4
		if global_position.distance_to(_player.global_position) <= radius:
			GameState.damage_player(dmg)
			GameState.log_msg("Голем обрушивает кулак! HP: %d" % int(GameState.hp))
		for a in get_tree().get_nodes_in_group("ally"):
			if is_instance_valid(a) and not bool(a.get("down")) \
					and global_position.distance_to((a as Node3D).global_position) <= radius:
				a.take_damage(dmg * 0.6)
		FX.death_puff(get_tree(), get_parent(),
			global_position + Vector3(0, 0.1, 0), Color(0.6, 0.6, 0.62), 8)
		AudioDirector.play("hurt")
		return
	if is_boss:
		# Ударная волна: бьёт, если игрок в радиусе 4.2 м.
		var d := global_position.distance_to(_player.global_position)
		if d > 4.4:
			return
	if _style == "circle" and _is_behind_player():
		dmg *= 1.3   # удар в спину
		GameState.log_msg("Убийца бьёт в спину!")
	GameState.damage_player(dmg * (1.0 - 0.05 * float(GameState.equipment.get("armor_lvl", 1))))
	GameState.log_msg("Мутант атакует! HP: %d" % int(GameState.hp))

## Игрок смотрит вперёд осью -Z: если враг позади него, удар будет в спину.
func _is_behind_player() -> bool:
	if _player == null or not is_instance_valid(_player):
		return false
	var fwd: Vector3 = -(_player as Node3D).global_transform.basis.z
	var to_enemy := global_position - _player.global_position
	to_enemy.y = 0.0
	if to_enemy.length() < 0.1:
		return false
	return fwd.dot(to_enemy.normalized()) < -0.25

func _animate(delta: float) -> void:
	_anim_t += delta
	var moving := Vector2(velocity.x, velocity.z).length() > 0.3
	var bob := (sin(_anim_t * (9.0 if moving else 2.4)) * 0.06) if not is_boss else (sin(_anim_t * 3.0) * 0.04)
	# Грифон держит высоту плавно — полёт вместо «телепорта» вверх.
	if _style == "dive":
		_hover_now = lerpf(_hover_now, _hover, 3.0 * delta)
		_body.position.y = _hover_now + bob
	else:
		_body.position.y = bob
	if stagger > 0.0:
		_body.rotation.z = sin(_anim_t * 40.0) * 0.06
	else:
		_body.rotation.z = lerp_angle(_body.rotation.z, 0.0, 8.0 * delta)
