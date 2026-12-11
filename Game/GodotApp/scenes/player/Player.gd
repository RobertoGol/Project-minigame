extends CharacterBody3D

const REG := preload("res://core/Registry.gd")
const FX := preload("res://core/Fx.gd")

## Игрок: 1-е / 3-е лицо, тач + клавиатура, весёлая мультяшная анимация.
##
## Оптимизация под Android 16:
##  * скелет собран из примитивов, обводки нет (экономия draw calls);
##  * _process выключен, вся логика — в _physics_process (30 Гц);
##  * модель в 1-м лице скрывается, в 3-м — включается без теней;
##  * анимации работают от velocity, без AnimationPlayer.

signal camera_mode_changed(first_person: bool)

const WB := preload("res://core/WorldBuilder.gd")
const WeaponModels := preload("res://core/WeaponModels.gd")
const INTERACTION_COLLISION_MASK := 0xFFFFFFFF ^ WB.BUILD_BLOCKER_LAYER

@export var walk_speed: float = 5.0
@export var run_speed: float = 8.6
@export var crouch_speed: float = 2.6
@export var jump_velocity: float = 7.4
@export var mouse_sensitivity: float = 0.22
@export var touch_sensitivity: float = 0.35
@export var third_person_dist: float = 3.6

var is_first_person: bool = false
var in_vehicle: bool = false
var jet_used: bool = false
var held_map: MeshInstance3D = null
var touch_move_vec: Vector2 = Vector2.ZERO
var touch_sprint: bool = false
var wants_fire: bool = false

var gravity: float = 22.0
var attack_cd: float = 0.0
var attack_anim: float = 0.0
var walk_phase: float = 0.0
var idle_phase: float = 0.0
var flash_timer: float = 0.0

var pivot: Node3D
var spring_arm: SpringArm3D
var camera: Camera3D
var visual: Node3D
var hips: Node3D
var torso: Node3D
var head: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var pack: MeshInstance3D
var weapon_visual_third: Node3D
var weapon_visual_first: Node3D
var interact_ray: RayCast3D
var interact_target: Node3D = null
var _pending_world_hit_fx: Array[Dictionary] = []

func _ready() -> void:
	add_to_group("player")
	WB.mark_build_blocker(self)
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	floor_snap_length = 0.4
	_build_rig()
	_build_camera()
	_apply_appearance()
	WeaponManager.weapon_changed.connect(_refresh_weapon_models)
	_refresh_weapon_models(WeaponManager.current)
	set_camera_mode(false)
	set_process(false)
	GameState.player_hit.connect(_on_hit)
	GameState.player_died.connect(_on_died)
	call_deferred("_register_quest")

func _register_quest() -> void:
	if is_inside_tree():
		GameState.register_enemy_total(get_tree().get_nodes_in_group("enemies").size())

# ---------------------------------------------------------------- визуал

func _build_rig() -> void:
	visual = Node3D.new()
	visual.name = "VisualPivot"
	add_child(visual)

	hips = Node3D.new()
	hips.name = "Hips"
	hips.position = Vector3(0, 0.86, 0)
	visual.add_child(hips)

	torso = _part(hips, "Torso", Vector3(0.52, 0.62, 0.34), Vector3(0, 0.30, 0))
	_part(hips, "ChestPlate", Vector3(0.56, 0.22, 0.38), Vector3(0, 0.46, 0))
	_part(hips, "Belt", Vector3(0.54, 0.10, 0.36), Vector3(0, 0.02, 0))

	head = Node3D.new()
	head.name = "HeadPivot"
	head.position = Vector3(0, 0.66, 0)
	hips.add_child(head)
	_part(head, "Head", Vector3(0.34, 0.34, 0.32), Vector3(0, 0.14, 0))
	_part(head, "Hair", Vector3(0.36, 0.10, 0.34), Vector3(0, 0.31, 0))
	_part(head, "Visor", Vector3(0.26, 0.08, 0.06), Vector3(0, 0.16, 0.17))

	arm_l = _limb(hips, "ArmL", Vector3(-0.36, 0.50, 0), 0.60, 0.13)
	arm_r = _limb(hips, "ArmR", Vector3(0.36, 0.50, 0), 0.60, 0.13)
	leg_l = _limb(hips, "LegL", Vector3(-0.15, 0.02, 0), 0.78, 0.15)
	leg_r = _limb(hips, "LegR", Vector3(0.15, 0.02, 0), 0.78, 0.15)

	pack = _part(hips, "Backpack", Vector3(0.34, 0.40, 0.18), Vector3(0, 0.30, -0.26))

	# Мушка-вспышка на правой руке (включается на выстрел).
	var flash := MeshInstance3D.new()
	var flash_mesh := SphereMesh.new()
	flash_mesh.radius = 0.12
	flash_mesh.height = 0.24
	flash.mesh = flash_mesh
	flash.name = "MuzzleFlash"
	flash.position = Vector3(0, -0.56, 0.18)
	flash.material_override = WB.mat(Color(1.0, 0.80, 0.35), 0.0, 1.0,
		Color(1.0, 0.7, 0.25), 3.0)
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flash.visible = false
	arm_r.add_child(flash)

