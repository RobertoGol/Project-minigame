extends Node

signal settings_changed
signal profile_changed

const PROFILE_PATH := "user://profile.json"
const SETTINGS_PATH := "user://settings.json"

var logged_in: bool = false
var nickname: String = ""
var has_character: bool = false
var character: Dictionary = {}

var settings := {
	"master": 0.8,
	"music": 0.6,
	"sfx": 0.8,
	"sensitivity": 1.0,
	"fullscreen": false,
	"show_fps": false
}

func _ready() -> void:
	_ensure_buses()
	load_settings()
	load_profile()
	apply_settings()

# Вызывается из GameState.save_game(): профиль всегда хранит последнее
# состояние персонажа (уровень, HP, инвентарь), а не только момент создания.
func sync_profile_from_state() -> void:
	if not has_character:
		return
	character = GameState.character_data()
	save_profile()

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
		var loaded := _read_profile()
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
	if not FileAccess.file_exists(PROFILE_PATH):
		return
	var data := _read_profile()
	nickname = String(data.get("nickname", nickname))
	has_character = bool(data.get("has_character", false))
	character = data.get("character", {})
	if has_profile():
		GameState.apply_character_data(character)
	emit_signal("profile_changed")

func _read_profile() -> Dictionary:
	var file := FileAccess.open(PROFILE_PATH, FileAccess.READ)
	if file == null:
		return {}
	var text := file.get_as_text()
	file.close()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed

func save_profile() -> void:
	var data := {
		"nickname": nickname,
		"has_character": has_character,
		"character": GameState.character_data()
	}
	var file := FileAccess.open(PROFILE_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()

func create_character(nick: String, class_id: String, specials: Dictionary,
		color: Color = Color(0.33, 0.45, 0.31), appearance_values: Dictionary = {}) -> void:
	nickname = nick.strip_edges()
	if nickname == "":
		nickname = "Странник"
	GameState.set_character(nickname, class_id, specials, color, appearance_values)
	logged_in = true
	has_character = true
	character = GameState.character_data()
	save_profile()
	emit_signal("profile_changed")
	emit_signal("settings_changed")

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

func get_sensitivity() -> float:
	return clampf(float(settings.get("sensitivity", 1.0)), 0.2, 4.0)

func set_setting(key: String, value) -> void:
	settings[key] = value
	apply_settings()
	save_settings()
	emit_signal("settings_changed")

func apply_settings() -> void:
	_ensure_buses()
	var master: float = clampf(float(settings.get("master", 0.8)), 0.0001, 1.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(master))
	var music_idx := AudioServer.get_bus_index("Music")
	if music_idx >= 0:
		AudioServer.set_bus_volume_db(music_idx, linear_to_db(clampf(float(settings.get("music", 0.6)), 0.0001, 1.0)))
	var sfx_idx := AudioServer.get_bus_index("SFX")
	if sfx_idx >= 0:
		AudioServer.set_bus_volume_db(sfx_idx, linear_to_db(clampf(float(settings.get("sfx", 0.8)), 0.0001, 1.0)))

	if not DisplayServer.get_name().to_lower().contains("headless"):
		var full := bool(settings.get("fullscreen", false))
		DisplayServer.window_set_mode(
			DisplayServer.WINDOW_MODE_FULLSCREEN if full else DisplayServer.WINDOW_MODE_WINDOWED
		)

func save_settings() -> void:
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(settings, "\t"))
	file.close()

func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if file == null:
		return
	var text := file.get_as_text()
	file.close()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	for key in settings.keys():
		if data.has(key):
			if typeof(settings[key]) == TYPE_BOOL:
				settings[key] = bool(data[key])
			elif typeof(settings[key]) == TYPE_INT:
				settings[key] = int(float(data[key]))
			else:
				settings[key] = float(data[key])
