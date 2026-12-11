extends Node

## Load and instantiate the test script directly so its methods remain
## available even if a PackedScene instance drops the attached script.

const TEST_SCRIPT_PATH := "res://tools/FullSystemTest.gd"

func _ready() -> void:
	print("[FullSystemTestBootstrap] Готов; загружаю скрипт теста")
	var test_script := ResourceLoader.load(TEST_SCRIPT_PATH) as GDScript
	print("[FullSystemTestBootstrap] Результат load: script_null=%s" % str(test_script == null))
	if test_script == null:
		push_error("[FullSystemTestBootstrap] Не удалось загрузить " + TEST_SCRIPT_PATH)
		get_tree().quit(1)
		return
	var reload_error := test_script.reload()
	var can_instantiate := test_script.can_instantiate()
	print("[FullSystemTestBootstrap] reload=%d can_instantiate=%s" % [
		int(reload_error), str(can_instantiate)])
	if reload_error != OK or not can_instantiate:
		push_error("[FullSystemTestBootstrap] Скрипт теста не компилируется или не может создать экземпляр")
		get_tree().quit(1)
		return
	print("[FullSystemTestBootstrap] Скрипт загружен; создаю Node напрямую")
	var test_instance := test_script.new() as Node
	if test_instance == null:
		push_error("[FullSystemTestBootstrap] Скрипт не создал Node")
		get_tree().quit(1)
		return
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
	print("[FullSystemTestBootstrap] Проверки запущены; итог выведет runner")