func _refresh_weapon_models(_weapon_id: String = "") -> void:
	if arm_r == null or camera == null:
		return
	if is_instance_valid(weapon_visual_third): weapon_visual_third.queue_free()
	if is_instance_valid(weapon_visual_first): weapon_visual_first.queue_free()
	weapon_visual_third = WeaponModels.build_weapon(WeaponManager.current,
		WeaponManager.current_mods(), 0.72)
	weapon_visual_third.name = "WeaponThirdPerson"
	weapon_visual_third.position = Vector3(0.02, -0.58, 0.18)
	arm_r.add_child(weapon_visual_third)
	weapon_visual_first = WeaponModels.build_weapon(WeaponManager.current,
		WeaponManager.current_mods(), 0.46)
	weapon_visual_first.name = "WeaponFirstPerson"
	weapon_visual_first.position = Vector3(0.30, -0.24, -0.48)
	camera.add_child(weapon_visual_first)
	weapon_visual_first.visible = is_first_person
	weapon_visual_third.visible = not is_first_person

func _part(parent: Node3D, part_name: String, size: Vector3, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = WB.mat(GameState.player_color)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

func _limb(parent: Node3D, limb_name: String, pos: Vector3, length: float, width: float) -> Node3D:
	var joint := Node3D.new()
	joint.name = limb_name
	joint.position = pos
	parent.add_child(joint)
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, length, width)
	mi.mesh = mesh
	mi.position = Vector3(0, -length * 0.5, 0)
	mi.material_override = WB.mat(GameState.player_color.darkened(0.15))
	joint.add_child(mi)
	return joint

func _apply_appearance() -> void:
	var tint := GameState.player_color
	var app := GameState.appearance
	var armor_parts := {"Torso": tint, "ChestPlate": tint.darkened(0.3),
		"Belt": tint.darkened(0.45), "Backpack": Color(0.32, 0.26, 0.18)}
	for part_name in armor_parts.keys():
		var node := visual.find_child(part_name, true, false) as MeshInstance3D
		if node:
			node.material_override = WB.mat(armor_parts[part_name])
	if not app.is_empty():
		var skin: Color = app.get("skin_tone", Color(0.86, 0.68, 0.53))
		var hair: Color = app.get("hair_color", Color(0.13, 0.10, 0.08))
		var head_mesh := head.get_node_or_null("Head") as MeshInstance3D
		if head_mesh:
			head_mesh.material_override = WB.mat(skin)
		var hair_mesh := head.get_node_or_null("Hair") as MeshInstance3D
		if hair_mesh:
			hair_mesh.material_override = WB.mat(hair)
		var height := clampf(float(app.get("height", 1.0)), 0.85, 1.15)
		visual.scale = Vector3(1.0, height, 1.0)

# ---------------------------------------------------------------- камера

