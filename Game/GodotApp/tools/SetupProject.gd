extends SceneTree

## Настраивает project.godot под Android 16 (API 36) и мобильный рендер.
## Запуск: godot --headless --path . --script res://tools/SetupProject.gd

const ACTIONS := {
	"move_forward": [KEY_W],
	"move_back": [KEY_S],
	"move_left": [KEY_A],
	"move_right": [KEY_D],
	"sprint": [KEY_SHIFT],
	"crouch": [KEY_CTRL, KEY_C],
	"jump": [KEY_SPACE],
	"attack": [KEY_ENTER],
	"interact": [KEY_F],
	"toggle_camera": [KEY_TAB],
	"toggle_vats": [KEY_V],
	"open_map": [KEY_M],
	"open_inventory": [KEY_I],
	"open_skills": [KEY_K],
	"open_character": [KEY_P],
	"open_weapons": [KEY_X],
	"open_progress": [KEY_N],
	"open_quests": [KEY_J],
	"build_menu": [KEY_B],
	"companion_menu": [KEY_G],
	"quick_save": [KEY_F5],
	"quick_load": [KEY_F9],
	"pause": [KEY_ESCAPE],
}

func _initialize() -> void:
	ProjectSettings.set_setting("application/config/name", "Акиба: Край Земли (Log Horizon)")
	ProjectSettings.set_setting("application/run/main_scene", "res://scenes/ui/MainMenu.tscn")

	# --- Android 16: только мобильный рендер, MSAA выкл., 30 Гц физика.
	ProjectSettings.set_setting("rendering/renderer/rendering_method", "mobile")
	ProjectSettings.set_setting("rendering/renderer/rendering_method.mobile", "mobile")
	ProjectSettings.set_setting("rendering/anti_aliasing/quality/msaa_3d", 0)
	ProjectSettings.set_setting("rendering/anti_aliasing/quality/screen_space_aa", 0)
	ProjectSettings.set_setting("rendering/textures/default_filters/anisotropic_filtering_level", 0)
	ProjectSettings.set_setting("rendering/lights_and_shadows/directional_shadow/size", 2048)
	ProjectSettings.set_setting("physics/common/physics_ticks_per_second", 30)
	ProjectSettings.set_setting("physics/3d/physics_engine", "Jolt Physics")
	ProjectSettings.set_setting("display/window/handheld/orientation", 4)
	ProjectSettings.set_setting("display/window/size/viewport_width", 1280)
	ProjectSettings.set_setting("display/window/size/viewport_height", 720)
	ProjectSettings.set_setting("display/window/stretch/mode", "canvas_items")
	ProjectSettings.set_setting("display/window/stretch/aspect", "expand")

	# --- тач: мышь эмулирует касание (для отладки на ПК).
	ProjectSettings.set_setting("input_devices/pointing/emulate_touch_from_mouse", true)
	ProjectSettings.set_setting("input_devices/pointing/emulate_mouse_from_touch", false)

	# --- автозагрузки (порядок важен: GameState первым).
	var autoloads := [
		["GameState", "*res://autoload/GameState.gd"],
		["SurvivalManager", "*res://autoload/SurvivalManager.gd"],
		["VatsManager", "*res://autoload/VatsManager.gd"],
		["ProfileManager", "*res://autoload/ProfileManager.gd"],
		["FactionManager", "*res://autoload/FactionManager.gd"],
		["CodexManager", "*res://autoload/CodexManager.gd"],
		["ProfessionManager", "*res://autoload/ProfessionManager.gd"],
		["QuestManager", "*res://autoload/QuestManager.gd"],
		["PerkManager", "*res://autoload/PerkManager.gd"],
		["StatsManager", "*res://autoload/StatsManager.gd"],
		["GuildManager", "*res://autoload/GuildManager.gd"],
		["ChronicleManager", "*res://autoload/ChronicleManager.gd"],
		["MusicDirector", "*res://autoload/MusicDirector.gd"],
		["WeaponManager", "*res://autoload/WeaponManager.gd"],
		["ProgressManager", "*res://autoload/ProgressManager.gd"],
		["DifficultyManager", "*res://autoload/DifficultyManager.gd"],
		["SaveManager", "*res://autoload/SaveManager.gd"],
		["PerfDirector", "*res://autoload/PerfDirector.gd"],
		["AudioDirector", "*res://autoload/AudioDirector.gd"],
	]
	for entry in autoloads:
		ProjectSettings.set_setting("autoload/" + String(entry[0]), entry[1])

	for action in ACTIONS.keys():
		var events: Array = []
		for key in ACTIONS[action]:
			var ev := InputEventKey.new()
			ev.device = -1
			ev.physical_keycode = key
			events.append(ev)
		ProjectSettings.set_setting("input/" + action, {"deadzone": 0.5, "events": events})

	var err := ProjectSettings.save()
	print("[SetupProject] project.godot сохранён: ", error_string(err))
	quit()
