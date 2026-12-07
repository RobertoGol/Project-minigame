@tool
extends EditorScript

func _run() -> void:
	_setup_project_settings()
	_build_player()
	_build_enemy()
	_build_props()
	_build_vehicles()
	_build_locations()
	print("=== ПРОЕКТ ПОЛНОСТЬЮ СОБРАН! ОТКРОЙ Camp.tscn И НАЖМИ F5 ===")

func _setup_project_settings() -> void:
	ProjectSettings.set_setting("autoload/GameState", "*res://autoload/GameState.gd")
	ProjectSettings.set_setting("autoload/VatsManager", "*res://autoload/VatsManager.gd")
	ProjectSettings.set_setting("autoload/SurvivalManager", "*res://autoload/SurvivalManager.gd")

	var keys := {
		"move_forward": [KEY_W],
		"move_back":    [KEY_S],
		"move_left":    [KEY_A],
		"move_right":   [KEY_D],
		"sprint":       [KEY_SHIFT],
		"crouch":       [KEY_CTRL, KEY_C],
		"jump":         [KEY_SPACE],
		"cam_left":     [KEY_Q],
		"cam_right":    [KEY_E],
		"toggle_vats":  [KEY_TAB, KEY_V],
		"interact":     [KEY_F]
	}
	for action in keys.keys():
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var events: Array = []
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			events.append(ev)
		ProjectSettings.set_setting("input/" + action, { "deadzone": 0.5, "events": events })

	ProjectSettings.set_setting("application/run/main_scene", "res://scenes/locations/Camp.tscn")
	ProjectSettings.save()

func _save_scene(root: Node, path: String) -> void:
	var packed := PackedScene.new()
	packed.pack(root)
	ResourceSaver.save(packed, path)
	print("Сцена создана: ", path)

func _make_box(parent: Node, n: String, size: Vector3, pos: Vector3, color: Color, col := true) -> void:
	var mi := MeshInstance3D.new()
	mi.name = n
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	mi.owner = parent

	if col:
		var sb := StaticBody3D.new()
		sb.name = n + "_Col"
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		sb.add_child(cs)
		mi.add_child(sb)
		sb.owner = parent
		cs.owner = parent

func _build_player() -> void:
	var root := CharacterBody3D.new()
	root.name = "Player"
	root.set_script(load("res://scenes/player/Player.gd"))

	var vis := Node3D.new()
	vis.name = "VisualPivot"
	root.add_child(vis)
	vis.owner = root

	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.35
	cap.height = 1.6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.29, 0.42, 0.28)
	cap.material = mat
	body.mesh = cap
	body.position = Vector3(0, 0.8, 0)
	vis.add_child(body)
	body.owner = root

	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var cshape := CapsuleShape3D.new()
	cshape.radius = 0.35
	cshape.height = 1.6
	col.shape = cshape
	col.position = Vector3(0, 0.8, 0)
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
	cam.size = 14.0
	cam.position = Vector3(0, 21, 30)
	cam.rotation_degrees = Vector3(-35, 0, 0)
	cam_pivot.add_child(cam)
	cam.owner = root

	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(load("res://scenes/player/Hud.gd"))
	root.add_child(hud)
	hud.owner = root

	_save_scene(root, "res://scenes/player/Player.tscn")

func _build_enemy() -> void:
	var e := CharacterBody3D.new()
	e.name = "Enemy"
	e.set_script(load("res://scenes/enemies/Enemy.gd"))

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.8, 1.7, 0.8)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.65, 0.2, 0.2)
	bm.material = mat
	mi.mesh = bm
	mi.position = Vector3(0, 0.85, 0)
	e.add_child(mi)
	mi.owner = e

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = bm.size
	cs.shape = bs
	cs.position = mi.position
	e.add_child(cs)
	cs.owner = e

	_save_scene(e, "res://scenes/enemies/Enemy.tscn")