func _build_camera() -> void:
	pivot = Node3D.new()
	pivot.name = "CameraPivot"
	pivot.position = Vector3(0, 1.52, 0)
	add_child(pivot)

	spring_arm = SpringArm3D.new()
	spring_arm.name = "SpringArm3D"
	spring_arm.spring_length = third_person_dist
	spring_arm.margin = 0.25
	spring_arm.collision_mask = 1
	var probe := SphereShape3D.new()
	probe.radius = 0.22
	spring_arm.shape = probe
	pivot.add_child(spring_arm)

	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.fov = 72.0
	camera.near = 0.05
	camera.far = 110.0
	camera.add_to_group("far_plane")
	spring_arm.add_child(camera)
	camera.current = true

	_build_held_map()
	interact_ray = RayCast3D.new()
	interact_ray.name = "InteractRay"
	interact_ray.target_position = Vector3(0, 0, -4.0)
	interact_ray.collision_mask = INTERACTION_COLLISION_MASK
	interact_ray.collide_with_areas = true
	interact_ray.enabled = true
	camera.add_child(interact_ray)

## Бумажная карта как предмет в руках: плоский лист у нижнего края камеры.
## Пока лист развёрнут, он занимает вид и слегка покачивается — это
## подсказка «вы держите карту», а не элемент HUD.
func _build_held_map() -> void:
	held_map = MeshInstance3D.new()
	held_map.name = "HeldMap"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.62, 0.44)
	held_map.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = _make_paper_texture()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	held_map.material_override = mat
	held_map.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	held_map.position = Vector3(0.16, -0.26, -0.55)
	held_map.rotation_degrees = Vector3(-18.0, -14.0, 6.0)
	held_map.visible = false
	camera.add_child(held_map)

## Текстура листа генерируется кодом (ассетов нет): бумага, сетка, линии.
func _make_paper_texture() -> ImageTexture:
	var w := 256
	var h := 180
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 76123
	for y in h:
		for x in w:
			var noise := rng.randf_range(-0.035, 0.035)
			var edge := clampf(minf(float(x), float(w - x)) / 12.0, 0.0, 1.0) \
				* clampf(minf(float(y), float(h - y)) / 12.0, 0.0, 1.0)
			var c := Color(0.84 + noise, 0.77 + noise, 0.58 + noise, edge)
			# Чернильная сетка и подписи-штрихи.
			if x % 32 == 0 or y % 30 == 0:
				c = c.lerp(Color(0.30, 0.26, 0.18, 0.35), 0.5)
			# Пара «дорог» и река.
			if absi(y - int(float(h) * 0.62 - sin(float(x) * 0.06) * 10.0)) < 2:
				c = c.lerp(Color(0.32, 0.44, 0.52, 1.0), 0.7)
			if absi(x - int(float(w) * 0.38 - float(y) * 0.12)) < 2:
				c = c.lerp(Color(0.36, 0.28, 0.18, 1.0), 0.55)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

## Показать/убрать лист из рук. Вызывается при открытии/закрытии карты.
func set_held_map_visible(state: bool) -> void:
	if held_map == null:
		return
	held_map.visible = state

func set_camera_mode(first_person: bool) -> void:
	is_first_person = first_person
	if spring_arm:
		spring_arm.spring_length = 0.02 if first_person else third_person_dist
		spring_arm.position = Vector3(0.22, 0.0, 0.0) if first_person else Vector3.ZERO
	if visual:
		visual.visible = not first_person or in_vehicle
	if weapon_visual_third:
		weapon_visual_third.visible = not first_person
	if weapon_visual_first:
		weapon_visual_first.visible = first_person
	if first_person and visual:
		# В 1-м лице модель повёрнута вместе с камерой, чтобы руки/оружие
		# смотрели вперёд и мушка не «уезжала» при повороте.
		visual.rotation.y = 0.0
	if pivot:
		pivot.position.y = 1.52 if not GameState.is_crouching else 0.98
	emit_signal("camera_mode_changed", is_first_person)

func toggle_camera() -> void:
	set_camera_mode(not is_first_person)
	GameState.log_msg("Камера: %s лицо." % ("1-е" if is_first_person else "3-е"))

func rotate_look(delta: Vector2) -> void:
	if pivot == null:
		return
	pivot.rotate_y(-delta.x * 0.014)
	pivot.rotation.x = clampf(pivot.rotation.x - delta.y * 0.012, deg_to_rad(-70.0), deg_to_rad(55.0))

