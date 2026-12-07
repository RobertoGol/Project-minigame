extends SceneTree

# Снимки игрового мира для проверки графики (не входит в игру).
# Запуск: godot --path . --script res://tools/CaptureWorld.gd

const OUT := "C:/Users/RJ/AppData/Local/Temp/opencode/"

func _initialize() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		print("[CaptureWorld] headless mode: screenshots disabled")
		quit(0)
		return

	var camp := await _load_location("res://scenes/locations/Camp.tscn")
	if camp == null:
		quit(1)
		return
	await _shot("graphics_player")

	var player := camp.get_node_or_null("Player") as Node3D
	var enemies := get_nodes_in_group("enemies")
	if enemies.size() > 0 and enemies[0] is Node3D and player:
		var e := enemies[0] as Node3D
		player.global_position = Vector3(-3.4, 0.1, 2.2)
		e.global_position = Vector3(2.4, 0.1, -0.6)
		e.rotation.y = 0.0
		e.set_physics_process(false)
		var label := e.get_node_or_null("HpLabel") as Label3D
		if label:
			label.visible = false
		var cam := _spawn_camera(camp, Vector3(2.4, 1.45, 2.6), Vector3(2.4, 1.2, -0.6), 42.0)
		await _shot("graphics_enemy")
		cam.queue_free()

	var wide := _spawn_camera(camp, Vector3(12.0, 8.0, 16.0), Vector3(-1.0, 1.0, -1.0), 52.0)
	await _shot("graphics_camp_wide")
	wide.queue_free()

	camp.queue_free()
	for _i in 4:
		await process_frame

	var ruins := await _load_location("res://scenes/locations/Ruins.tscn")
	if ruins == null:
		quit(1)
		return
	_spawn_camera(ruins, Vector3(9.0, 4.6, 11.0), Vector3(-1.0, 1.4, -1.0), 55.0)
	await _shot("graphics_ruins_wide")

	print("[CaptureWorld] done")
	quit(0)

func _load_location(path: String) -> Node3D:
	var packed: PackedScene = load(path)
	if packed == null:
		push_error(path + " не загрузился")
		return null
	var scene := packed.instantiate() as Node3D
	root.add_child(scene)
	current_scene = scene
	for _i in 10:
		await process_frame
	var hud := scene.get_node_or_null("Player/HUD") as CanvasLayer
	if hud:
		hud.visible = false
	return scene

func _spawn_camera(parent: Node3D, pos: Vector3, target: Vector3, fov: float) -> Camera3D:
	var cam := Camera3D.new()
	cam.name = "ArtCamera"
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = fov
	parent.add_child(cam)
	cam.position = pos
	cam.look_at(target)
	cam.current = true
	return cam

func _shot(shot_name: String) -> void:
	for _i in 12:
		await process_frame
	var img := root.get_viewport().get_texture().get_image()
	var path := OUT + shot_name + ".png"
	var err := img.save_png(path)
	print("[CaptureWorld] ", shot_name, " -> ", error_string(err))
