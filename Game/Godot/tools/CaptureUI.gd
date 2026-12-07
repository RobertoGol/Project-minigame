extends SceneTree

# Снимки экранов меню и создания персонажа.
# Запуск: godot --path . --script res://tools/CaptureUI.gd

func _initialize() -> void:
	var menu_packed: PackedScene = load("res://scenes/ui/MainMenu.tscn")
	var menu := menu_packed.instantiate()
	root.add_child(menu)
	current_scene = menu
	for _i in 10:
		await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("C:/Users/RJ/AppData/Local/Temp/opencode/godot_main_menu.png")
	print("[CaptureUI] main menu saved")

	menu.queue_free()
	await process_frame

	var create_packed: PackedScene = load("res://scenes/ui/CharacterCreate.tscn")
	var create := create_packed.instantiate()
	root.add_child(create)
	current_scene = create
	for _i in 10:
		await process_frame
	var img2 := root.get_viewport().get_texture().get_image()
	img2.save_png("C:/Users/RJ/AppData/Local/Temp/opencode/godot_character_create.png")
	print("[CaptureUI] character create saved")
	quit(0)