# ---------------------------------------------------------------- ввод

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		rotate_look(event.relative * mouse_sensitivity)
		return
	if event.is_action_pressed("toggle_camera"):
		toggle_camera()
	elif event.is_action_pressed("jump"):
		_try_jump()
	elif event.is_action_pressed("interact"):
		handle_interact()
	elif event.is_action_pressed("attack"):
		attack()
	elif event.is_action_pressed("crouch"):
		_set_crouch(not GameState.is_crouching)
	elif event.is_action_pressed("reload"):
		GameState.log_msg("Перезарядка не требуется — патроны общие.")

# ---------------------------------------------------------------- цикл

func _physics_process(delta: float) -> void:
	attack_cd = maxf(0.0, attack_cd - delta)
	_flush_pending_world_hit_fx()

	if in_vehicle:
		# Камера и игрок следуют за транспортом: тело игрока «внутри» машины.
		if GameState.active_vehicle and is_instance_valid(GameState.active_vehicle):
			global_position = GameState.active_vehicle.global_position + Vector3(0, 0.2, 0)
			velocity = Vector3.ZERO
		_animate_visuals(delta)
		_update_interact_target()
		return

	if not is_on_floor():
		velocity.y -= gravity * delta

	var input_dir := touch_move_vec
	if input_dir == Vector2.ZERO:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if input_dir.length() > 1.0:
		input_dir = input_dir.normalized()

	var yaw := pivot.rotation.y if pivot else 0.0
	var direction := Vector3(input_dir.x, 0.0, input_dir.y).rotated(Vector3.UP, yaw)

	var wants_run := (touch_sprint or Input.is_action_pressed("sprint")) \
		and direction.length() > 0.1 and GameState.ap > 1.0
	if wants_run and GameState.is_crouching:
		_set_crouch(false)

	var walk_speed_adj := walk_speed * ProgressManager.speed_mult()
	var current_speed := walk_speed_adj
	if GameState.is_crouching:
		current_speed = crouch_speed
	elif wants_run:
		current_speed = run_speed * ProgressManager.speed_mult()
		GameState.ap = maxf(0.0, GameState.ap - 16.0 * delta)
	elif not VatsManager.is_active:
		GameState.ap = minf(GameState.max_ap, GameState.ap + 11.0 * delta)

	# Перегруз: больше предметов, чем несёт, — бег и ходьба медленнее.
	if GameState.is_overloaded():
		current_speed *= 0.72
	if direction.length() > 0.01:
		velocity.x = direction.x * current_speed
		velocity.z = direction.z * current_speed
		if not is_first_person:
			visual.rotation.y = lerp_angle(visual.rotation.y,
				atan2(direction.x, direction.z), 12.0 * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, current_speed * 2.0 * delta * 10.0)
		velocity.z = move_toward(velocity.z, 0.0, current_speed * 2.0 * delta * 10.0)

	move_and_slide()
	if is_on_floor():
		jet_used = false
	_update_interact_target()
	_animate_visuals(delta)

func _try_jump() -> void:
	if in_vehicle:
		return
	if is_on_floor():
		if GameState.is_crouching:
			_set_crouch(false)
		velocity.y = jump_velocity
		AudioDirector.play("step")
	else:
		# Двойной прыжок-джетпак (упрощённая версия пауэр-армора F76):
		# тратит AP, поэтому не даёт бесконечно парить.
		if not jet_used and GameState.ap >= 30.0:
			jet_used = true
			GameState.ap -= 30.0
			velocity.y = maxf(velocity.y, jump_velocity * 0.82)
			AudioDirector.play("ui")
			GameState.log_msg("Джетпак: рывок вверх (-30 AP).")

func _set_crouch(state: bool) -> void:
	GameState.set_crouch(state)
	if visual:
		visual.scale.y = 0.62 if state else clampf(float(GameState.appearance.get("height", 1.0)), 0.85, 1.15)
	if pivot:
		pivot.position.y = 0.98 if state else 1.52

