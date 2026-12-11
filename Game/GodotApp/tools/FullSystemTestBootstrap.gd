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
	print("[FullSystemTestBootstrap] Тестовая сцена добавлена")
