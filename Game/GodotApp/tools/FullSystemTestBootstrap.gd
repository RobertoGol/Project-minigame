extends Node

## Load FullSystemTest in visible stages so a stall can be separated into
## scene-resource loading, PackedScene instantiation, and test execution.

const TEST_SCENE_PATH := "res://tools/FullSystemTest.tscn"
const TEST_SCRIPT_PATH := "res://tools/FullSystemTest.gd"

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
	if test_instance.get_script() == null:
		print("[FullSystemTestBootstrap] У экземпляра нет скрипта; загружаю его явно")
		var test_script := ResourceLoader.load(TEST_SCRIPT_PATH) as Script
		if test_script == null or not test_script.can_instantiate():
			push_error("[FullSystemTestBootstrap] Скрипт FullSystemTest недоступен или не компилируется")
			get_tree().quit(1)
			return
		test_instance.set_script(test_script)
	print("[FullSystemTestBootstrap] Экземпляр создан; добавляю в SceneTree")
	add_child(test_instance)
	print("[FullSystemTestBootstrap] Тестовая сцена добавлена; запускаю проверки")
	_start_checks(test_instance)

func _start_checks(test_instance: Node) -> void:
	var valid := is_instance_valid(test_instance)
	var script: Script = test_instance.get_script() if valid else null
	var inside_tree := test_instance.is_inside_tree() if valid else false
	var has_runner := test_instance.has_method("run_checks") if valid else false
	print("[FullSystemTestBootstrap] Диагностика: valid=%s inside_tree=%s script=%s runner=%s" % [
		str(valid), str(inside_tree), str(script), str(has_runner)])
	if not valid or not has_runner:
		push_error("[FullSystemTestBootstrap] У экземпляра нет доступного метода run_checks")
		get_tree().quit(1)
		return
	print("[FullSystemTestBootstrap] Явно запускаю проверки")
	test_instance.call("run_checks")
	print("[FullSystemTestBootstrap] Проверки завершили выполнение")