## Поиск ближайшего интерактивного объекта.
## Луч из камеры проверяется каждый кадр (это один raycast), а перебор группы
## «interactable» — только 10 раз в секунду: раньше это был полный обход всех
## ящиков/столбов/стел 30 раз в секунду даже когда игрок стоял на месте.
const INTERACT_SCAN_INTERVAL := 0.1
var _interact_scan_cd: float = 0.0
var _interact_cache: Node3D = null

func _update_interact_target() -> void:
	if interact_ray == null:
		return
	interact_target = null
	if interact_ray.is_colliding():
		var col := interact_ray.get_collider()
		if col and col.has_method("interact"):
			interact_target = col as Node3D
	if interact_target != null:
		return
	_interact_scan_cd -= get_physics_process_delta_time()
	if _interact_scan_cd <= 0.0:
		_interact_scan_cd = INTERACT_SCAN_INTERVAL
		_interact_cache = _find_nearest_interactable()
	var cached := _interact_cache
	if cached != null and is_instance_valid(cached) \
			and global_position.distance_to(cached.global_position) < 3.0:
		interact_target = cached

func _find_nearest_interactable() -> Node3D:
	var best: Node3D = null
	var best_d := 3.0
	for node in get_tree().get_nodes_in_group("interactable"):
		if not is_instance_valid(node) or not node.has_method("interact"):
			continue
		var d := global_position.distance_to((node as Node3D).global_position)
		if d < best_d:
			best_d = d
			best = node as Node3D
	return best

func handle_interact() -> void:
	var builder := REG.node(get_tree(), "camp_builder")
	if builder and builder.is_active:
		# В режиме стройки ДЕЙСТВИЕ ставит выбранную постройку.
		builder.try_place()
		return
	if GameState.active_vehicle != null:
		_exit_vehicle()
		return
	# Лежащий союзник из отряда — приоритет выше обычных объектов.
	for a in get_tree().get_nodes_in_group("ally"):
		if not is_instance_valid(a) or not bool(a.get("down")):
			continue
		if global_position.distance_to((a as Node3D).global_position) < 3.0:
			a.revive_with_stimpak()
			return
	# Напарник в отряде приоритетнее прочих объектов.
	var companion := REG.node(get_tree(), "companion")
	if companion and is_instance_valid(companion) and bool(companion.get("down")):
		if global_position.distance_to((companion as Node3D).global_position) < 3.0:
			companion.revive()
			return
	if interact_target and is_instance_valid(interact_target) and interact_target.has_method("interact"):
		interact_target.interact(self)
	else:
		GameState.log_msg("Рядом нечего использовать.")

func _enter_vehicle(vehicle: Node3D) -> void:
	in_vehicle = true
	GameState.active_vehicle = vehicle
	visible = true
	$CollisionShape3D.set_deferred("disabled", true)
	visual.visible = false
	if spring_arm:
		spring_arm.spring_length = 7.0
	pivot.position.y = 1.9

func _exit_vehicle() -> void:
	var veh := GameState.active_vehicle
	GameState.active_vehicle = null
	in_vehicle = false
	visible = true
	$CollisionShape3D.set_deferred("disabled", false)
	visual.visible = not is_first_person
	if spring_arm:
		spring_arm.spring_length = 0.02 if is_first_person else third_person_dist
	pivot.position.y = 1.52
	if veh and is_instance_valid(veh):
		global_position = veh.global_position + veh.transform.basis.x * 2.4 + Vector3(0, 0.4, 0)
	GameState.log_msg("Вы вышли из транспорта.")

# ---------------------------------------------------------------- бой

