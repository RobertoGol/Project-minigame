extends Node

## Профиль игрока, настройки и звуковые шины.
## На Android кнопка «Выход» не нужна: quit() выглядит как краш.

signal profile_changed
signal settings_changed

const PROFILE_PATH := "user://profile.json"
const SETTINGS_PATH := "user://settings.json"

var logged_in: bool = false
var nickname: String = ""
var has_character: bool = false
var character: Dictionary = {}

var settings := {
	"master": 0.8,
	"music": 0.55,
	"music_on": true,
	"sfx": 0.8,
	"sensitivity": 1.0,
	"show_fps": false,
	"lefty": false,
	"auto_aim": true,
	"quality": 0,          # 0 = авто, 1 = высокое, 2 = среднее, 3 = низкое
	"shadow_lod": true,    # LOD теней по дистанции (экономия GPU)
	"vibration": true,     # вибро на попадании
	"hud_scale": 1.0,      # масштаб HUD на маленьких экранах
	"fps_limit": 60,       # потолок кадров: 0 = без предела, 30/60 — экономия батареи
	"render_scale": 100,   # внутреннее разрешение 3D в процентах (50–100)
	"fps_30": 0,           # служебный счётчик для авто-замера
}

## Эталон настроек для «СБРОСИТЬ НАСТРОЙКИ» в меню и HUD.
const DEFAULT_SETTINGS := {
	"master": 0.8, "music": 0.55, "music_on": true, "sfx": 0.8,
	"sensitivity": 1.0, "show_fps": false, "lefty": false, "auto_aim": true,
	"quality": 0, "shadow_lod": true, "vibration": true, "hud_scale": 1.0,
	"fps_limit": 60, "render_scale": 100, "fps_30": 0,
}

func reset_settings() -> void:
	for key in DEFAULT_SETTINGS.keys():
		settings[key] = DEFAULT_SETTINGS[key]
	apply_settings()
	save_settings()
	emit_signal("settings_changed")

func _ready() -> void:
	_ensure_buses()
	load_settings()
	load_profile()
	apply_settings()

func _ensure_buses() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")

func has_profile() -> bool:
	return has_character and not character.is_empty()

func login(nick: String) -> bool:
	var clean := nick.strip_edges()
	if clean == "":
		clean = "Странник"
	if FileAccess.file_exists(PROFILE_PATH):
		var loaded := _read_json(PROFILE_PATH)
		if String(loaded.get("nickname", "")) == clean:
			nickname = clean
			logged_in = true
			has_character = bool(loaded.get("has_character", false))
			character = loaded.get("character", {})
			if has_profile():
				GameState.apply_character_data(character)
			emit_signal("profile_changed")
			return true
	nickname = clean
	logged_in = true
	has_character = false
	character = {}
	emit_signal("profile_changed")
	return true

func load_profile() -> void:
	var data := _read_json(PROFILE_PATH)
	if data.is_empty():
		return
	nickname = String(data.get("nickname", nickname))
	has_character = bool(data.get("has_character", false))
	character = data.get("character", {})
	if has_profile():
		GameState.apply_character_data(character)
	emit_signal("profile_changed")

func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var text := file.get_as_text()
	file.close()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed

func _write_json(path: String, data: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("Не удалось записать " + path)
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()

func save_profile() -> void:
	_write_json(PROFILE_PATH, {
		"nickname": nickname,
		"has_character": has_character,
		"character": GameState.character_data(),
	})

func create_character(nick: String, class_id: String, specials: Dictionary,
		color: Color = Color(0.33, 0.45, 0.31), appearance_values: Dictionary = {}) -> void:
	nickname = nick.strip_edges() if nick.strip_edges() != "" else "Странник"
	GameState.set_character(nickname, class_id, specials, color, appearance_values)
	logged_in = true
	has_character = true
	character = GameState.character_data()
	save_profile()
	emit_signal("profile_changed")

func delete_character() -> void:
	has_character = false
	character = {}
	save_profile()
	emit_signal("profile_changed")

func continue_game() -> bool:
	if not has_profile():
		return false
	GameState.apply_character_data(character)
	logged_in = true
	return true

func start_game(scene_path: String) -> void:
	continue_game()
	get_tree().change_scene_to_file(scene_path)

func sync_profile_from_state() -> void:
	if not has_character:
		return
	character = GameState.character_data()
	save_profile()

## Переносит мета-прогресс (фракции, кодекс, профессии, задания) из сохранения
## в текущие менеджеры — вызывается при старте игры и загрузке слота.
func restore_meta(data: Dictionary) -> void:
	var meta = data.get("meta", {})
	if typeof(meta) == TYPE_DICTIONARY:
		GameState._apply_meta(meta)

# ---------------------------------------------------------------- настройки

func get_sensitivity() -> float:
	return clampf(float(settings.get("sensitivity", 1.0)), 0.2, 4.0)

func is_lefty() -> bool:
	return bool(settings.get("lefty", false))

func set_setting(key: String, value) -> void:
	settings[key] = value
	apply_settings()
	save_settings()
	emit_signal("settings_changed")

func apply_settings() -> void:
	_ensure_buses()
	apply_display_budget()
	var master: float = clampf(float(settings.get("master", 0.8)), 0.0001, 1.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(master))
	var music_idx := AudioServer.get_bus_index("Music")
	if music_idx >= 0:
		AudioServer.set_bus_volume_db(music_idx,
			linear_to_db(clampf(float(settings.get("music", 0.55)), 0.0001, 1.0)))
	var sfx_idx := AudioServer.get_bus_index("SFX")
	if sfx_idx >= 0:
		AudioServer.set_bus_volume_db(sfx_idx,
			linear_to_db(clampf(float(settings.get("sfx", 0.8)), 0.0001, 1.0)))
	_apply_quality()

## Настройка «Графика» управляет PerfDirector: 0 — авто, 1 — высокое,
## 2 — среднее без теней, 3 — низкое (малая дальность, без частиц).
func _apply_quality() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	var perf := tree.root.get_node_or_null("PerfDirector")
	if perf == null:
		return
	var mode := int(settings.get("quality", 0))
	if mode <= 0:
		perf.set("manual_mode", 0)
		return
	perf.set("manual_mode", 1)
	perf.call("force_step", mode - 1)
	# На «низкой» графике вдобавок режем внутреннее разрешение и частицы.
	if mode >= 3:
		var tree2 := Engine.get_main_loop() as SceneTree
		var vp2 := tree2.root.get_viewport() if tree2 else null
		if vp2:
			vp2.scaling_3d_scale = 0.7

## Потолок FPS и внутреннее разрешение 3D — два главных рычага батареи
## на устройствах нижне-среднего сегмента. Меняются без перезапуска.
func apply_display_budget() -> void:
	var limit := int(settings.get("fps_limit", 60))
	if limit > 0:
		Engine.max_fps = limit
	else:
		Engine.max_fps = 0
	var scale_pct := clampi(int(settings.get("render_scale", 100)), 50, 100)
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	var vp := tree.root.get_viewport()
	if vp:
		vp.scaling_3d_scale = float(scale_pct) / 100.0

func save_settings() -> void:
	_write_json(SETTINGS_PATH, settings)

func load_settings() -> void:
	var data := _read_json(SETTINGS_PATH)
	for key in settings.keys():
		if not data.has(key):
			continue
		var cur = settings[key]
		match typeof(cur):
			TYPE_BOOL:
				settings[key] = bool(data[key])
			TYPE_INT:
				settings[key] = int(float(data[key]))
			TYPE_FLOAT:
				settings[key] = float(data[key])
			_:
				settings[key] = data[key]
