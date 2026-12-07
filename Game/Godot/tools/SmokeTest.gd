extends SceneTree

# Загружает Camp, ждёт несколько кадров и сохраняет скриншот.
# Запуск: godot --path . --script res://tools/SmokeTest.gd

func _initialize() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		print("[SmokeTest] headless mode: screenshots disabled")
		quit(0)
		return

	var packed: PackedScene = load("res://scenes/locations/Camp.tscn")
	if packed == null:
		push_error("Camp.tscn не загрузился")
		quit(1)
		return

	var camp := packed.instantiate()
	root.add_child(camp)
	current_scene = camp

	await process_frame
	await process_frame
	await process_frame
	await process_frame
	await process_frame
	await process_frame

	var img := root.get_viewport().get_texture().get_image()
	var path := "C:/Users/RJ/AppData/Local/Temp/opencode/godot_camp_smoke.png"
	var err := img.save_png(path)
	print("[SmokeTest] screenshot: ", path, " -> ", error_string(err))
	print("[SmokeTest] nodes: ", camp.get_child_count())

	# Экран паузы
	var player := get_first_node_in_group("player")
	if player:
		var hud = player.get_node_or_null("HUD")
		if hud and hud.has_method("_toggle_pause"):
			hud._toggle_pause()
			await process_frame
			await process_frame
			var pause_img := root.get_viewport().get_texture().get_image()
			var pause_path := "C:/Users/RJ/AppData/Local/Temp/opencode/godot_camp_pause.png"
			var perr := pause_img.save_png(pause_path)
			print("[SmokeTest] pause screenshot: ", pause_path, " -> ", error_string(perr))

	quit(0)