func attack() -> void:
	if in_vehicle:
		GameState.log_msg("Из транспорта стрелять нельзя — выйдите из машины.")
		return
	if VatsManager.is_active:
		VatsManager.execute_shot(global_position)
		return
	if attack_cd > 0.0:
		return
	# Ресурс и скорость атаки зависят от оружия (карабин — патроны, посох — MP).
	if not WeaponManager.can_fire():
		GameState.log_msg("Нет ресурса для %s." % WeaponManager.current_name())
		return
	attack_cd = WeaponManager.attack_rate()
	attack_anim = 1.0
	flash_timer = 0.08
	var has_ammo := WeaponManager.ammo_kind() != ""
	var impact_source := "projectile" if has_ammo else FX.source_for_damage_type(
		WeaponManager.damage_type())
	if has_ammo:
		WeaponManager.spend_shot()
		AudioDirector.play("shot")
	else:
		AudioDirector.play("punch")

	var target := _find_target()
	var weapon_lvl := float(GameState.equipment.get("weapon_lvl", 1))
	var base_dmg := WeaponManager.damage() + float(GameState.special["S"]) * 1.2 + weapon_lvl * 1.5
	if ProfessionManager.has_spec_bonus("weapon_dmg"):
		base_dmg *= 1.15
	base_dmg *= PerkManager.damage_mult(has_ammo) * ProgressManager.damage_mult()
	if CodexManager.has_bonus("dmg_vs_mutant") and target and is_instance_valid(target):
		base_dmg *= 1.1
	# Кодекс: знание слабостей даёт бонус против конкретных типов.
	if target and is_instance_valid(target):
		var target_id := String(target.get("enemy_id")) if target.get("enemy_id") else ""
		if target_id == "scorched" and CodexManager.has_bonus("dmg_vs_scorched"):
			base_dmg *= 1.1
		if target_id == "griffin" and CodexManager.has_bonus("dmg_vs_griffin"):
			base_dmg *= 1.15
		if target_id == "golem" and WeaponManager.damage_type() == "magic" \
				and CodexManager.has_bonus("magic_vs_golem"):
			base_dmg *= 1.15
	if target and is_instance_valid(target):
		var dmg := base_dmg * (1.35 if has_ammo else 1.0)
		# Урон падает с дистанцией только у дальнобойного оружия.
		if WeaponManager.range() > 6.0:
			var dist := global_position.distance_to(target.global_position)
			dmg *= clampf(1.0 - (dist / WeaponManager.range()) * 0.45, 0.55, 1.0)
			dmg *= WeaponManager.accuracy_mult(dist)
		dmg *= WeaponManager.target_damage_mult(target)
		var hit_targets: Array[Node] = [target]
		if target.has_method("take_damage"):
			target.take_damage(dmg, "torso", 18.0, WeaponManager.damage_type(), impact_source)
			WeaponManager.apply_hit_status(target)
			WeaponManager.on_hit(dmg)
		# Взрывные/тяжёлые атаки задевают врагов рядом с основной целью.
		var splash_radius := WeaponManager.current_aoe_radius()
		if splash_radius > 0.0:
			for enemy in get_tree().get_nodes_in_group("enemies"):
				if not is_instance_valid(enemy) or enemy == target or not enemy.has_method("take_damage"):
					continue
				if target.global_position.distance_to(enemy.global_position) <= splash_radius:
					var splash_damage := dmg * 0.45
					enemy.take_damage(splash_damage, "torso", 10.0,
						WeaponManager.damage_type(), impact_source)
					WeaponManager.apply_hit_status(enemy)
					hit_targets.append(enemy)
		# Эффект цепной молнии/цепного попадания (тесла и будущие моды).
		var chains_left := WeaponManager.current_chain_count()
		while chains_left > 0:
			var chain_target: Node3D = null
			var best_distance := 7.5
			for enemy in get_tree().get_nodes_in_group("enemies"):
				if not is_instance_valid(enemy) or hit_targets.has(enemy) or not enemy.has_method("take_damage"):
					continue
				var distance := target.global_position.distance_to(enemy.global_position)
				if distance < best_distance:
					best_distance = distance
					chain_target = enemy as Node3D
			if chain_target == null:
				break
			chain_target.take_damage(dmg * 0.35, "torso", 8.0,
				WeaponManager.damage_type(), impact_source)
			WeaponManager.apply_hit_status(chain_target)
			hit_targets.append(chain_target)
			chains_left -= 1
		GameState.log_msg("%s: %d урона." % [WeaponManager.current_name(), int(dmg)])
	else:
		_emit_world_hit_impact(WeaponManager.damage_type(), impact_source)
		GameState.log_msg("Промах — цель вне радиуса.")

