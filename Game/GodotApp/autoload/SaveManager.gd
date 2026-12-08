extends Node

## Слоты сохранений в user://saves/slot_N.json + автосейв перед сменой сцены.
## Сериализация — обычный JSON: на Android работает без плагинов.

signal save_finished(slot: int)
signal load_finished(slot: int, ok: bool)

const SAVE_DIR := "user://saves"
const AUTOSAVE_SLOT := 0
const MAX_SLOTS := 5
const VERSION := 2

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVE_DIR))

func slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [SAVE_DIR, slot]

func has_slot(slot: int) -> bool:
	return FileAccess.file_exists(slot_path(slot))

func save_to_slot(slot: int = 0) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVE_DIR))
	var payload := {
		"version": VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"character": GameState.character_data(),
	}
	var file := FileAccess.open(slot_path(slot), FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: не удалось открыть слот " + str(slot))
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	ProfileManager.sync_profile_from_state()
	emit_signal("save_finished", slot)
	GameState.log_msg("Сохранено в слот %d." % slot)
	return true

func load_from_slot(slot: int = 0) -> bool:
	var path := slot_path(slot)
	if not FileAccess.file_exists(path):
		emit_signal("load_finished", slot, false)
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		emit_signal("load_finished", slot, false)
		return false
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		GameState.log_msg("Файл сохранения повреждён.")
		emit_signal("load_finished", slot, false)
		return false
	var raw_character = parsed.get("character", null)
	if not (raw_character is Dictionary):
		GameState.log_msg("Файл сохранения повреждён.")
		emit_signal("load_finished", slot, false)
		return false
	var data: Dictionary = raw_character
	# Мета-прогресс (фракции/кодекс/профессии/задания) — часть того же файла.
	GameState.apply_character_data(data)
	_restore_camp()
	emit_signal("load_finished", slot, true)
	GameState.log_msg("Загружен слот %d." % slot)
	return true

func _restore_camp() -> void:
	# Постройки восстанавливаются в той же сцене, где сейчас стоит строитель.
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var director := tree.get_first_node_in_group("camp_defense")
	if director and director.has_method("get"):
		QuestManager.register_location(String(director.get("profile")))
	var core := tree.get_first_node_in_group("camp_core") if tree else null
	if core and core.has_method("restore_integrity"):
		core.restore_integrity()
	var builder := tree.get_first_node_in_group("camp_builder") if tree else null
	if builder and builder.has_method("restore"):
		builder.restore()

## Удалить слот (используется кнопкой «Удалить все сохранения» в меню).
func delete_slot(slot: int) -> bool:
	if not has_slot(slot):
		return false
	var path := slot_path(slot)
	if DirAccess.remove_absolute(path) != OK:
		return false
	GameState.log_msg("Слот %d удалён." % slot)
	return true

func slot_meta(slot: int) -> Dictionary:
	var path := slot_path(slot)
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var ch: Dictionary = parsed.get("character", {})
	return {
		"slot": slot,
		"saved_at": String(parsed.get("saved_at", "")),
		"nickname": String(ch.get("nickname", "")),
		"level": int(float(ch.get("level", 1))),
		"class_id": String(ch.get("class_id", "guardian")),
	}

func autosave() -> void:
	save_to_slot(AUTOSAVE_SLOT)
