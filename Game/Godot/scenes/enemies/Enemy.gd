extends CharacterBody3D

@export var max_hp: float = 80.0
@export var move_speed: float = 3.0
@export var attack_damage: float = 10.0

var hp: float = 80.0
var aggro: float = 0.0
var limb_mult_dmg: float = 1.0
var limb_mult_spd: float = 1.0
var attack_cd: float = 0.0
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity") * 2.0
var hp_label: Label3D

var visual_pivot: Node3D
var hips: Node3D
var head_pivot: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var walk_phase: float = 0.0
var idle_phase: float = 0.0
var attack_anim: float = 0.0

func _ready() -> void:
	hp = max_hp
	add_to_group("enemies")

	visual_pivot = get_node_or_null("VisualPivot") as Node3D
	hips = get_node_or_null("VisualPivot/Hips") as Node3D
	head_pivot = get_node_or_null("VisualPivot/Hips/ChestPivot/HeadPivot") as Node3D
	arm_l = get_node_or_null("VisualPivot/Hips/ChestPivot/ArmL") as Node3D
	arm_r = get_node_or_null("VisualPivot/Hips/ChestPivot/ArmR") as Node3D
	leg_l = get_node_or_null("VisualPivot/Hips/LegL") as Node3D
	leg_r = get_node_or_null("VisualPivot/Hips/LegR") as Node3D

	hp_label = Label3D.new()
	hp_label.name = "HpLabel"
	hp_label.position = Vector3(0, 2.2, 0)
	hp_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hp_label.no_depth_test = true
	hp_label.font_size = 42
	hp_label.outline_size = 8
	hp_label.modulate = Color(1.0, 0.45, 0.4)
	add_child(hp_label)
	_update_hp_label()

func add_aggro(amount: float) -> void:
	aggro = maxf(0.0, aggro + amount)

func _update_hp_label() -> void:
	if hp_label:
		hp_label.text = "HP %d/%d" % [maxi(0, int(hp)), int(max_hp)]

func take_damage(amount: float, part: String = "torso", aggro_gain: float = 20.0) -> void:
	hp -= amount
	aggro += aggro_gain
	if part == "arms":
		limb_mult_dmg = 0.6
	elif part == "legs":
		limb_mult_spd = 0.5
	_update_hp_label()
	if hp <= 0.0:
		_die()

func _die() -> void:
	GameState.register_kill()
	GameState.inventory["scrap"] += 5
	GameState.log_msg("Противник повержен! (+5 хлама)")
	var loot_scene: PackedScene = load("res://scenes/props/LootItem.tscn")
	if loot_scene:
		var loot := loot_scene.instantiate() as Node3D
		loot.position = global_position + Vector3(0, 0.1, 0)
		loot.set("scrap_amount", randi_range(2, 5))
		loot.set("ammo_amount", randi_range(2, 6))
		get_parent().add_child(loot)
	queue_free()

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

	var player := get_tree().get_first_node_in_group("player") as Node3D
	if not player:
		return

	var dist := global_position.distance_to(player.global_position)
	var detect_range := 5.0 if GameState.is_crouching else 10.0
	var facing := player.global_position - global_position
	facing.y = 0.0

	if dist < detect_range or aggro > 0.0:
		aggro = max(aggro, 10.0)
		if facing.length_squared() > 0.0001 and visual_pivot:
			visual_pivot.rotation.y = lerp_angle(visual_pivot.rotation.y,
				atan2(facing.x, facing.z), 1.0 - exp(-7.0 * delta))
		if dist > 2.2:
			var dir := facing.normalized()
			velocity.x = dir.x * move_speed * limb_mult_spd
			velocity.z = dir.z * move_speed * limb_mult_spd
		else:
			velocity.x = 0
			velocity.z = 0
			attack_cd -= delta
			if attack_cd <= 0.0:
				attack_cd = 1.5
				attack_anim = 1.0
				GameState.damage_player(attack_damage * limb_mult_dmg)
				GameState.log_msg("Враг атаковал! HP: %d" % int(GameState.hp))
	else:
		velocity.x = 0
		velocity.z = 0

	_animate_visuals(delta)
	move_and_slide()

func _animate_visuals(delta: float) -> void:
	idle_phase += delta
	var planar := Vector2(velocity.x, velocity.z).length()
	var move_amt := clampf(planar / maxf(move_speed, 0.1), 0.0, 1.4)
	walk_phase += delta * (3.2 + planar * 1.4)
	var swing := sin(walk_phase) * 0.5 * move_amt
	var bob := absf(sin(walk_phase)) * 0.04 * move_amt
	var breathe := sin(idle_phase * 1.5) * 0.014
	if hips:
		hips.position.y = 0.78 + bob + breathe
	if leg_l:
		leg_l.rotation.x = swing
	if leg_r:
		leg_r.rotation.x = -swing
	if arm_l:
		arm_l.rotation.x = -swing * 0.8 - attack_anim * 0.55
	if arm_r:
		arm_r.rotation.x = swing * 0.8 - attack_anim * 1.15
	if head_pivot:
		head_pivot.rotation.x = -12.0 + sin(idle_phase * 1.1) * 2.4 - bob * 30.0
	attack_anim = maxf(0.0, attack_anim - delta * 4.5)
