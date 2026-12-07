extends CharacterBody3D

@export var walk_speed: float = 5.5
@export var run_speed: float = 10.5
@export var crouch_speed: float = 2.8
@export var jump_velocity: float = 8.5

@onready var visual_pivot: Node3D = $VisualPivot
@onready var cam_pivot: Node3D = $CameraPivot
@onready var camera: Camera3D = $CameraPivot/Camera3D

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity") * 2.0
var is_rotating_cam: bool = false
var attack_cd: float = 0.0

var hips: Node3D
var head_pivot: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var walk_phase: float = 0.0
var idle_phase: float = 0.0
var attack_anim: float = 0.0
var flash_timer: float = 0.0
var shake: float = 0.0
var cam_base_pos: Vector3 = Vector3.ZERO
var cam_base_rot: Vector3 = Vector3.ZERO
var muzzle_flash: MeshInstance3D
var muzzle_light: OmniLight3D

func _ready() -> void:
	add_to_group("player")
	cam_pivot.rotation_degrees.y = 45.0
	cam_base_pos = camera.position
	cam_base_rot = camera.rotation
	_cache_rig()
	_build_muzzle_flash()
	_apply_appearance()
	if not GameState.player_hit.is_connected(_on_player_hit):
		GameState.player_hit.connect(_on_player_hit)
	call_deferred("_register_quest")

func _cache_rig() -> void:
	hips = get_node_or_null("VisualPivot/Hips") as Node3D
	head_pivot = get_node_or_null("VisualPivot/Hips/HeadPivot") as Node3D
	arm_l = get_node_or_null("VisualPivot/Hips/ArmL") as Node3D
	arm_r = get_node_or_null("VisualPivot/Hips/ArmR") as Node3D
	leg_l = get_node_or_null("VisualPivot/Hips/LegL") as Node3D
	leg_r = get_node_or_null("VisualPivot/Hips/LegR") as Node3D

func _build_muzzle_flash() -> void:
	if arm_r == null:
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(1.0, 0.86, 0.46, 0.9)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.7, 0.25)
	mat.emission_energy_multiplier = 4.0
	var mesh := SphereMesh.new()
	mesh.radius = 0.10
	mesh.height = 0.20
	muzzle_flash = MeshInstance3D.new()
	muzzle_flash.name = "MuzzleFlash"
	muzzle_flash.mesh = mesh
	muzzle_flash.material_override = mat
	muzzle_flash.position = Vector3(0, -0.56, 0.74)
	muzzle_flash.visible = false
	muzzle_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arm_r.add_child(muzzle_flash)

	muzzle_light = OmniLight3D.new()
	muzzle_light.name = "MuzzleLight"
	muzzle_light.light_color = Color(1.0, 0.72, 0.34)
	muzzle_light.light_energy = 0.0
	muzzle_light.omni_range = 4.0
	muzzle_light.position = Vector3(0, -0.56, 0.78)
	arm_r.add_child(muzzle_light)

func _apply_appearance() -> void:
	var tint := GameState.player_color
	var accent := tint.darkened(0.28)
	var armor_parts := {
		"Torso": tint, "ChestPlate": accent, "Pauldron": accent,
		"Pelvis": accent, "Thigh": accent, "Mantle": tint.darkened(0.12),
	}
	_tint_parts(visual_pivot, armor_parts)

	# --- Fallout 76 внешность из GameState.appearance (безопасно, с дефолтами) ---
	var app: Dictionary = GameState.appearance
	if app.is_empty():
		return

	var skin: Color = app.get("skin_tone", Color(0.86, 0.68, 0.53))
	var hair: Color = app.get("hair_color", Color(0.13, 0.10, 0.08))
	var eye: Color = app.get("eye_color", Color(0.30, 0.45, 0.35))

	var extra_parts := {"Head": skin, "Visor": eye, "Hair": hair}
	for i in 5:
		extra_parts["HairSpike%d" % i] = hair
	_tint_parts(visual_pivot, extra_parts)

	if visual_pivot != null:
		var height := float(app.get("height", 1.0))
		var weight := float(app.get("weight", 0.5))
		var muscle := float(app.get("muscle", 0.5))
		var widen := 1.0 + (weight - 0.5) * 0.18 + (muscle - 0.5) * 0.10
		var sex_widen := 0.97 if String(app.get("sex", "male")) == "female" else 1.0
		visual_pivot.scale = Vector3(widen * sex_widen, height, widen * sex_widen)

func _tint_parts(node: Node, parts: Dictionary) -> void:
	for child in node.get_children():
		if child is MeshInstance3D and parts.has(child.name):
			var mi := child as MeshInstance3D
			var mat := mi.material_override as ShaderMaterial
			if mat:
				mat.set_shader_parameter("albedo", parts[mi.name])
			else:
				var std := StandardMaterial3D.new()
				std.albedo_color = parts[mi.name]
				std.roughness = 0.8
				mi.material_override = std
		_tint_parts(child, parts)

