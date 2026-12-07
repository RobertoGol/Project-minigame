extends SceneTree

# Сквозная проверка профиля: вход -> создание персонажа -> сохранение ->
# повторная загрузка -> настройки -> скрытая шкала знаний.
# Запуск: godot --headless --path . --script res://tools/FullFlowTest.gd

var failures: int = 0
var backups := {}

func _check(label: String, condition: bool, detail: String = "") -> void:
	if condition:
		print("  [OK] ", label)
	else:
		failures += 1
		print("  [FAIL] ", label, " ", detail)

func _backup(path: String) -> void:
	var abs_path := ProjectSettings.globalize_path(path)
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
		var abs_path := ProjectSettings.globalize_path(path)
		if content == "":
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(abs_path)
		else:
			var f := FileAccess.open(path, FileAccess.WRITE)
			if f:
				f.store_string(content)
				f.close()

func _read(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var text := f.get_as_text()
	f.close()
	return text

func _initialize() -> void:
	var gs = root.get_node_or_null("GameState")
	var pm = root.get_node_or_null("ProfileManager")
	if gs == null or pm == null:
		push_error("Автозагрузки GameState/ProfileManager не найдены")
		quit(1)
		return

	_backup("user://profile.json")
	_backup("user://settings.json")
	_backup("user://savegame.json")

	print("=== FULL FLOW TEST ===")

	# --- скрытая шкала знаний
	_check("Знания всегда 100", is_equal_approx(float(gs.knowledge), 100.0),
		"value=" + str(gs.knowledge))
	gs.knowledge = 1.0
	_check("Знания нельзя изменить присваиванием", is_equal_approx(float(gs.knowledge), 100.0),
		"value=" + str(gs.knowledge))

	# --- вход
	var login_ok: bool = pm.login("Тестер")
	_check("Вход выполнен", login_ok and pm.logged_in)
	_check("Новый профиль без персонажа", not pm.has_profile())

	# --- создание персонажа
	var specials := {"S": 4, "P": 8, "E": 6, "C": 5, "I": 12, "A": 8, "L": 6}
	pm.create_character("Тестер", "sorcerer", specials, Color(0.30, 0.75, 0.95))
	_check("Персонаж создан", pm.has_profile())
	_check("Класс применён", str(gs.main_class_id) == "sorcerer", str(gs.main_class_id))
	_check("Имя применено", str(gs.player_name) == "Тестер", str(gs.player_name))
	_check("Файл профиля создан", FileAccess.file_exists("user://profile.json"))

	var profile_text := _read("user://profile.json")
	_check("Профиль содержит персонажа", profile_text.contains("sorcerer"))
	_check("Профиль не содержит скрытые знания", not profile_text.to_lower().contains("knowledge"))

	# --- сохранение игры
	gs.level = 4
	gs.hp = 50.0
	gs.inventory["scrap"] = 33
	gs.save_game()
	var save_text := _read("user://savegame.json")
	_check("Сохранение создано", save_text != "")
	_check("Сохранение не содержит скрытые знания", not save_text.to_lower().contains("knowledge"))

	# --- повторный вход как после перезапуска
	gs.level = 1
	gs.hp = 1.0
	gs.inventory["scrap"] = 0
	var cont: bool = pm.continue_game()
	_check("Продолжение игры восстанавливает профиль", cont)
	_check("Уровень восстановлен", gs.level == 4, "level=" + str(gs.level))
	_check("Класс восстановлен", str(gs.main_class_id) == "sorcerer", str(gs.main_class_id))
	_check("Цвет брони восстановлен", gs.player_color.b > 0.8, str(gs.player_color))

	# --- настройки
	pm.set_setting("master", 0.55)
	pm.set_setting("sensitivity", 1.7)
	var settings_text := _read("user://settings.json")
	_check("Настройки сохранены", settings_text.contains("0.55") and settings_text.contains("1.7"))
	CheckSettings(pm)

	# --- знания после всех операций
	_check("Знания всё ещё 100 после загрузки", is_equal_approx(float(gs.knowledge), 100.0),
		"value=" + str(gs.knowledge))

	print("=== RESULT: ", "PASS" if failures == 0 else "FAIL (%d)" % failures, " ===")
	_restore()
	quit(0 if failures == 0 else 1)

func CheckSettings(pm: Node) -> void:
	_check("Громкость применена", is_equal_approx(float(pm.settings.get("master", 0.0)), 0.55))
	_check("Чувствительность применена", is_equal_approx(pm.get_sensitivity(), 1.7))


