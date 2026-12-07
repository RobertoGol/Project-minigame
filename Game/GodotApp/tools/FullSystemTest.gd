extends SceneTree

## Единый валидатор перед сборкой .apk/.aab для Android 16.
## Проверяет настройки проекта, компиляцию всех скриптов, автозагрузки,
## действия ввода и логику систем (выживание, фракции, профессии, кодекс,
## V.A.T.S., сохранения).
##
## Запуск: godot --headless --path . --script res://tools/FullSystemTest.gd

var passed: int = 0
var failed: int = 0

const REQUIRED_SCRIPTS := [
	"res://autoload/GameState.gd",
	"res://autoload/SurvivalManager.gd",
	"res://autoload/VatsManager.gd",
	"res://autoload/ProfileManager.gd",
	"res://autoload/FactionManager.gd",
	"res://autoload/CodexManager.gd",
	"res://autoload/ProfessionManager.gd",
	"res://autoload/SaveManager.gd",
	"res://autoload/PerfDirector.gd",
	"res://autoload/AudioDirector.gd",
	"res://core/UiKit.gd",
	"res://core/WorldBuilder.gd",
	"res://core/MobileControls.gd",
	"res://scenes/player/Player.gd",
	"res://scenes/player/Hud.gd",
	"res://scenes/enemies/Enemy.gd",
	"res://scenes/enemies/RaidBoss.gd",
	"res://scenes/props/LootItem.gd",
	"res://scenes/props/Workbench.gd",
	"res://scenes/props/CampCore.gd",
	"res://scenes/props/CampRestSpot.gd",
	"res://scenes/vehicles/VehicleBase.gd",
	"res://scenes/vehicles/Heli.gd",
	"res://scenes/world/WorldDirector.gd",
	"res://scenes/ui/MainMenu.gd",
	"res://scenes/ui/MenuBackground.gd",
	"res://scenes/ui/CharacterCreate.gd",
	"res://scenes/ui/WorldMap.gd",
]

const REQUIRED_SCENES := [
	"res://scenes/ui/MainMenu.tscn",
	"res://scenes/ui/CharacterCreate.tscn",
	"res://scenes/world/Camp.tscn",
	"res://scenes/world/Ruins.tscn",
	"res://scenes/player/Player.tscn",
	"res://scenes/player/Hud.tscn",
	"res://scenes/props/LootItem.tscn",
]

func _check(label: String, condition: bool, detail: String = "") -> void:
	if condition:
		passed += 1
		print("[PASS] ", label)
	else:
		failed += 1
		push_error("[FAIL] " + label + " " + detail)
		print("[FAIL] ", label, " ", detail)

func _initialize() -> void:
	await process_frame
	print("=== ПОЛНАЯ ПРОВЕРКА СИСТЕМ (ANDROID 16 / F76 x LOG HORIZON) ===")
	_check_settings()
	_check_autoloads()
	_check_scripts()
	_check_input()
	_check_logic()
	print("=========================================================")
	print("ИТОГ: PASS %d | FAIL %d" % [passed, failed])
	if failed == 0:
		print("СТАТУС: ПРОЕКТ ГОТОВ К ЭКСПОРТУ .AAB ДЛЯ ANDROID 16 (API 36, arm64-v8a).")
	else:
		print("СТАТУС: ИСПРАВЬТЕ ОШИБКИ ВЫШЕ ПЕРЕД ЭКСПОРТОМ.")
	quit(0 if failed == 0 else 1)

func _check_settings() -> void:
	_check("Рендерер mobile",
		String(ProjectSettings.get_setting("rendering/renderer/rendering_method", "")) == "mobile")
	_check("MSAA 3D выключен",
		int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d", 1)) == 0)
	_check("Физика <= 30 Гц",
		int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 60)) <= 30)
	_check("Ориентация landscape",
		int(ProjectSettings.get_setting("display/window/handheld/orientation", 0)) == 4
		or String(ProjectSettings.get_setting("display/window/handheld/orientation", "")) == "landscape")
	_check("Эмуляция касаний мышью (для отладки на ПК)",
		bool(ProjectSettings.get_setting("input_devices/pointing/emulate_touch_from_mouse", false)))

