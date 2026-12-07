extends SceneTree

# Собирает рабочие сцены проекта из кода.
# Запуск: godot --headless --path . --script res://tools/GenerateScenes.gd

const PLAYER_SCRIPT := "res://scenes/player/Player.gd"
const HUD_SCRIPT := "res://scenes/player/Hud.gd"
const ENEMY_SCRIPT := "res://scenes/enemies/Enemy.gd"
const WORKBENCH_SCRIPT := "res://scenes/props/Workbench.gd"
const LOOT_SCRIPT := "res://scenes/props/LootItem.gd"
const VEHICLE_SCRIPT := "res://scenes/vehicles/VehicleBase.gd"
const ART_DIRECTOR := "res://scenes/world/ArtDirector.gd"
const Toon = preload("res://scenes/world/Toon.gd")

func _initialize() -> void:
	_generate_player()
	_generate_enemy()
	_generate_workbench()
	_generate_loot()
	_generate_vehicles()
	_generate_camp()
	_generate_ruins()
	print("[GenerateScenes] Готово.")
	quit()

# ---------------------------------------------------------------- helpers

func _save(root: Node, path: String) -> void:
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err != OK:
		push_error("pack failed for %s: %s" % [path, error_string(err)])
		return
	err = ResourceSaver.save(packed, path)
	print("[GenerateScenes] %s -> %s" % [path, error_string(err)])

