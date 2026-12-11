extends Node

## Load FullSystemTest in visible stages so a stall can be separated into
## scene-resource loading, PackedScene instantiation, and test execution.

const TEST_SCENE_PATH := "res://tools/FullSystemTest.tscn"

func _ready() -> void:
	print("[FullSystemTestBootstrap] Готов; загружаю тестовую сцену")
	var packed := ResourceLoader.load(TEST_SCENE_PATH) as PackedScene
	if packed == null:
		push_error("[FullSystemTestBootstrap] Не удалось загрузить " + TEST_SCENE_PATH)
		get_tree().quit(1)
		return
	print("[FullSystemTestBootstrap] Сцена загружена; создаю экземпляр")
	var test_instance := packed.instantiate()
	if test_instance == null:
		push_error("[FullSystemTestBootstrap] Не удалось создать экземпляр тестовой сцены")
		get_tree().quit(1)
		return
	print("[FullSystemTestBootstrap] Экземпляр создан; добавляю в SceneTree")
	add_child(test_instance)
	print("[FullSystemTestBootstrap] Тестовая сцена добавлена; запускаю проверки")
	_start_checks(test_instance)

func _start_checks(test_instance: Node) -> void:
	if not is_instance_valid(test_instance):
		push_error("[FullSystemTestBootstrap] Тестовая сцена исчезла до запуска проверок")
		get_tree().quit(1)
		return
	if not test_instance.has_method("_run_checks"):
		push_error("[FullSystemTestBootstrap] У тестовой сцены нет метода _run_checks")
		get_tree().quit(1)
		return
	print("[FullSystemTestBootstrap] Явно запускаю проверки")
	test_instance.call("_run_checks")
	print("[FullSystemTestBootstrap] Проверки завершили выполнение")