func _check_autoloads() -> void:
	for auto_name in ["GameState", "SurvivalManager", "VatsManager", "ProfileManager",
			"FactionManager", "CodexManager", "ProfessionManager", "SaveManager",
			"PerfDirector", "AudioDirector"]:
		_check("Автозагрузка %s подключена" % auto_name,
			root.get_node_or_null(auto_name) != null)

func _check_scripts() -> void:
	for path in REQUIRED_SCRIPTS:
		if not FileAccess.file_exists(path):
			_check("Файл есть: " + path, false)
			continue
		var res := load(path)
		_check("Скрипт компилируется: " + path.get_file(), res != null and res is Script)
	for path in REQUIRED_SCENES:
		if not FileAccess.file_exists(path):
			_check("Сцена есть: " + path, false)
			continue
		var packed := load(path) as PackedScene
		_check("Сцена загружается: " + path.get_file(), packed != null and packed.can_instantiate())

func _check_input() -> void:
	for action in ["move_forward", "move_back", "move_left", "move_right", "sprint",
			"crouch", "jump", "attack", "interact", "toggle_camera", "toggle_vats",
			"open_map", "pause"]:
		_check("Действие ввода: " + action, InputMap.has_action(action))

func _check_logic() -> void:
	# Выживание
	var hunger := GameState.hunger
	SurvivalManager._tick()
	_check("SurvivalManager: голод убывает", GameState.hunger < hunger)

	# Радиация и потолок HP
	GameState.rads = 30.0
	_check("GameState: радиация режет максимум HP",
		GameState.effective_max_hp() == GameState.max_hp - 30.0)
	GameState.rads = 0.0

	# Уровни
	var lvl := GameState.level
	GameState.add_xp(GameState.xp_to_next)
	_check("GameState: повышение уровня", GameState.level == lvl + 1)

	# Фракции
	FactionManager.rep["vault76"] = 0
	FactionManager.add_rep("vault76", 160)
	_check("FactionManager: ранг «Друг» при 160 репутации",
		FactionManager.get_rank_index("vault76") >= 2)
	_check("FactionManager: награда за 2-й ранг доступна",
		FactionManager.can_claim("vault76", 2))

	# Профессии
	ProfessionManager.set_profession("trader", "bard")
	_check("ProfessionManager: Бард → Боевой Скальд", ProfessionManager.has_spec_bonus("fast_overskill"))
	ProfessionManager.set_profession("blacksmith", "weaponsmith")

	# Кодекс
	CodexManager.kills.clear()
	CodexManager.unlocked.clear()
	for i in 3:
		CodexManager.register_kill("scorched")
	_check("CodexManager: запись открывается после 3 убийств",
		CodexManager.unlocked.has("scorched"))
	_check("CodexManager: пассивный бонус активен", CodexManager.has_bonus("dmg_vs_scorched"))

	# V.A.T.S. шанс
	var near := VatsManager.calculate_hit_chance(2.0, "torso")
	var far := VatsManager.calculate_hit_chance(20.0, "torso")
	_check("VatsManager: шанс падает с дистанцией", near > far, "%d vs %d" % [near, far])
	var head := VatsManager.calculate_hit_chance(5.0, "head")
	var torso := VatsManager.calculate_hit_chance(5.0, "torso")
	_check("VatsManager: голова сложнее торса", head < torso, "%d vs %d" % [head, torso])

	# Крафт
	GameState.inventory["scrap"] = 30
	GameState.inventory["circuits"] = 10
	var stim := int(GameState.inventory["stimpak"])
	var bench = load("res://scenes/props/Workbench.gd").new()
	_check("Workbench: крафт стимпака", bench.craft("stimpak")
		and int(GameState.inventory["stimpak"]) == stim + 1)
	bench.free()

	# Сохранения
	GameState.level = 7
	SaveManager.save_to_slot(4)
	GameState.level = 1
	var ok := SaveManager.load_from_slot(4)
	_check("SaveManager: слот 4 сохраняет и загружает", ok and GameState.level == 7)

	# Мобильный UI
	var controls_script = load("res://core/MobileControls.gd")
	_check("MobileControls: мёртвая зона и радиус стика",
		float(controls_script.DEAD_ZONE) > 0.0 and float(controls_script.STICK_RADIUS) >= 60.0)
	var controls = controls_script.new()
	_check("MobileControls: стик отдаёт вектор движения", controls.get("move_vec") == Vector2.ZERO)
	controls.free()
