extends SceneTree

# Настраивает project.godot: автозагрузки, управление и стартовую сцену.
# Запуск: godot --headless --path . --script res://tools/SetupProject.gd

const ACTIONS := {
	"move_forward": [KEY_W],
	"move_back": [KEY_S],
	"move_left": [KEY_A],
	"move_right": [KEY_D],
	"sprint": [KEY_SHIFT],
	"crouch": [KEY_CTRL, KEY_C],
	"jump": [KEY_SPACE],
	"cam_left": [KEY_Q],
	"cam_right": [KEY_E],
	"toggle_vats": [KEY_TAB, KEY_V],
	"interact": [KEY_F],
	"toggle_inventory": [KEY_I],
	"open_inventory": [KEY_I],
	"open_map": [KEY_M],
	"open_skills": [KEY_K],
	"open_character": [KEY_P],
	"open_quests": [KEY_J],
	"toggle_help": [KEY_F1],
	"quick_save": [KEY_F5],
	"quick_load": [KEY_F9],
	"pause": [KEY_ESCAPE]
}

func _initialize() -> void:
	ProjectSettings.set_setting("application/config/name", "Fallout 76 x Log Horizon")
	ProjectSettings.set_setting("application/run/main_scene", "res://scenes/ui/MainMenu.tscn")

	ProjectSettings.set_setting("autoload/GameState", "*res://autoload/GameState.gd")
	ProjectSettings.set_setting("autoload/SurvivalManager", "*res://autoload/SurvivalManager.gd")
	ProjectSettings.set_setting("autoload/VatsManager", "*res://autoload/VatsManager.gd")
	ProjectSettings.set_setting("autoload/ProfileManager", "*res://autoload/ProfileManager.gd")

	for action in ACTIONS.keys():
		var events: Array = []
		for key in ACTIONS[action]:
			var ev := InputEventKey.new()
			ev.device = -1
			ev.physical_keycode = key
			events.append(ev)
		ProjectSettings.set_setting("input/" + action, {
			"deadzone": 0.5,
			"events": events
		})

	var err := ProjectSettings.save()
	print("[SetupProject] project.godot saved: ", error_string(err))
	quit()