func _on_player_hit() -> void:
	shake = minf(shake + 0.34, 0.7)

func _register_quest() -> void:
	GameState.register_enemy_total(get_tree().get_nodes_in_group("enemies").size())

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			is_rotating_cam = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera.size = clampf(camera.size - 1.0, 6.0, 26.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera.size = clampf(camera.size + 1.0, 6.0, 26.0)
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if VatsManager.is_active:
				VatsManager.execute_shot(global_position)
			else:
				_basic_attack()

	if event is InputEventMouseMotion and is_rotating_cam:
		cam_pivot.rotate_y(-event.relative.x * 0.008 * ProfileManager.get_sensitivity())

	if event.is_action_pressed("crouch") and GameState.active_vehicle == null:
		_set_crouch(!GameState.is_crouching)

	if event.is_action_pressed("toggle_vats"):
		if VatsManager.is_active:
			VatsManager.toggle_vats(null)
		else:
			VatsManager.toggle_vats(_find_nearest_enemy())

	if event.is_action_pressed("interact"):
		_handle_interact()

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1:
			_use_skill(1)
		elif event.keycode == KEY_2:
			_use_skill(2)
		elif event.keycode == KEY_3:
			if VatsManager.is_active:
				VatsManager.cycle_part()
			else:
				VatsManager.toggle_vats(_find_nearest_enemy())
		elif event.keycode == KEY_4:
			GameState.log_msg("%s • Гильдия «%s» • Профессия: %s" % [
				GameState.main_class, GameState.guild_name, GameState.profession
			])
		elif event.keycode == KEY_H:
			GameState.use_stimpak()
		elif event.keycode == KEY_R:
			GameState.use_radaway()

func _set_crouch(state: bool) -> void:
	GameState.set_crouch(state)
	visual_pivot.scale.y = 0.55 if state else 1.0

func _find_nearest_enemy() -> Node3D:
	var best: Node3D = null
	var best_dist := 25.0
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			var d := global_position.distance_to(e.global_position)
			if d < best_dist:
				best_dist = d
				best = e
	return best

func _use_skill(idx: int) -> void:
	var skill := GameState.get_skill(idx)
	if skill.is_empty():
		GameState.log_msg("Навык недоступен.")
		return
	var skill_name := String(skill["name"])
	var cost := float(skill["cost"])
	if GameState.mp < cost:
		GameState.log_msg("Недостаточно MP для «%s» (нужно %d)." % [skill_name, int(cost)])
		return

	GameState.mp -= cost
	var type := String(skill["type"])
	var power := float(skill["power"])
	var skill_range := float(skill["range"])

	match type:
		"damage":
			var target := _find_nearest_enemy()
			if target and global_position.distance_to(target.global_position) <= skill_range:
				var dmg: float = (15.0 + float(GameState.special["I"]) * 2.0 + float(GameState.level) * 2.0) * power
				target.take_damage(dmg, "torso", 40.0)
				GameState.log_msg("«%s»: %d урона." % [skill_name, int(dmg)])
			else:
				GameState.log_msg("«%s»: цель вне радиуса." % skill_name)
		"aoe":
			var hit := 0
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and global_position.distance_to(e.global_position) <= skill_range:
					var dmg: float = (12.0 + float(GameState.special["I"]) * 1.5 + float(GameState.level) * 2.0) * power
					e.take_damage(dmg, "torso", 30.0)
					hit += 1
			GameState.log_msg("«%s»: задето врагов — %d." % [skill_name, hit])
		"heal":
			GameState.hp = minf(GameState.effective_max_hp(), GameState.hp + power)
			GameState.emit_signal("stats_updated")
			GameState.log_msg("«%s»: +%d HP." % [skill_name, int(power)])
		"buff":
			GameState.ap = minf(GameState.max_ap, GameState.ap + power)
			GameState.mp = minf(GameState.max_mp, GameState.mp + power * 0.8)
			GameState.emit_signal("stats_updated")
			GameState.log_msg("«%s»: AP и MP восстановлены." % skill_name)
		"taunt":
			var count := 0
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e) and global_position.distance_to(e.global_position) <= skill_range:
					e.add_aggro(120.0)
					count += 1
			GameState.log_msg("«%s»: агро переключено (%d)." % [skill_name, count])
		"stealth":
			_set_crouch(true)
			for e in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(e):
					e.add_aggro(-120.0)
			GameState.log_msg("«%s»: вы растворяетесь в тени." % skill_name)
		_:
			GameState.log_msg("«%s»: эффект неизвестен." % skill_name)

	GameState.emit_signal("stats_updated")

