extends "res://scenes/vehicles/VehicleBase.gd"

## Вертолёт: летает на Jump/Crouch (или кнопках HUD), роторы крутятся.

var _rotor: Node3D

func _ready() -> void:
	vehicle_name = "Вертолёт"
	max_speed = 18.0
	is_flying = true
	gravity = 4.0
	super._ready()
	_rotor = Node3D.new()
	_rotor.position = Vector3(0, 1.55, 0)
	add_child(_rotor)
	WB.mesh_node(self, WB.cyl_mesh(0.14, 0.9, 8), Vector3(0, 1.3, 0),
		WB.tex_mat("metal", 2.0, Color(0.36, 0.44, 0.36), 0.45))
	for i in 3:
		WB.mesh_node(_rotor, WB.box_mesh(Vector3(3.6, 0.05, 0.22)), Vector3.ZERO,
			WB.mat(Color(0.15, 0.16, 0.16), 0.4, 0.6), float(i) * TAU / 3.0, false)

func _physics_process(delta: float) -> void:
	_rotor.rotation.y += 24.0 * delta
	super._physics_process(delta)
