extends CharacterBody3D
class_name VehicleBase

@export var max_speed: float = 16.0
@export var turn_speed: float = 2.2
@export var is_flying: bool = false

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity") * 2.0

func _ready() -> void:
	add_to_group("interactable")

func interact(player: Node3D) -> void:
	GameState.active_vehicle = self
	player.visible = false
	player.get_node("CollisionShape3D").disabled = true
	GameState.log_msg("Вы сели в %s. [WASD] — езда, [F] — выйти." % name)

func _physics_process(delta: float) -> void:
	if not is_flying and not is_on_floor():
		velocity.y -= gravity * delta

	if GameState.active_vehicle != self:
		velocity.x = move_toward(velocity.x, 0, 10.0 * delta)
		velocity.z = move_toward(velocity.z, 0, 10.0 * delta)
		move_and_slide()
		return

	var throttle := Input.get_axis("move_back", "move_forward")
	var steer := Input.get_axis("move_right", "move_left")

	rotate_y(steer * turn_speed * delta)
	var forward := -transform.basis.z
	velocity.x = forward.x * throttle * max_speed
	velocity.z = forward.z * throttle * max_speed

	if is_flying:
		var lift := 0.0
		if Input.is_action_pressed("jump"):
			lift = 8.0
		elif Input.is_action_pressed("crouch"):
			lift = -8.0
		velocity.y = lift

	move_and_slide()