func _basic_attack() -> void:
	if attack_cd > 0.0:
		return
	attack_cd = 0.55
	attack_anim = 1.0
	flash_timer = 0.08
	var target := _find_nearest_enemy()
	if target and global_position.distance_to(target.global_position) < 3.4:
		var dmg: float = 10.0 + float(GameState.special["S"]) * 1.5
		target.take_damage(dmg, "torso", 15.0)
		GameState.log_msg("Удар по противнику: %d урона." % int(dmg))
	else:
		GameState.log_msg("Удар в пустоту.")

func _animate_visuals(delta: float) -> void:
	idle_phase += delta
	var planar := Vector2(velocity.x, velocity.z).length()
	var move_amt := clampf(planar / walk_speed, 0.0, 1.5)
	walk_phase += delta * (3.0 + planar * 1.15)
	var swing := sin(walk_phase) * 0.55 * move_amt
	var bob := absf(sin(walk_phase)) * 0.045 * move_amt
	var breathe := sin(idle_phase * 1.7) * 0.012
	if hips:
		hips.position.y = 0.72 + bob + breathe
	if leg_l:
		leg_l.rotation.x = swing
	if leg_r:
		leg_r.rotation.x = -swing
	if arm_l:
		arm_l.rotation.x = -swing * 0.7 + breathe * 0.6
	if arm_r:
		arm_r.rotation.x = swing * 0.5 - attack_anim * 1.35
	if head_pivot:
		head_pivot.rotation.x = -bob * 0.6 + sin(idle_phase * 0.9) * 0.03
	attack_anim = maxf(0.0, attack_anim - delta * 4.2)

	if flash_timer > 0.0:
		flash_timer -= delta
		var on := flash_timer > 0.0
		if muzzle_flash:
			muzzle_flash.visible = on
			muzzle_flash.scale = Vector3.ONE * (1.0 + (0.08 - maxf(flash_timer, 0.0)) * 7.0)
		if muzzle_light:
			muzzle_light.light_energy = 3.2 if on else 0.0

	shake = maxf(0.0, shake - delta * 1.7)
	var jitter := shake * shake
	if camera:
		camera.position = cam_base_pos + Vector3(
			randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * jitter * 0.4
		camera.rotation = cam_base_rot + Vector3(
			randf_range(-1.0, 1.0), randf_range(-1.0, 1.0),
			randf_range(-1.0, 1.0)) * jitter * 0.035

func _handle_interact() -> void:
	if GameState.active_vehicle != null:
		var veh := GameState.active_vehicle
		GameState.active_vehicle = null
		visible = true
		$CollisionShape3D.disabled = false
		global_position = veh.global_position + Vector3(2.2, 0.5, 0)
		GameState.log_msg("Вы вышли из транспорта.")
		return

	var nearest: Node3D = null
	var best_dist := 3.5
	for node in get_tree().get_nodes_in_group("interactable"):
		if not is_instance_valid(node):
			continue
		var d: float = global_position.distance_to(node.global_position)
		if d < best_dist and node.has_method("interact"):
			best_dist = d
			nearest = node
	if nearest:
		nearest.interact(self)

func _physics_process(delta: float) -> void:
	attack_cd = maxf(0.0, attack_cd - delta)

	if Input.is_action_pressed("cam_left"):
		cam_pivot.rotate_y(1.8 * delta)
	if Input.is_action_pressed("cam_right"):
		cam_pivot.rotate_y(-1.8 * delta)

	GameState.mp = minf(GameState.max_mp, GameState.mp + 3.0 * delta)

	if GameState.active_vehicle != null:
		global_position = GameState.active_vehicle.global_position
		_animate_visuals(delta)
		return

	if not is_on_floor():
		velocity.y -= gravity * delta
	elif Input.is_action_just_pressed("jump"):
		if GameState.is_crouching:
			_set_crouch(false)
		velocity.y = jump_velocity

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (Vector3(input_dir.x, 0, input_dir.y)).rotated(Vector3.UP, cam_pivot.rotation.y).normalized()

	var wants_run := Input.is_action_pressed("sprint") and direction != Vector3.ZERO and GameState.ap > 1.0
	if wants_run and GameState.is_crouching:
		_set_crouch(false)

	var current_speed := walk_speed
	if GameState.is_crouching:
		current_speed = crouch_speed
	elif wants_run:
		current_speed = run_speed
		GameState.ap = maxf(0.0, GameState.ap - 18.0 * delta)
	elif not VatsManager.is_active:
		GameState.ap = minf(GameState.max_ap, GameState.ap + 12.0 * delta)

	if direction != Vector3.ZERO:
		velocity.x = direction.x * current_speed
		velocity.z = direction.z * current_speed
		visual_pivot.rotation.y = lerp_angle(visual_pivot.rotation.y, atan2(direction.x, direction.z), 12.0 * delta)
	else:
		velocity.x = move_toward(velocity.x, 0, current_speed)
		velocity.z = move_toward(velocity.z, 0, current_speed)

	move_and_slide()
	_animate_visuals(delta)
