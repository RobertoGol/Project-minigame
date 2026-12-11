extends CharacterBody3D

class_name VehicleBase

## Транспорт (машина / байк / танк / вертолёт).
## Управление: виртуальный стик игрока (touch_move_vec) + клавиатура для ПК.
## Внутри машины камера остаётся у игрока: скрывается только модель персонажа.

@export var vehicle_name: String = "Транспорт"
@export var max_speed: float = 14.0
@export var turn_speed: float = 2.4
@export var is_flying: bool = false
@export var lift_power: float = 7.0

var gravity: float = 24.0
var _player: Node3D = null
var _wheels: Array[Node3D] = []

const WB := preload("res://core/WorldBuilder.gd")
const ScultaModels := preload("res://core/ScultaModels.gd")

func hit_surface() -> String:
	return "vehicle"

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("vehicle")
	WB.mark_build_blocker(self)
	_build_visual()

func _build_visual() -> void:
	var model := ScultaModels.make_model("vehicle_caravan")
	if model:
		add_child(model)
	else:
		var body_col := Color(0.35, 0.42, 0.34)
		WB.mesh_node(self, WB.box_mesh(Vector3(2.0, 0.7, 4.0)), Vector3(0, 0.55, 0),
			WB.tex_mat("metal", 3.0, body_col, 0.5))
		WB.mesh_node(self, WB.box_mesh(Vector3(1.7, 0.5, 1.6)), Vector3(0, 1.1, -0.3),
			WB.tex_mat("metal", 1.5, Color(0.42, 0.5, 0.56), 0.45))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var wheel := Node3D.new()
			wheel.position = Vector3(sx * 1.0, 0.42, sz * 1.35)
			add_child(wheel)
			var wm := WB.mesh_node(wheel, WB.cyl_mesh(0.42, 0.26, 10), Vector3.ZERO,
				WB.mat(Color(0.08, 0.08, 0.08), 0.2, 0.7))
			wm.rotation.z = PI * 0.5
			_wheels.append(wheel)
		WB.mesh_node(self, WB.box_mesh(Vector3(0.4, 0.3, 0.1)), Vector3(-0.6, 0.8, -2.0),
			WB.mat(Color(1.0, 0.9, 0.5), 0.0, 0.5, Color(1.0, 0.85, 0.3), 2.0))
		WB.mesh_node(self, WB.box_mesh(Vector3(0.4, 0.3, 0.1)), Vector3(0.6, 0.8, -2.0),
			WB.mat(Color(1.0, 0.9, 0.5), 0.0, 0.5, Color(1.0, 0.85, 0.3), 2.0))

	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.0, 1.4, 4.0)
	cs.shape = shape
	cs.position = Vector3(0, 0.7, 0)
	add_child(cs)

func interact(player: Node3D) -> void:
	_player = player
	GameState.active_vehicle = self
	if player.has_method("_enter_vehicle"):
		player._enter_vehicle(self)
	GameState.log_msg("Вы сели в «%s». Стик — езда, [ДЕЙСТВИЕ] — выйти." % vehicle_name)

func _physics_process(delta: float) -> void:
	if GameState.active_vehicle != self:
		velocity.x = move_toward(velocity.x, 0.0, 6.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 6.0 * delta)
		if not is_flying and not is_on_floor():
			velocity.y -= gravity * delta
		move_and_slide()
		return

	if not is_flying and not is_on_floor():
		velocity.y -= gravity * delta

	var throttle := Input.get_axis("move_back", "move_forward")
	var steer := Input.get_axis("move_right", "move_left")
	var touch := Vector2.ZERO
	if is_instance_valid(_player):
		touch = _player.get("touch_move_vec")
		if is_flying:
			if Input.is_action_pressed("jump"):
				velocity.y = lift_power
			elif Input.is_action_pressed("crouch"):
				velocity.y = -lift_power
			else:
				velocity.y = move_toward(velocity.y, 0.0, 6.0 * delta)

	if touch.length() > 0.05:
		throttle = -touch.y
		steer = -touch.x

	rotate_y(steer * turn_speed * delta)
	var forward := -transform.basis.z
	# Стойла гильдии: транспорт на 20% быстрее.
	var speed := max_speed * (1.0 + GuildManager.building_bonus("vehicle"))
	velocity.x = forward.x * throttle * speed
	velocity.z = forward.z * throttle * speed
	if is_flying and not touch.is_zero_approx():
		rotation.z = lerp_angle(rotation.z, -steer * 0.22, 4.0 * delta)
	else:
		rotation.z = lerp_angle(rotation.z, 0.0, 4.0 * delta)

	for w in _wheels:
		w.rotation.x += throttle * delta * 6.0
	move_and_slide()

func _exit(player: Node3D) -> void:
	if GameState.active_vehicle == self:
		GameState.active_vehicle = null
	if player.has_method("_exit_vehicle"):
		player._exit_vehicle()