func _build_props() -> void:
	var wb := Area3D.new()
	wb.name = "Workbench"
	wb.set_script(load("res://scenes/props/Workbench.gd"))
	var wbm := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(2.2, 1.0, 1.0)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.72, 0.43, 0.21)
	b.material = m
	wbm.mesh = b
	wbm.position = Vector3(0, 0.5, 0)
	wb.add_child(wbm)
	wbm.owner = wb
	var wbc := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 2.5
	wbc.shape = s
	wb.add_child(wbc)
	wbc.owner = wb
	_save_scene(wb, "res://scenes/props/Workbench.tscn")

	var loot := Area3D.new()
	loot.name = "LootItem"
	loot.set_script(load("res://scenes/props/LootItem.gd"))
	var lm := MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(0.5, 0.5, 0.5)
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(0.95, 0.8, 0.2)
	lb.material = lmat
	lm.mesh = lb
	lm.position = Vector3(0, 0.25, 0)
	loot.add_child(lm)
	lm.owner = loot
	var lc := CollisionShape3D.new()
	var ls := SphereShape3D.new()
	ls.radius = 1.4
	lc.shape = ls
	loot.add_child(lc)
	lc.owner = loot
	_save_scene(loot, "res://scenes/props/LootItem.tscn")

func _build_vehicles() -> void:
	var specs := {
		"Car":  { "size": Vector3(2.2, 1.1, 4.2), "color": Color(0.23, 0.43, 0.55), "spd": 18.0, "fly": false },
		"Bike": { "size": Vector3(0.8, 1.0, 2.2), "color": Color(0.8, 0.25, 0.2),  "spd": 24.0, "fly": false },
		"Heli": { "size": Vector3(2.4, 1.8, 5.5), "color": Color(0.3, 0.45, 0.32), "spd": 20.0, "fly": true  },
		"Tank": { "size": Vector3(3.4, 1.6, 5.2), "color": Color(0.38, 0.36, 0.28),"spd": 11.0, "fly": false }
	}
	for v_name in specs.keys():
		var v := CharacterBody3D.new()
		v.name = v_name
		v.set_script(load("res://scenes/vehicles/VehicleBase.gd"))
		v.set("max_speed", specs[v_name]["spd"])
		v.set("is_flying", specs[v_name]["fly"])

		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = specs[v_name]["size"]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = specs[v_name]["color"]
		bm.material = mat
		mi.mesh = bm
		mi.position = Vector3(0, bm.size.y * 0.5, 0)
		v.add_child(mi)
		mi.owner = v

		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = bm.size
		cs.shape = bs
		cs.position = mi.position
		v.add_child(cs)
		cs.owner = v
		_save_scene(v, "res://scenes/vehicles/%s.tscn" % v_name)

func _build_locations() -> void:
	var camp := Node3D.new()
	camp.name = "Camp"
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.shadow_enabled = true
	camp.add_child(sun)
	sun.owner = camp

	_make_box(camp, "Ground", Vector3(60, 0.4, 60), Vector3(0, -0.2, 0), Color(0.36, 0.32, 0.27))
	_make_box(camp, "GaragePad", Vector3(8, 0.2, 8), Vector3(-6, 0.1, -6), Color(0.24, 0.24, 0.24))
	_make_box(camp, "WallBack", Vector3(8, 4, 0.4), Vector3(-6, 2, -10), Color(0.43, 0.28, 0.23))
	_make_box(camp, "WallLeft", Vector3(0.4, 4, 8), Vector3(-10, 2, -6), Color(0.43, 0.28, 0.23))

	var p := load("res://scenes/player/Player.tscn").instantiate()
	camp.add_child(p)
	p.owner = camp

	var wb := load("res://scenes/props/Workbench.tscn").instantiate()
	wb.position = Vector3(-7, 0.2, -8.5)
	camp.add_child(wb)
	wb.owner = camp

	var car := load("res://scenes/vehicles/Car.tscn").instantiate()
	car.position = Vector3(-4.5, 0.3, -5.5)
	camp.add_child(car)
	car.owner = camp

	var enemy := load("res://scenes/enemies/Enemy.tscn").instantiate()
	enemy.position = Vector3(8, 0.1, 6)
	camp.add_child(enemy)
	enemy.owner = camp

	var loot := load("res://scenes/props/LootItem.tscn").instantiate()
	loot.position = Vector3(3, 0.1, -4)
	camp.add_child(loot)
	loot.owner = camp

	_save_scene(camp, "res://scenes/locations/Camp.tscn")