## Cosmetically show shots/spells hitting scenery even when no damageable enemy
## was selected. This is visual-only; it never changes world or gameplay state.
func _emit_world_hit_impact(damage_type: String, source_type: String,
		ray_length: float = -1.0) -> void:
	# Player attacks can originate from input/UI callbacks outside the physics
	# step. Defer the query instead of touching PhysicsDirectSpaceState there.
	if _pending_world_hit_fx.size() >= 8:
		return
	_pending_world_hit_fx.append({
		"damage_type": damage_type,
		"source_type": source_type,
		"ray_length": ray_length,
	})

func _flush_pending_world_hit_fx() -> void:
	if _pending_world_hit_fx.is_empty():
		return
	var pending: Array[Dictionary] = _pending_world_hit_fx.duplicate()
	_pending_world_hit_fx.clear()
	for request in pending:
		_spawn_world_hit_impact(String(request["damage_type"]),
			String(request["source_type"]), float(request["ray_length"]))

func _spawn_world_hit_impact(damage_type: String, source_type: String,
		ray_length: float) -> void:
	if camera == null or not is_instance_valid(camera):
		return
	var parent := get_parent() as Node3D
	var world := get_world_3d()
	if parent == null or world == null:
		return
	var origin := camera.global_position
	var direction := -camera.global_transform.basis.z.normalized()
	var max_distance := ray_length if ray_length > 0.0 else WeaponManager.range()
	var query := PhysicsRayQueryParameters3D.create(origin,
		origin + direction * maxf(3.0, max_distance))
	query.exclude = [get_rid()]
	query.collision_mask = INTERACTION_COLLISION_MASK
	var hit := world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var collider := hit.get("collider") as Node
	var impact_pos: Vector3 = hit["position"]
	FX.hit_impact(get_tree(), parent, impact_pos, FX.surface_for_target(collider),
		damage_type, source_type, 0.7, direction)

func _use_skill(idx: int) -> void:
	if idx == 3:
		_use_overskill()
		return
	var skill := GameState.get_skill(idx)
	if skill.is_empty():
		GameState.log_msg("Навык недоступен.")
		return
	var cost := float(skill["cost"])
	if GameState.mp < cost:
		GameState.log_msg("Не хватает MP для «%s» (%d)." % [String(skill["name"]), int(cost)])
		return
	GameState.mp -= cost
	ProfessionManager.add_overskill_charge(12.0)
	var skill_type := String(skill["type"])
	var power := float(skill["power"])
	var skill_range := float(skill["range"])
	var label := String(skill["name"])
	match skill_type:
		"damage":
			var target := _find_target()
			if target and global_position.distance_to(target.global_position) <= skill_range:
				var dmg := (14.0 + float(GameState.special["I"]) * 2.0
					+ float(GameState.level) * 2.0) * power
				# Навыки классов в Log Horizon — магия: бьют голема сильнее.
				target.take_damage(dmg, "torso", 40.0, "magic")
				GameState.log_msg("«%s»: %d урона." % [label, int(dmg)])
			else:
				_emit_world_hit_impact("magic", "magic", skill_range)
				GameState.log_msg("«%s»: цель вне радиуса." % label)
		"aoe":
			var hit := 0
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and global_position.distance_to(e.global_position) <= skill_range:
					var dmg := (12.0 + float(GameState.special["I"]) * 1.5
						+ float(GameState.level) * 2.0) * power
					e.take_damage(dmg, "torso", 30.0, "magic")
					hit += 1
			GameState.log_msg("«%s»: задето врагов — %d." % [label, hit])
		"heal":
			var amount := power
			if ProfessionManager.has_spec_bonus("heal_boost"):
				amount *= 1.25
			GameState.heal(amount)
			GameState.log_msg("«%s»: +%d HP." % [label, int(amount)])
		"buff":
			GameState.ap = minf(GameState.max_ap, GameState.ap + power)
			GameState.mp = minf(GameState.max_mp, GameState.mp + power * 0.8)
			GameState.log_msg("«%s»: AP и MP восстановлены." % label)
		"taunt":
			var count := 0
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and global_position.distance_to(e.global_position) <= skill_range:
					e.add_aggro(120.0)
					count += 1
			GameState.log_msg("«%s»: агро переключено (%d)." % [label, count])
		"stealth":
			_set_crouch(true)
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e):
					e.add_aggro(-120.0)
			GameState.log_msg("«%s»: вы растворяетесь в тени." % label)
		_:
			GameState.log_msg("«%s»: эффект неизвестен." % label)
	GameState.emit_signal("stats_updated")