func _mat(color: Color, metallic: float = 0.0, roughness: float = 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m

func _emissive_mat(color: Color, energy: float = 2.0) -> StandardMaterial3D:
	var m := _mat(color)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m

func _mesh(parent: Node, node_name: String, mesh: PrimitiveMesh, pos: Vector3, material: Material, owner_node: Node) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mesh.material = material
	mi.position = pos
	parent.add_child(mi)
	mi.owner = owner_node
	return mi

func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m

func _cylinder(radius: float, height: float, segments: int = 12) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = segments
	return m

func _sphere(radius: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	return m

func _capsule(radius: float, height: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	return m

func _cone(radius: float, height: float, segments: int = 8) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = 0.0
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = segments
	return m

func _frustum(top_radius: float, bottom_radius: float, height: float, segments: int = 10) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top_radius
	m.bottom_radius = bottom_radius
	m.height = height
	m.radial_segments = segments
	return m

func _static_box(parent: Node, node_name: String, size: Vector3, pos: Vector3, color: Color, owner_node: Node) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	parent.add_child(body)
	body.owner = owner_node

	_mesh(body, "Mesh", _box(size), Vector3.ZERO, _mat(color), owner_node)

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	cs.owner = owner_node
	return body

func _decor_box(parent: Node, node_name: String, size: Vector3, pos: Vector3, color: Color, owner_node: Node, rot_y: float = 0.0) -> MeshInstance3D:
	var mi := _mesh(parent, node_name, _box(size), pos, _mat(color), owner_node)
	mi.rotation_degrees.y = rot_y
	return mi

func _tree(parent: Node, x: float, z: float, s: float, owner_node: Node, dead: bool = false) -> void:
	var root := Node3D.new()
	root.name = "Tree"
	root.position = Vector3(x, 0, z)
	root.scale = Vector3(s, s, s)
	parent.add_child(root)
	root.owner = owner_node

	var trunk_color := Color(0.28, 0.19, 0.12) if not dead else Color(0.25, 0.22, 0.19)
	var leaf_color := Color(0.24, 0.48, 0.22) if not dead else Color(0.36, 0.34, 0.29)
	_mesh(root, "Trunk", _cylinder(0.18, 2.2, 8), Vector3(0, 1.1, 0), _mat(trunk_color), owner_node)
	_mesh(root, "Crown", _sphere(1.15), Vector3(0, 2.65, 0), _mat(leaf_color), owner_node)
	if not dead:
		_mesh(root, "Crown2", _sphere(0.8), Vector3(0.55, 2.25, 0.25), _mat(leaf_color.lightened(0.12)), owner_node)

func _rock(parent: Node, x: float, z: float, s: float, owner_node: Node) -> void:
	var root := Node3D.new()
	root.name = "Rock"
	root.position = Vector3(x, 0, z)
	root.scale = Vector3(s, s * 0.7, s)
	parent.add_child(root)
	root.owner = owner_node
	_mesh(root, "Stone", _sphere(0.8), Vector3(0, 0.55, 0), _mat(Color(0.42, 0.41, 0.39)), owner_node)

func _campfire(parent: Node, x: float, z: float, owner_node: Node) -> void:
	var root := Node3D.new()
	root.name = "Campfire"
	root.position = Vector3(x, 0, z)
	parent.add_child(root)
	root.owner = owner_node

	var wood := _mat(Color(0.24, 0.15, 0.09))
	for i in 6:
		var a := TAU * float(i) / 6.0
		var log_mesh := _mesh(root, "Log", _cylinder(0.08, 0.9, 6),
			Vector3(cos(a) * 0.32, 0.16, sin(a) * 0.32), wood, owner_node)
		log_mesh.rotation_degrees = Vector3(0, rad_to_deg(a), 90)
	_mesh(root, "Ember", _sphere(0.3), Vector3(0, 0.16, 0),
		_emissive_mat(Color(1.0, 0.45, 0.08), 4.0), owner_node)

	var light := OmniLight3D.new()
	light.name = "FireLight"
	light.position = Vector3(0, 0.9, 0)
	light.light_color = Color(1.0, 0.55, 0.2)
	light.light_energy = 2.4
	light.omni_range = 9.0
	root.add_child(light)
	light.owner = owner_node

func _fence(parent: Node, z: float, owner_node: Node, x_start: float = -12.0, x_end: float = 12.0) -> void:
	var root := Node3D.new()
	root.name = "Fence"
	parent.add_child(root)
	root.owner = owner_node
	var wood := _mat(Color(0.38, 0.26, 0.16))
	var x := x_start
	while x <= x_end:
		_mesh(root, "Post", _cylinder(0.07, 1.4, 6), Vector3(x, 0.7, z), wood, owner_node)
		x += 2.0
	var length := x_end - x_start
	_mesh(root, "RailTop", _box(Vector3(length, 0.1, 0.1)), Vector3((x_start + x_end) * 0.5, 1.05, z), wood, owner_node)
	_mesh(root, "RailLow", _box(Vector3(length, 0.1, 0.1)), Vector3((x_start + x_end) * 0.5, 0.55, z), wood, owner_node)

func _instance(path: String, parent: Node, pos: Vector3, owner_node: Node) -> Node:
	var packed: PackedScene = load(path)
	if packed == null:
		push_error("Не удалось загрузить сцену: " + path)
		return null
	var n := packed.instantiate()
	n.position = pos
	parent.add_child(n)
	n.owner = owner_node
	return n

# ---------------------------------------------------------------- player

func _part(parent: Node, node_name: String, mesh: PrimitiveMesh, pos: Vector3,
		material: Material, owner_node: Node, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := _mesh(parent, node_name, mesh, pos, material, owner_node)
	mi.rotation_degrees = rot_deg
	return mi

func _generate_player() -> void:
	var root := CharacterBody3D.new()
	root.name = "Player"
	root.set_script(load(PLAYER_SCRIPT))

	var visual := Node3D.new()
	visual.name = "VisualPivot"
	root.add_child(visual)
	visual.owner = root

	var armor := Toon.material(Color(0.33, 0.45, 0.31), Color(0.03, 0.04, 0.03), 0.34, 0.016)
	var armor_dark := Toon.material(Color(0.24, 0.34, 0.23), Color(0.03, 0.04, 0.03), 0.28, 0.016)
	var cloth := Toon.material(Color(0.15, 0.17, 0.15), Color(0.02, 0.02, 0.03), 0.2, 0.014)
	var leather := Toon.material(Color(0.23, 0.16, 0.10), Color(0.02, 0.02, 0.03), 0.18, 0.014)
	var skin := Toon.material(Color(0.87, 0.69, 0.54), Color(0.05, 0.03, 0.02), 0.16, 0.012)
	var hair := Toon.material(Color(0.14, 0.10, 0.08), Color(0.02, 0.02, 0.02), 0.22, 0.012)
	var boots := Toon.material(Color(0.14, 0.13, 0.11), Color(0.02, 0.02, 0.02), 0.2, 0.014)
	var visor := Toon.emissive(Color(0.95, 0.72, 0.30), Color(1.0, 0.62, 0.18), 1.25, 0.008)
	var gun_metal := Toon.metal(Color(0.22, 0.23, 0.24), 0.01)

	var hips := Node3D.new()
	hips.name = "Hips"
	hips.position = Vector3(0, 0.72, 0)
	visual.add_child(hips)
	hips.owner = root

	_part(hips, "Pelvis", _box(Vector3(0.42, 0.24, 0.32)), Vector3.ZERO, armor_dark, root)
	_part(hips, "Belt", _box(Vector3(0.46, 0.10, 0.34)), Vector3(0, 0.08, 0), leather, root)
	_part(hips, "Torso", _capsule(0.26, 0.62), Vector3(0, 0.34, 0), armor, root)
	_part(hips, "ChestPlate", _box(Vector3(0.52, 0.38, 0.36)), Vector3(0, 0.38, 0), armor_dark, root)
	_part(hips, "ChestLamp", _box(Vector3(0.08, 0.08, 0.03)), Vector3(0.14, 0.42, 0.19), visor, root)
	_part(hips, "Mantle", _frustum(0.30, 0.54, 0.22, 10), Vector3(0, 0.60, 0), cloth, root)
	_part(hips, "Neck", _cylinder(0.09, 0.12, 8), Vector3(0, 0.66, 0), skin, root)
	_part(hips, "Cloak", _box(Vector3(0.52, 0.95, 0.06)), Vector3(0, -0.02, -0.24), cloth, root, Vector3(-7, 0, 0))
	_part(hips, "Backpack", _box(Vector3(0.40, 0.50, 0.22)), Vector3(0, 0.32, -0.30), leather, root)
	_part(hips, "BackpackTop", _box(Vector3(0.32, 0.12, 0.18)), Vector3(0, 0.60, -0.29), cloth, root)

	var head_pivot := Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0, 0.70, 0)
	hips.add_child(head_pivot)
	head_pivot.owner = root

	var head := _part(head_pivot, "Head", _sphere(0.23), Vector3(0, 0.15, 0), skin, root)
	head.scale = Vector3(0.96, 1.04, 0.94)
	var hair_mesh := _part(head_pivot, "Hair", _sphere(0.24), Vector3(0, 0.25, -0.02), hair, root)
	hair_mesh.scale = Vector3(1.0, 0.52, 1.0)
	for i in 5:
		var ang := -0.8 + float(i) * 0.4
		_part(head_pivot, "HairSpike%d" % i, _cone(0.055, 0.20, 5),
			Vector3(sin(ang) * 0.15, 0.33, -0.07 + cos(ang) * 0.04), hair, root,
			Vector3(-46, rad_to_deg(ang), 10 - float(i) * 6))
	_part(head_pivot, "Visor", _box(Vector3(0.30, 0.06, 0.06)), Vector3(0, 0.16, 0.20), visor, root)
	_part(head_pivot, "VisorFrame", _box(Vector3(0.34, 0.09, 0.05)), Vector3(0, 0.16, 0.17), leather, root)
	_part(head_pivot, "Comm", _box(Vector3(0.06, 0.12, 0.08)), Vector3(0.23, 0.13, 0.02), gun_metal, root)

	var arm_l := Node3D.new()
	arm_l.name = "ArmL"
	arm_l.position = Vector3(-0.37, 0.48, 0)
	arm_l.rotation_degrees.z = 8.0
	hips.add_child(arm_l)
	arm_l.owner = root
	_part(arm_l, "Pauldron", _sphere(0.17), Vector3(0, 0.03, 0), armor_dark, root).scale = Vector3(1.1, 0.8, 1.05)
	_part(arm_l, "UpperArm", _capsule(0.10, 0.34), Vector3(0, -0.20, 0), cloth, root)
	_part(arm_l, "Forearm", _capsule(0.09, 0.30), Vector3(0, -0.42, 0), leather, root)
	_part(arm_l, "Hand", _sphere(0.09), Vector3(0, -0.58, 0.02), skin, root)

	var arm_r := Node3D.new()
	arm_r.name = "ArmR"
	arm_r.position = Vector3(0.37, 0.48, 0)
	arm_r.rotation_degrees.z = -8.0
	hips.add_child(arm_r)
	arm_r.owner = root
	_part(arm_r, "Pauldron", _sphere(0.17), Vector3(0, 0.03, 0), armor_dark, root).scale = Vector3(1.1, 0.8, 1.05)
	_part(arm_r, "UpperArm", _capsule(0.10, 0.34), Vector3(0, -0.20, 0), cloth, root)
	_part(arm_r, "Forearm", _capsule(0.09, 0.30), Vector3(0, -0.42, 0), leather, root)
	_part(arm_r, "Hand", _sphere(0.09), Vector3(0, -0.58, 0.02), skin, root)
	_part(arm_r, "Gun", _box(Vector3(0.12, 0.14, 0.62)), Vector3(0, -0.58, 0.22), gun_metal, root)
	_part(arm_r, "GunBarrel", _cylinder(0.035, 0.34, 8), Vector3(0, -0.56, 0.55), gun_metal, root, Vector3(90, 0, 0))
	_part(arm_r, "GunStock", _box(Vector3(0.10, 0.12, 0.22)), Vector3(0, -0.60, -0.08), leather, root)

	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.name = "LegL" if side < 0.0 else "LegR"
		leg.position = Vector3(side * 0.14, -0.02, 0)
		hips.add_child(leg)
		leg.owner = root
		_part(leg, "Thigh", _capsule(0.12, 0.34), Vector3(0, -0.20, 0), armor_dark, root)
		_part(leg, "Shin", _capsule(0.10, 0.30), Vector3(0, -0.44, 0), boots, root)
		_part(leg, "Boot", _box(Vector3(0.20, 0.16, 0.34)), Vector3(0, -0.62, 0.05), boots, root)

	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	col.position = Vector3(0, 0.9, 0)
	var cshape := CapsuleShape3D.new()
	cshape.radius = 0.35
	cshape.height = 1.7
	col.shape = cshape
	root.add_child(col)
	col.owner = root

	var cam_pivot := Node3D.new()
	cam_pivot.name = "CameraPivot"
	cam_pivot.position = Vector3(0, 1.0, 0)
	root.add_child(cam_pivot)
	cam_pivot.owner = root

	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 12.0
	cam.position = Vector3(0, 21, 30)
	cam.rotation_degrees = Vector3(-35, 0, 0)
	cam_pivot.add_child(cam)
	cam.owner = root

	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(load(HUD_SCRIPT))
	root.add_child(hud)
	hud.owner = root

	_save(root, "res://scenes/player/Player.tscn")

# ---------------------------------------------------------------- enemy

func _generate_enemy() -> void:
	var root := CharacterBody3D.new()
	root.name = "Enemy"
	root.set_script(load(ENEMY_SCRIPT))

	var visual := Node3D.new()
	visual.name = "VisualPivot"
	root.add_child(visual)
	visual.owner = root

	var hide := Toon.material(Color(0.46, 0.33, 0.23), Color(0.03, 0.02, 0.02), 0.22, 0.014)
	var hide_dark := Toon.material(Color(0.31, 0.22, 0.16), Color(0.02, 0.02, 0.02), 0.2, 0.014)
	var rust := Toon.material(Color(0.42, 0.20, 0.13), Color(0.03, 0.02, 0.02), 0.3, 0.016)
	var rag := Toon.material(Color(0.22, 0.19, 0.15), Color(0.02, 0.02, 0.02), 0.18, 0.012)
	var bone := Toon.material(Color(0.74, 0.69, 0.56), Color(0.04, 0.03, 0.02), 0.2, 0.012)
	var eye := Toon.emissive(Color(1.0, 0.22, 0.12), Color(1.0, 0.1, 0.06), 3.2, 0.006)

	var hips := Node3D.new()
	hips.name = "Hips"
	hips.position = Vector3(0, 0.78, 0)
	visual.add_child(hips)
	hips.owner = root

	_part(hips, "Pelvis", _box(Vector3(0.48, 0.26, 0.34)), Vector3.ZERO, hide_dark, root)
	_part(hips, "Loincloth", _box(Vector3(0.40, 0.34, 0.10)), Vector3(0, -0.14, 0.20), rag, root, Vector3(8, 0, 0))
	_part(hips, "Belt", _box(Vector3(0.52, 0.08, 0.36)), Vector3(0, 0.08, 0), rust, root)

	var chest := Node3D.new()
	chest.name = "ChestPivot"
	chest.position = Vector3(0, 0.20, 0)
	chest.rotation_degrees.x = 16.0
	hips.add_child(chest)
	chest.owner = root

	_part(chest, "Torso", _capsule(0.30, 0.66), Vector3(0, 0.30, 0), hide, root)
	_part(chest, "ChestPlate", _box(Vector3(0.56, 0.34, 0.36)), Vector3(0, 0.36, 0.02), rust, root)
	_part(chest, "BackRags", _box(Vector3(0.44, 0.52, 0.08)), Vector3(0, 0.24, -0.24), rag, root, Vector3(-10, 0, 0))
	_part(chest, "SpineSpike", _cone(0.08, 0.30, 5), Vector3(0, 0.52, -0.20), bone, root, Vector3(-32, 0, 0))
	_part(chest, "SpineSpike2", _cone(0.06, 0.24, 5), Vector3(0, 0.34, -0.26), bone, root, Vector3(-38, 0, 0))
	for side in [-1.0, 1.0]:
		_part(chest, "ShoulderSpike", _cone(0.10, 0.34, 5),
			Vector3(side * 0.36, 0.52, 0.0), bone, root, Vector3(0, 0, side * -28))

	var head_pivot := Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0, 0.64, 0.05)
	head_pivot.rotation_degrees.x = -12.0
	chest.add_child(head_pivot)
	head_pivot.owner = root

	var head := _part(head_pivot, "Head", _sphere(0.24), Vector3(0, 0.14, 0), hide, root)
	head.scale = Vector3(1.0, 1.06, 1.05)
	_part(head_pivot, "Jaw", _box(Vector3(0.28, 0.12, 0.20)), Vector3(0, 0.01, 0.12), hide_dark, root)
	_part(head_pivot, "Brow", _box(Vector3(0.32, 0.07, 0.08)), Vector3(0, 0.20, 0.19), hide_dark, root)
	_part(head_pivot, "EyeL", _sphere(0.045), Vector3(-0.09, 0.14, 0.21), eye, root)
	_part(head_pivot, "EyeR", _sphere(0.045), Vector3(0.09, 0.14, 0.21), eye, root)
	_part(head_pivot, "Mask", _box(Vector3(0.18, 0.12, 0.10)), Vector3(0, 0.04, 0.22), rust, root)
	_part(head_pivot, "MaskHose", _cylinder(0.025, 0.18, 6), Vector3(0.10, -0.03, 0.24), hide_dark, root, Vector3(28, 0, 12))
	for i in 3:
		_part(head_pivot, "Crest%d" % i, _cone(0.05, 0.22, 4),
			Vector3(-0.08 + float(i) * 0.08, 0.30, -0.05), bone, root,
			Vector3(-24, 0, -12 + float(i) * 12))

	for side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.name = "ArmL" if side < 0.0 else "ArmR"
		arm.position = Vector3(side * 0.40, 0.46, 0)
		arm.rotation_degrees.z = side * 9.0
		chest.add_child(arm)
		arm.owner = root
		_part(arm, "Pauldron", _sphere(0.18), Vector3(0, 0.02, 0), rust, root).scale = Vector3(1.15, 0.85, 1.05)
		_part(arm, "UpperArm", _capsule(0.11, 0.36), Vector3(0, -0.20, 0), hide, root)
		_part(arm, "Wrap", _box(Vector3(0.16, 0.14, 0.16)), Vector3(0, -0.34, 0), rag, root)
		_part(arm, "Forearm", _capsule(0.10, 0.34), Vector3(0, -0.44, 0.02), hide_dark, root)
		_part(arm, "Hand", _sphere(0.10), Vector3(0, -0.62, 0.05), hide, root)
		for c in 3:
			_part(arm, "Claw%d" % c, _cone(0.026, 0.18, 4),
				Vector3(-0.06 + float(c) * 0.06, -0.72, 0.10), bone, root, Vector3(12, 0, -8 + float(c) * 8))

	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.name = "LegL" if side < 0.0 else "LegR"
		leg.position = Vector3(side * 0.17, -0.04, 0)
		hips.add_child(leg)
		leg.owner = root
		_part(leg, "Thigh", _capsule(0.13, 0.38), Vector3(0, -0.22, 0), hide_dark, root)
		_part(leg, "ThighRag", _box(Vector3(0.24, 0.20, 0.20)), Vector3(0, -0.14, 0.03), rag, root)
		_part(leg, "Shin", _capsule(0.105, 0.34), Vector3(0, -0.47, 0), hide, root)
		_part(leg, "Foot", _box(Vector3(0.20, 0.15, 0.34)), Vector3(0, -0.67, 0.07), hide_dark, root)

	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	col.position = Vector3(0, 0.95, 0)
	var shape := CapsuleShape3D.new()
	shape.radius = 0.42
	shape.height = 1.8
	col.shape = shape
	root.add_child(col)
	col.owner = root

	_save(root, "res://scenes/enemies/Enemy.tscn")

# ---------------------------------------------------------------- props

func _generate_workbench() -> void:
	var root := Area3D.new()
	root.name = "Workbench"
	root.set_script(load(WORKBENCH_SCRIPT))

	_mesh(root, "Table", _box(Vector3(2.2, 0.25, 1.0)), Vector3(0, 0.9, 0), _mat(Color(0.48, 0.28, 0.14)), root)
	_mesh(root, "LegL", _box(Vector3(0.18, 0.9, 0.18)), Vector3(-0.9, 0.45, 0), _mat(Color(0.3, 0.2, 0.12)), root)
	_mesh(root, "LegR", _box(Vector3(0.18, 0.9, 0.18)), Vector3(0.9, 0.45, 0), _mat(Color(0.3, 0.2, 0.12)), root)
	_mesh(root, "Toolbox", _box(Vector3(0.55, 0.22, 0.3)), Vector3(-0.55, 1.14, 0), _mat(Color(0.55, 0.12, 0.1), 0.5, 0.4), root)
	_mesh(root, "Lamp", _sphere(0.12), Vector3(0.65, 1.25, 0), _emissive_mat(Color(1.0, 0.78, 0.35), 3.0), root)

	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.2, 1.3, 1.0)
	cs.shape = shape
	cs.position = Vector3(0, 0.65, 0)
	root.add_child(cs)
	cs.owner = root

	_save(root, "res://scenes/props/Workbench.tscn")

func _generate_loot() -> void:
	var root := Area3D.new()
	root.name = "LootItem"
	root.set_script(load(LOOT_SCRIPT))

	_mesh(root, "Crate", _box(Vector3(0.5, 0.5, 0.5)), Vector3(0, 0.3, 0), _emissive_mat(Color(0.95, 0.72, 0.18), 1.2), root)
	_mesh(root, "Glow", _sphere(0.35), Vector3(0, 0.3, 0), _emissive_mat(Color(1.0, 0.85, 0.3), 1.8), root)

	var cs := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 1.4
	cs.shape = shape
	cs.position = Vector3(0, 0.3, 0)
	root.add_child(cs)
	cs.owner = root

	_save(root, "res://scenes/props/LootItem.tscn")

# ---------------------------------------------------------------- vehicles

func _generate_vehicles() -> void:
	_generate_car()
	_generate_bike()
	_generate_heli()
	_generate_tank()

func _vehicle_root(vehicle_name: String, speed: float, turn: float, flying: bool) -> CharacterBody3D:
	var root := CharacterBody3D.new()
	root.name = vehicle_name
	root.set_script(load(VEHICLE_SCRIPT))
	root.set("max_speed", speed)
	root.set("turn_speed", turn)
	root.set("is_flying", flying)
	return root

func _vehicle_collision(root: CharacterBody3D, size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	cs.position = pos
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	root.add_child(cs)
	cs.owner = root

func _wheel(parent: Node, pos: Vector3, radius: float, owner_node: Node) -> void:
	var mi := _mesh(parent, "Wheel", _cylinder(radius, 0.16, 12), pos, _mat(Color(0.08, 0.08, 0.08), 0.2, 0.5), owner_node)
	mi.rotation_degrees.z = 90.0

func _generate_car() -> void:
	var root := _vehicle_root("Car", 18.0, 2.2, false)
	_mesh(root, "Body", _box(Vector3(2.2, 0.9, 4.2)), Vector3(0, 0.8, 0), _mat(Color(0.55, 0.16, 0.16), 0.3, 0.55), root)
	_mesh(root, "Cabin", _box(Vector3(1.7, 0.65, 1.9)), Vector3(0, 1.45, -0.2), _mat(Color(0.13, 0.15, 0.16), 0.4, 0.3), root)
	_mesh(root, "Glass", _box(Vector3(1.55, 0.35, 0.06)), Vector3(0, 1.5, 0.78), _mat(Color(0.35, 0.55, 0.65), 0.1, 0.1), root)
	_wheel(root, Vector3(-1.05, 0.35, -1.35), 0.35, root)
	_wheel(root, Vector3(1.05, 0.35, -1.35), 0.35, root)
	_wheel(root, Vector3(-1.05, 0.35, 1.35), 0.35, root)
	_wheel(root, Vector3(1.05, 0.35, 1.35), 0.35, root)
	_vehicle_collision(root, Vector3(2.2, 1.8, 4.2), Vector3(0, 0.9, 0))
	_save(root, "res://scenes/vehicles/Car.tscn")

func _generate_bike() -> void:
	var root := _vehicle_root("Bike", 24.0, 3.2, false)
	_mesh(root, "Frame", _box(Vector3(0.35, 0.35, 1.8)), Vector3(0, 0.7, 0), _mat(Color(0.72, 0.22, 0.18), 0.4, 0.4), root)
	_mesh(root, "Tank", _box(Vector3(0.4, 0.28, 0.6)), Vector3(0, 0.95, -0.3), _mat(Color(0.72, 0.22, 0.18), 0.4, 0.4), root)
	_mesh(root, "Seat", _box(Vector3(0.32, 0.12, 0.55)), Vector3(0, 0.95, 0.35), _mat(Color(0.1, 0.1, 0.1)), root)
	_mesh(root, "Handlebar", _box(Vector3(0.75, 0.06, 0.06)), Vector3(0, 1.12, -0.75), _mat(Color(0.35, 0.35, 0.35), 0.8, 0.2), root)
	_wheel(root, Vector3(0, 0.35, -0.9), 0.35, root)
	_wheel(root, Vector3(0, 0.35, 0.9), 0.35, root)
	_vehicle_collision(root, Vector3(0.8, 1.3, 2.2), Vector3(0, 0.65, 0))
	_save(root, "res://scenes/vehicles/Bike.tscn")

func _generate_heli() -> void:
	var root := _vehicle_root("Heli", 20.0, 2.0, true)
	_mesh(root, "Body", _box(Vector3(2.0, 1.2, 4.4)), Vector3(0, 1.0, 0), _mat(Color(0.18, 0.35, 0.38), 0.3, 0.5), root)
	_mesh(root, "Cabin", _box(Vector3(1.5, 0.8, 1.4)), Vector3(0, 1.6, -0.5), _mat(Color(0.2, 0.4, 0.45), 0.3, 0.35), root)
	_mesh(root, "Tail", _box(Vector3(0.25, 0.25, 2.6)), Vector3(0, 1.15, 2.6), _mat(Color(0.18, 0.35, 0.38)), root)
	_mesh(root, "Rotor", _box(Vector3(5.2, 0.06, 0.18)), Vector3(0, 2.1, 0), _mat(Color(0.12, 0.12, 0.12)), root)
	_mesh(root, "Rotor2", _box(Vector3(0.18, 0.06, 5.2)), Vector3(0, 2.1, 0), _mat(Color(0.12, 0.12, 0.12)), root)
	_mesh(root, "SkidL", _box(Vector3(0.12, 0.12, 2.4)), Vector3(-0.75, 0.15, 0), _mat(Color(0.2, 0.2, 0.2)), root)
	_mesh(root, "SkidR", _box(Vector3(0.12, 0.12, 2.4)), Vector3(0.75, 0.15, 0), _mat(Color(0.2, 0.2, 0.2)), root)
	_vehicle_collision(root, Vector3(2.2, 1.8, 4.6), Vector3(0, 1.2, 0))
	_save(root, "res://scenes/vehicles/Heli.tscn")

func _generate_tank() -> void:
	var root := _vehicle_root("Tank", 11.0, 1.5, false)
	_mesh(root, "Hull", _box(Vector3(3.2, 0.9, 5.0)), Vector3(0, 0.8, 0), _mat(Color(0.32, 0.36, 0.22), 0.4, 0.6), root)
	_mesh(root, "Turret", _box(Vector3(1.8, 0.7, 2.0)), Vector3(0, 1.55, -0.2), _mat(Color(0.28, 0.32, 0.2), 0.4, 0.6), root)
	_mesh(root, "Barrel", _cylinder(0.12, 2.8, 8), Vector3(0, 1.65, 1.4), _mat(Color(0.2, 0.22, 0.16), 0.6, 0.3), root).rotation_degrees.x = 90.0
	_mesh(root, "TrackL", _box(Vector3(0.65, 0.9, 5.2)), Vector3(-1.65, 0.45, 0), _mat(Color(0.13, 0.13, 0.13)), root)
	_mesh(root, "TrackR", _box(Vector3(0.65, 0.9, 5.2)), Vector3(1.65, 0.45, 0), _mat(Color(0.13, 0.13, 0.13)), root)
	_vehicle_collision(root, Vector3(3.6, 2.2, 5.4), Vector3(0, 1.1, 0))
	_save(root, "res://scenes/vehicles/Tank.tscn")

# ---------------------------------------------------------------- locations

func _add_environment(parent: Node, owner_node: Node, sky: Color, sun_energy: float, fog: bool = true) -> void:
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.74, 0.78)
	env.ambient_light_energy = 0.65
	if fog:
		env.fog_enabled = true
		env.fog_light_color = sky.lightened(0.1)
		env.fog_density = 0.008
	we.environment = env
	parent.add_child(we)
	we.owner = owner_node

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_energy = sun_energy
	sun.shadow_enabled = true
	parent.add_child(sun)
	sun.owner = owner_node

func _add_art_director(parent: Node, profile: String) -> void:
	var art := Node3D.new()
	art.name = "ArtDirector"
	art.set_script(load(ART_DIRECTOR))
	art.set("profile", profile)
	parent.add_child(art)
	art.owner = parent

func _generate_camp() -> void:
	var root := Node3D.new()
	root.name = "Camp"
	_add_environment(root, root, Color(0.45, 0.58, 0.72), 1.25)

	_static_box(root, "Ground", Vector3(60, 0.4, 60), Vector3(0, -0.2, 0), Color(0.32, 0.45, 0.24), root)
	_static_box(root, "GaragePad", Vector3(8, 0.16, 8), Vector3(-6, 0.08, -6), Color(0.2, 0.2, 0.2), root)
	_static_box(root, "WallBack", Vector3(8, 4, 0.4), Vector3(-6, 2, -10), Color(0.42, 0.28, 0.22), root)
	_static_box(root, "WallLeft", Vector3(0.4, 4, 8), Vector3(-10, 2, -6), Color(0.42, 0.28, 0.22), root)
	_static_box(root, "Crate", Vector3(1.2, 1.2, 1.2), Vector3(5, 0.6, -6), Color(0.45, 0.31, 0.16), root)
	_static_box(root, "Crate2", Vector3(0.9, 0.9, 0.9), Vector3(6.1, 0.45, -6.2), Color(0.5, 0.35, 0.18), root)

	_fence(root, 2.0, root, -12.0, 12.0)
	_tree(root, 10, -10, 1.2, root)
	_tree(root, 12, -8, 0.9, root)
	_tree(root, -15, 5, 1.5, root)
	_rock(root, 8, 2, 1.2, root)
	_rock(root, -5, 8, 0.8, root)
	_campfire(root, 3.5, -4.0, root)

	_instance("res://scenes/player/Player.tscn", root, Vector3(0, 0.1, 0), root)
	_instance("res://scenes/enemies/Enemy.tscn", root, Vector3(9, 0.1, 7), root)
	_instance("res://scenes/enemies/Enemy.tscn", root, Vector3(-12, 0.1, -4), root)
	_instance("res://scenes/enemies/Enemy.tscn", root, Vector3(-7, 0.1, 9), root)
	_instance("res://scenes/props/Workbench.tscn", root, Vector3(-7, 0.0, -8.5), root)

	var loot := _instance("res://scenes/props/LootItem.tscn", root, Vector3(2, 0.0, -2), root)
	if loot:
		loot.set("scrap_amount", 4)
		loot.set("ammo_amount", 6)
	var loot2 := _instance("res://scenes/props/LootItem.tscn", root, Vector3(13, 0.0, 3), root)
	if loot2:
		loot2.set("scrap_amount", 7)
		loot2.set("ammo_amount", 10)

	_instance("res://scenes/vehicles/Car.tscn", root, Vector3(-4.5, 0.1, 5.5), root)
	_instance("res://scenes/vehicles/Bike.tscn", root, Vector3(0, 0.1, 5.5), root)
	_instance("res://scenes/vehicles/Tank.tscn", root, Vector3(4.5, 0.1, 5.5), root)
	_instance("res://scenes/vehicles/Heli.tscn", root, Vector3(10, 0.1, 5.5), root)

	_add_art_director(root, "camp")
	_save(root, "res://scenes/locations/Camp.tscn")

func _generate_ruins() -> void:
	var root := Node3D.new()
	root.name = "Ruins"
	_add_environment(root, root, Color(0.24, 0.2, 0.2), 0.8)

	_static_box(root, "Ground", Vector3(60, 0.4, 60), Vector3(0, -0.2, 0), Color(0.24, 0.17, 0.15), root)
	_static_box(root, "Rubble1", Vector3(6, 2, 0.5), Vector3(-5, 1, -5), Color(0.3, 0.29, 0.27), root)
	_static_box(root, "Rubble2", Vector3(0.5, 3, 4), Vector3(8, 1.5, 2), Color(0.3, 0.29, 0.27), root)
	_static_box(root, "Rubble3", Vector3(3, 1, 3), Vector3(0, 0.5, -10), Color(0.28, 0.27, 0.25), root)
	_tree(root, 15, 15, 1.5, root, true)
	_tree(root, -12, 12, 1.2, root, true)
	_rock(root, -12, 12, 2.0, root)
	_rock(root, 10, -15, 1.5, root)

	_instance("res://scenes/player/Player.tscn", root, Vector3(0, 0.1, 5), root)
	_instance("res://scenes/enemies/Enemy.tscn", root, Vector3(-6, 0.1, -4), root)
	_instance("res://scenes/enemies/Enemy.tscn", root, Vector3(7, 0.1, 2), root)
	_instance("res://scenes/enemies/Enemy.tscn", root, Vector3(0, 0.1, -9), root)

	var loot := _instance("res://scenes/props/LootItem.tscn", root, Vector3(-5, 0.0, -5), root)
	if loot:
		loot.set("scrap_amount", 5)
		loot.set("ammo_amount", 8)
	var loot2 := _instance("res://scenes/props/LootItem.tscn", root, Vector3(8, 0.0, 2), root)
	if loot2:
		loot2.set("scrap_amount", 6)
		loot2.set("ammo_amount", 12)

	_add_art_director(root, "ruins")
	_save(root, "res://scenes/locations/Ruins.tscn")
