extends SceneTree

# Сквозная проверка интерфейса: главное меню -> вход -> создание персонажа ->
# лагерь -> сохранение -> возврат в главное меню.
# Запуск: godot --headless --path . --script res://tools/FlowUITest.gd

const PROFILE := "user://profile.json"
const SETTINGS := "user://settings.json"
const SAVE := "user://savegame.json"

var failures: int = 0
var backups := {}

func _check(label: String, condition: bool, detail: String = "") -> void:
	if condition:
		print("  [OK] ", label)
	else:
		failures += 1
		print("  [FAIL] ", label, " ", detail)

func _backup(path: String) -> void:
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f:
			backups[path] = f.get_as_text()
			f.close()
	else:
		backups[path] = ""

func _restore() -> void:
	for path in backups.keys():
		var content: String = String(backups[path])
		if content == "":
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		else:
			var f := FileAccess.open(path, FileAccess.WRITE)
			if f:
				f.store_string(content)
				f.close()

func _scene_name() -> String:
	if current_scene == null:
		return ""
	return String(current_scene.name)

func _initialize() -> void:
	var gs = root.get_node_or_null("GameState")
	var pm = root.get_node_or_null("ProfileManager")
	if gs == null or pm == null:
		push_error("Автозагрузки GameState/ProfileManager не найдены")
		quit(1)
		return

	_backup(PROFILE)
	_backup(SETTINGS)
	_backup(SAVE)
	if FileAccess.file_exists(PROFILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PROFILE))
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))

	print("=== UI FLOW TEST ===")

	var menu = load("res://scenes/ui/MainMenu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	for _i in 3:
		await process_frame

	_check("Открыто главное меню", _scene_name() == "MainMenu")
	_check("«Продолжить» скрыто без профиля", not menu.continue_button.visible)

	menu._open_login("new")
	await process_frame
	_check("Окно входа открыто", menu.login_overlay.visible)
	menu.login_edit.text = "ФлоуТест"
	menu._on_login_submit()
	for _i in 3:
		await process_frame
	_check("Переход к созданию персонажа", _scene_name() == "CharacterCreate",
		_scene_name())

	var create = current_scene
	create.name_edit.text = "ФлоуТест"
	create._select_class("samurai")
	create._refresh()
	_check("Очки SPECIAL распределены", create._remaining_points() == 0,
		"remaining=" + str(create._remaining_points()))
	create._start_game()
	for _i in 4:
		await process_frame

	_check("Переход в лагерь", _scene_name() == "Camp", _scene_name())
	_check("Класс самурая применён", String(gs.main_class_id) == "samurai",
		String(gs.main_class_id))
	_check("Имя персонажа применено", String(gs.player_name) == "ФлоуТест",
		String(gs.player_name))

	var player := get_first_node_in_group("player")
	_check("В лагере есть игрок", player != null)
	var hud = player.get_node_or_null("HUD") if player else null
	_check("В лагере есть HUD", hud != null)

	if hud:
		hud._open_screen("character")
		await process_frame
		_check("Экран персонажа открывается в игре", hud.screens_overlay.visible)
		hud._close_screen()
		await process_frame
		hud._return_to_menu()
		for _i in 4:
			await process_frame

	_check("Возврат в главное меню", _scene_name() == "MainMenu", _scene_name())
	var menu2 = current_scene
	if menu2:
		_check("«Продолжить» видно после сохранения", menu2.continue_button.visible)
		_check("Профиль отображает персонажа",
			String(menu2.profile_label.text).contains("ФлоуТест"),
			String(menu2.profile_label.text))
	_check("Профиль сохранён на диск", FileAccess.file_exists(PROFILE))
	_check("Сохранение создано", FileAccess.file_exists(SAVE))

	print("=== RESULT: ", "PASS" if failures == 0 else "FAIL (%d)" % failures, " ===")
	_restore()
	quit(0 if failures == 0 else 1)