func _use_overskill() -> void:
	if not ProfessionManager.consume_overskill():
		GameState.log_msg("Сверхнавык не заряжен (%d%%)." % int(ProfessionManager.overskill_charge))
		return
	GameState.heal(80.0)
	GameState.rads = maxf(0.0, GameState.rads - 30.0)
	GameState.ap = GameState.max_ap
	GameState.mp = GameState.max_mp
	var hit := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and global_position.distance_to(e.global_position) <= 12.0:
			e.take_damage(60.0 + float(GameState.level) * 6.0, "torso", 60.0, "magic")
			hit += 1
	AudioDirector.play("levelup")
	GameState.log_msg("СВЕРХНАВЫК: «Аврора Исцеления» — +80 HP, -30 RAD, урон по %d врагам!" % hit)
	GameState.emit_signal("stats_updated")

func _find_target() -> Node3D:
	var best: Node3D = null
	var best_score := 1e9
	var forward := Vector3(0, 0, -1).rotated(Vector3.UP, pivot.rotation.y)
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		var to := (e as Node3D).global_position - global_position
		to.y = 0.0
		var dist := to.length()
		if dist > maxf(26.0, WeaponManager.range()):
			continue
		var e_hp = (e as Node3D).get("hp")
		if e_hp != null and float(e_hp) <= 0.0:
			continue
		var dot := forward.dot(to.normalized())
		if dot < 0.25 and not ProfileManager.settings.get("auto_aim", true):
			continue
		var score := dist * (2.0 - dot)
		if score < best_score:
			best_score = score
			best = e as Node3D
	return best

func _animate_visuals(delta: float) -> void:
	idle_phase += delta
	var planar := Vector2(velocity.x, velocity.z).length()
	var move_amt := clampf(planar / walk_speed, 0.0, 1.6)
	walk_phase += delta * (3.2 + planar * 1.1)
	var swing := sin(walk_phase) * 0.6 * move_amt
	var bob := absf(sin(walk_phase)) * 0.05 * move_amt
	var breathe := sin(idle_phase * 1.7) * 0.012
	hips.position.y = (0.86 if not GameState.is_crouching else 0.6) + bob + breathe
	leg_l.rotation.x = swing
	leg_r.rotation.x = -swing
	arm_l.rotation.x = -swing * 0.7 + breathe * 0.6
	arm_r.rotation.x = swing * 0.5 - attack_anim * 1.4
	head.rotation.x = -bob * 0.6 + sin(idle_phase * 0.9) * 0.04
	attack_anim = maxf(0.0, attack_anim - delta * 4.4)

	if flash_timer > 0.0:
		flash_timer -= delta
		var flash := arm_r.get_node_or_null("MuzzleFlash") as MeshInstance3D
		if flash:
			flash.visible = flash_timer > 0.0

func _on_hit() -> void:
	AudioDirector.play("hurt")
	if camera:
		var tween := create_tween()
		camera.h_offset = randf_range(-0.12, 0.12)
		camera.v_offset = randf_range(-0.12, 0.12)
		tween.tween_property(camera, "h_offset", 0.0, 0.18)
		tween.parallel().tween_property(camera, "v_offset", 0.0, 0.18)

var invulnerable_time: float = 0.0

func _on_died() -> void:
	invulnerable_time = 2.0
	var respawn := Vector3(0, 0.6, 0)
	var director := get_tree().get_first_node_in_group("camp_defense")
	if director and director.has_method("spawn_point"):
		respawn = director.spawn_point() + Vector3(0, 0.3, 0)
	global_position = respawn
	velocity = Vector3.ZERO
