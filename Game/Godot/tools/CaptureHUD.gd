extends SceneTree

# Снимки игрового HUD и всех внутриигровых экранов.
# Запуск: godot --path . --script res://tools/CaptureHUD.gd

const OUT := "C:/Users/RJ/AppData/Local/Temp/opencode/"

func _shot(name: String) -> void:
	for _i in 6:
		await process_frame
	var img := root.get_viewport().get_texture().get_image()
	var path := OUT + name + ".png"
	var err := img.save_png(path)
	print("[CaptureHUD] ", name, " -> ", error_string(err))

func _initialize() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		print("[CaptureHUD] headless mode: screenshots disabled")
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
	for _i in 8:
		await process_frame

	var player := get_first_node_in_group("player")
	if player == null:
		push_error("Игрок не найден")
		quit(1)
		return
	var hud = player.get_node_or_null("HUD")
	if hud == null:
		push_error("HUD не найден")
		quit(1)
		return

	await _shot("godot_hud_default")

	for screen_id in ["map", "inventory", "skills", "character", "quests", "settings"]:
		hud._open_screen(screen_id)
		await _shot("godot_screen_" + screen_id)
		hud._close_screen()
		await process_frame

	hud._toggle_pause()
	await _shot("godot_hud_pause")
	hud._resume_game()
	await process_frame

	print("[CaptureHUD] done")
	quit(0)
