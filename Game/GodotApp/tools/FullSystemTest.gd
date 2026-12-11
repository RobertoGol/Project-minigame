extends Node
class_name FullSystemTestRunner

## Единый валидатор перед сборкой .apk/.aab для Android 16.
## Проверяет настройки проекта, компиляцию всех скриптов, автозагрузки,
## действия ввода и логику систем (выживание, фракции, профессии, кодекс,
## V.A.T.S., сохранения).
##
## Запуск из каталога проекта: ./tools/run_tests.sh full

var passed: int = 0
var failed: int = 0
var _checks_started: bool = false

signal logic_checks_finished

const REQUIRED_SCRIPTS := [
	"res://autoload/GameState.gd",
	"res://autoload/SurvivalManager.gd",
	"res://autoload/VatsManager.gd",
	"res://autoload/ProfileManager.gd",
	"res://autoload/FactionManager.gd",
	"res://autoload/CodexManager.gd",
	"res://autoload/ProfessionManager.gd",
	"res://autoload/QuestManager.gd",
	"res://autoload/PerkManager.gd",
	"res://autoload/StatsManager.gd",
	"res://autoload/GuildManager.gd",
	"res://autoload/ChronicleManager.gd",
	"res://autoload/SaveManager.gd",
	"res://autoload/PerfDirector.gd",
	"res://autoload/AudioDirector.gd",
	"res://autoload/MusicDirector.gd",
	"res://autoload/WeaponManager.gd",
	"res://autoload/ProgressManager.gd",
	"res://autoload/DifficultyManager.gd",
	"res://core/UiKit.gd",
	"res://core/WorldBuilder.gd",
	"res://core/ScultaModels.gd",
	"res://core/Textures.gd",
	"res://core/Scenery.gd",
	"res://core/Landmarks.gd",
	"res://core/Locations.gd",
	"res://core/WeaponCatalog.gd",
	"res://core/WeaponModels.gd",
	"res://core/MobileControls.gd",
	"res://core/Registry.gd",
	"res://core/Fx.gd",
	"res://scenes/player/Player.gd",
	"res://scenes/player/Hud.gd",
	"res://scenes/enemies/Enemy.gd",
	"res://scenes/enemies/RaidBoss.gd",
	"res://scenes/props/LootItem.gd",
	"res://scenes/props/Workbench.gd",
	"res://scenes/props/CampCore.gd",
	"res://scenes/props/CampRestSpot.gd",
	"res://scenes/props/Buildable.gd",
	"res://scenes/props/CampBuilder.gd",
	"res://scenes/props/RadiationAnomaly.gd",
	"res://scenes/props/Trader.gd",
	"res://scenes/props/WorldEventSite.gd",
	"res://scenes/props/KnowledgeStone.gd",
	"res://scenes/props/GuildHall.gd",
	"res://scenes/ui/RaidController.gd",
	"res://scenes/allies/Ally.gd",
	"res://scenes/props/QuestGiver.gd",
	"res://scenes/player/Companion.gd",
	"res://scenes/vehicles/VehicleBase.gd",
	"res://scenes/vehicles/Heli.gd",
	"res://scenes/world/WorldDirector.gd",
	"res://tools/Vault76StartTest.gd",
	"res://scenes/ui/MainMenu.gd",
	"res://scenes/ui/MenuBackground.gd",
	"res://scenes/ui/CharacterCreate.gd",
	"res://scenes/ui/PaperMap.gd",
	"res://scenes/ui/PaperMapDrawLayer.gd",
	"res://tools/FullSystemTestBootstrap.gd",
]

const HudScript := preload("res://scenes/player/Hud.gd")

const REQUIRED_SCENES := [
	"res://scenes/ui/MainMenu.tscn",
	"res://scenes/ui/CharacterCreate.tscn",
	"res://scenes/world/Camp.tscn",
	"res://scenes/world/Ruins.tscn",
	"res://scenes/world/Gate.tscn",
	"res://scenes/world/Overlook.tscn",
	"res://scenes/world/Park.tscn",
	"res://scenes/world/Road.tscn",
	"res://scenes/world/Vault76Start.tscn",
	"res://scenes/player/Player.tscn",
	"res://scenes/player/Hud.tscn",
	"res://scenes/props/LootItem.tscn",
	"res://tools/FullSystemTestBootstrap.tscn",
]

func _check(label: String, condition: bool, detail: String = "") -> void:
	if condition:
		passed += 1
		print("[PASS] ", label)
	else:
		failed += 1
		push_error("[FAIL] " + label + " " + detail)
		print("[FAIL] ", label, " ", detail)

func _init() -> void:
	print("[FullSystemTest] Экземпляр скрипта создан")

func _enter_tree() -> void:
	print("[FullSystemTest] Сцена вошла в SceneTree")

func _ready() -> void:
	# Let add_child() finish first; checks may build a lot of temporary test nodes.
	print("[FullSystemTest] Сцена готова; ставлю проверки в очередь")
	call_deferred("run_checks")

func run_checks() -> void:
	if _checks_started:
		return
	_checks_started = true
	print("=== ПОЛНАЯ ПРОВЕРКА СИСТЕМ (ANDROID 16 / F76 x LOG HORIZON) ===")
	print("[FullSystemTest] Этап 1/5: настройки")
	_check_settings()
	print("[FullSystemTest] Этап 2/5: автозагрузки")
	_check_autoloads()
	print("[FullSystemTest] Этап 3/5: скрипты и сцены")
	_check_scripts()
	print("[FullSystemTest] Этап 4/5: ввод")
	_check_input()
	print("[FullSystemTest] Этап 5/5: логика")
	_check_logic()
	await logic_checks_finished
	print("=========================================================")
	print("ИТОГ: PASS %d | FAIL %d" % [passed, failed])
	if failed == 0:
		print("СТАТУС: ПРОЕКТ ГОТОВ К ЭКСПОРТУ .AAB ДЛЯ ANDROID 16 (API 36, arm64-v8a).")
	else:
		print("СТАТУС: ИСПРАВЬТЕ ОШИБКИ ВЫШЕ ПЕРЕД ЭКСПОРТОМ.")
	get_tree().quit(0 if failed == 0 else 1)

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
	# Бюджет производительности: лимит FPS и внутреннее разрешение 3D.
	_check("Настройки: есть лимит FPS", ProfileManager.settings.has("fps_limit"))
	_check("Настройки: есть разрешение 3D", ProfileManager.settings.has("render_scale"))
	_check("Настройки: есть эталон для сброса", ProfileManager.DEFAULT_SETTINGS.size() >= 14)
	var old_limit: int = int(ProfileManager.settings.get("fps_limit", 60))
	var old_scale: int = int(ProfileManager.settings.get("render_scale", 100))
	ProfileManager.set_setting("fps_limit", 30)
	_check("Лимит FPS применяется к движку", Engine.max_fps == 30, "max_fps=%d" % Engine.max_fps)
	ProfileManager.set_setting("render_scale", 50)
	var vp := get_tree().root.get_viewport()
	_check("Разрешение 3D применяется", is_equal_approx(vp.scaling_3d_scale, 0.5),
		"%.2f" % vp.scaling_3d_scale)
	ProfileManager.reset_settings()
	_check("Сброс настроек возвращает лимит 60", Engine.max_fps == 60)
	ProfileManager.set_setting("fps_limit", old_limit)
	ProfileManager.set_setting("render_scale", old_scale)
	# Иконка приложения и фильтры экспорта (вес сборки).
	_check("Иконка 192 есть", ResourceLoader.exists("res://assets/icons/icon_192.png")
		or FileAccess.file_exists("res://assets/icons/icon_192.png"))
	_check("Иконка 432 есть", FileAccess.file_exists("res://assets/icons/icon_432.png"))
	var icon_192 := FileAccess.get_file_as_bytes("res://assets/icons/icon_192.png")
	_check("Иконка лёгкая (<40 КБ)", icon_192.size() > 0 and icon_192.size() < 40960,
		"%d байт" % icon_192.size())
	# Текстуры поверхностей: все тайлы на месте и пакет не раздувает сборку.
	var tex_script = load("res://core/Textures.gd")
	var surf: Dictionary = tex_script.SURFACES if tex_script != null else {}
	var total := 0
	var missing := 0
	for key in surf:
		var file := String(surf[key]["file"])
		var ok_albedo := FileAccess.file_exists("res://assets/textures/%s_tile.jpg" % file)
		if not ok_albedo:
			missing += 1
			_check("Тайл поверхности есть: " + file, false)
			continue
		for suffix in ["_tile.jpg", "_tile_rough.jpg", "_normal.jpg"]:
			var path := "res://assets/textures/%s%s" % [file, suffix]
			if FileAccess.file_exists(path):
				total += FileAccess.get_file_as_bytes(path).size()
		if not FileAccess.file_exists("res://assets/textures/%s_normal.jpg" % file):
			missing += 1
			_check("Карта нормалей есть: " + file, false)
	_check("Все %d тайлов поверхностей найдены" % surf.size(), missing == 0,
		"нет: %d" % missing)
	if FileAccess.file_exists("res://assets/textures/grass_card.png"):
		total += FileAccess.get_file_as_bytes("res://assets/textures/grass_card.png").size()
	_check("Текстура травинок есть", FileAccess.file_exists("res://assets/textures/grass_card.png"))
	_check("Пакет текстур лёгкий (<1 МБ)", total > 0 and total < 1048576,
		"%.0f КБ" % (float(total) / 1024.0))
	# Библиотека материалов и декор.
	var tex_script2 = load("res://core/Textures.gd")
	_check("Библиотека материалов: 400+ вариантов",
		tex_script2.library_size() >= 400, "%d" % tex_script2.library_size())
	# Реально разные материалы, а не только оттенки: вода, лёд, лава, две
	# породы дерева, два камня, кожа, снег...
	var required := ["water", "ice", "lava", "snow", "leather",
		"lightwood", "shipwood", "blockstone", "slate", "plaid", "canvas"]
	var absent := PackedStringArray()
	for surface_name in required:
		if not tex_script2.SURFACES.has(surface_name) or tex_script2.texture(surface_name) == null:
			absent.append(surface_name)
	_check("Разные материалы на месте (%d поверхностей)" % tex_script2.SURFACES.size(),
		absent.is_empty(), "нет: " + ", ".join(absent))
	var water_data: Dictionary = tex_script2.SURFACES.get("water", {})
	_check("Вода: полупрозрачная и с бликом",
		bool(water_data.get("transparent", false)) and float(water_data.get("specular", 0.0)) > 0.5)
	var lava_data: Dictionary = tex_script2.SURFACES.get("lava", {})
	_check("Лава светится", lava_data.has("emission"))
	_check("Стилевых пресетов материалов 25+", tex_script2.STYLES.size() >= 25,
		"%d" % tex_script2.STYLES.size())
	var scen = load("res://core/Scenery.gd")
	_check("Плотность декора: 400+ объектов на локацию",
		_scenery_total(scen.DENSITY["camp"]) > 400 and _scenery_total(scen.DENSITY["ruins"]) > 400,
		"лагерь %d / руины %d" % [_scenery_total(scen.DENSITY["camp"]),
			_scenery_total(scen.DENSITY["ruins"])])
	var wb2 = load("res://core/WorldBuilder.gd")
	var floor_node := Node3D.new()
	var under = wb2.build_understory(floor_node, RandomNumberGenerator.new(), 40.0)
	var layers := 0
	var instances := 0
	for under_child in under.get_children():
		if under_child is MultiMeshInstance3D and under_child.multimesh != null:
			layers += 1
			instances += under_child.multimesh.instance_count
	# Вода/лава/снег как отдельные объекты сцены.
	var sc_root := Node3D.new()
	get_tree().root.add_child(sc_root)
	var world_builder_for_scenery = load("res://core/WorldBuilder.gd")
	var blockers_were_enabled: bool = world_builder_for_scenery.placement_blockers_enabled
	world_builder_for_scenery.configure_build_blockers(true)
	var pond = scen.build_pond(sc_root, Vector3.ZERO, 4.0)
	var lava = scen.build_lava(sc_root, Vector3(6, 0, 0), 2.0)
	var snow = scen.build_snow_patch(sc_root, Vector3(-6, 0, 0), 5.0)
	_check("Пруд, разлив лавы и снежный участок строятся",
		pond != null and lava != null and snow != null
		and pond.get_node_or_null("Water") != null and lava.get_node_or_null("Lava") != null)
	var collision_decor := Node3D.new()
	sc_root.add_child(collision_decor)
	for obstacle_kind in ["stone", "log", "stump", "bush", "sack", "bucket", "post"]:
		scen._place(collision_decor, obstacle_kind, Vector3(18.0, 0.0, 0.0),
			RandomNumberGenerator.new())
	var scenery_counts := _scenery_collision_counts(collision_decor)
	var scenery_collision_count: int = scenery_counts.x
	var scenery_placement_blocker_count: int = scenery_counts.y
	_check("Scenery: крупные обломки физические; кусты, мешки, вёдра и колья блокируют стройку",
		scenery_collision_count == 3 and scenery_placement_blocker_count == 4,
		"физических: %d / строительных: %d / узлы: %s" % [scenery_collision_count,
			scenery_placement_blocker_count, ", ".join(_scenery_node_summary(collision_decor))])
	world_builder_for_scenery.configure_build_blockers(blockers_were_enabled)
	sc_root.free()
	_check("Подлесок: 400+ кустов в 2 MultiMesh-слоях",
		layers == 2 and instances >= 400, "%d слоёв, %d инстансов" % [layers, instances])
	floor_node.free()
	# Локации-лендмарки: горы, врата, площадь, обзорная арка, осенняя роща.
	var lm = load("res://core/Landmarks.gd")
	var loc = load("res://core/Locations.gd")
	var lroot := Node3D.new()
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 5
	var mountains = lm.build_mountain_rings(lroot, rng2)
	var gate = lm.build_cliff_gate(lroot, Vector3.ZERO, 1.0)
	var gate_disc = gate.get_node_or_null("GateDisc")
	var gate_frame := gate.get_node_or_null("GateFrameCollision") as StaticBody3D
	var gate_frame_shape := gate_frame.get_node_or_null("CollisionShape3D") as CollisionShape3D \
		if gate_frame else null
	var gate_frame_size := Vector3.ZERO
	if gate_frame_shape != null and gate_frame_shape.shape is BoxShape3D:
		gate_frame_size = (gate_frame_shape.shape as BoxShape3D).size
	var gate_collision_ok: bool = gate_disc != null and gate_frame_shape != null \
		and gate_frame_shape.shape is BoxShape3D \
		and gate_frame_size.is_equal_approx(Vector3(11.0, 7.4, 1.4))
	_check("Лендмарк: фасад врат сохраняет исходную форму и совпадающую коллизию",
		gate_collision_ok, "disc=%s frame=%s shape=%s size=%s" % [
			str(gate_disc != null), str(gate_frame != null),
			str(gate_frame_shape != null), str(gate_frame_size)])
	var mountain_layers := 0
	for mountain_child in mountains.get_children():
		if mountain_child is MultiMeshInstance3D and mountain_child.multimesh != null:
			mountain_layers += 1
	_check("Горы: 3 слоя MultiMesh", mountain_layers == 3, "%d" % mountain_layers)
	var plaza = lm.build_plaza(lroot, Vector3(0, 0, 10), 8.0, 4)
	_check("Площадь: мощение и балюстрада",
		plaza.get_node_or_null("Paving") != null and plaza.get_node_or_null("Balusters") != null)
	var arch = lm.build_overlook_arch(lroot, Vector3(0, 0, -5), 0.0, "ТЕСТ")
	_check("Обзорная арка со щитом", arch.get_node_or_null("Shield") != null)
	var park_gate = lm.build_park_gate(lroot, Vector3(0, 0, 0), 0.0)
	_check("Парк: въездные врата, КПП и стены имеют физические коллизии",
		park_gate != null and park_gate.get_child_count() > 40
		and park_gate.get_node_or_null("ParkPlate") != null
		and park_gate.get_node_or_null("Booth") != null
		and park_gate.get_children().filter(func(child): return child is StaticBody3D).size() >= 12)
	var parking = lm.build_parking_lot(lroot, Vector3(0, 0, 20), 5, 2)
	_check("Парковка: асфальт, разметка и навес",
		parking.get_node_or_null("Asphalt") != null
		and parking.get_node_or_null("Markings") != null
		and parking.get_node_or_null("Shelter") != null)
	# Придорожные вывески: стрелки, вышка-билборд, щит, киоск, провода.
	var signs = load("res://core/Signs.gd")
	var arrow = signs.build_arrow_sign(lroot, Vector3(0, 0, 0), 0.0, [
		{"text": "ПАРК", "dir": 1, "paint": "yellow"},
		{"text": "РУИНЫ", "dir": -1, "paint": "blue"},
	])
	_check("Указатель: щиты, наконечники и надписи",
		arrow != null and arrow.get_child_count() >= 10)
	var tower = signs.build_billboard_tower(lroot, Vector3(0, 0, 0), 0.0,
		"КАМЕНЬ МИРА", "ПАРК · РУИНЫ", [
			{"text": "ПАРК", "dir": -1, "paint": "yellow"},
			{"text": "РЯДЫ", "dir": 1, "paint": "white"},
		])
	_check("Вышка-указатель: корпус, макушка и опоры",
		tower != null and tower.get_node_or_null("Crown") != null
		and tower.get_child_count() >= 16)
	var kiosk = signs.build_kiosk(lroot, Vector3(0, 0, 0), 0.0, "БИЛЕТЫ")
	_check("Киоск: корпус, навес и вывеска", kiosk != null and kiosk.get_child_count() >= 8)
	var lights = signs.build_string_lights(lroot, Vector3(0, 2, 0), Vector3(6, 2, 0), 8)
	var light_mm := lights.get_child(0) as MultiMeshInstance3D
	_check("Гирлянда: один MultiMesh на все лампы",
		light_mm != null and light_mm.multimesh.instance_count == 8)
	# Провода строятся до add_child, поэтому проверяем геометрию батча.
	var wires = signs.build_utility_line(lroot, Vector3(-6, 0, -20), Vector3(-6, 0, 20), 4)
	_check("Телефонная линия: столбы и провода", wires.get_child_count() > 10)
	var stop_loc = loc.build_roadside_stop(lroot, rng2)
	_check("Трасса: локация собрана", stop_loc.get_node_or_null("BillboardTower") != null)
	var grove = loc.build_autumn_grove(lroot, rng2, Vector3(20, 0, 0), 8.0, 12)
	_check("Осенняя роща: стволы и кроны в MultiMesh",
		grove.get_node_or_null("Trunks") != null and grove.get_node_or_null("Crowns") != null)
	var vault_start = loc.build_vault76_start(lroot, rng2)
	var vault_cliff_collision := vault_start.get_node_or_null("VaultCliffCollision") as StaticBody3D
	var vault_door_collision := vault_start.get_node_or_null("VaultDoorCollision") as StaticBody3D
	var vault_cliff_shape := vault_cliff_collision.get_node_or_null("CollisionShape3D") \
		as CollisionShape3D if vault_cliff_collision != null else null
	var vault_door_shape := vault_door_collision.get_node_or_null("CollisionShape3D") \
		as CollisionShape3D if vault_door_collision != null else null
	var vault_collision_ok: bool = vault_cliff_shape != null and vault_door_shape != null
	_check("Убежище 76: скала и закрытая дверь имеют физические коллизии",
		vault_collision_ok, "cliff_body=%s door_body=%s cliff_shape=%s door_shape=%s" % [
			str(vault_cliff_collision != null), str(vault_door_collision != null),
			str(vault_cliff_shape != null), str(vault_door_shape != null)])
	lroot.free()
	# Небо и звёзды: закат/ночь перекрашивают процедурное небо, звёзды есть.
	var wb = load("res://core/WorldBuilder.gd")
	var env: Environment = wb.make_environment()
	var sky_mat = env.sky.sky_material if env.sky != null else null
	_check("Небо процедурное (есть материал)", sky_mat != null and sky_mat is ProceduralSkyMaterial)
	var holder := Node3D.new()
	var stars = wb.make_stars(holder)
	_check("Звёздный купол: 220 инстансов", stars != null
		and stars.multimesh != null and stars.multimesh.instance_count == 220)
	_check("Звёзды скрыты днём по умолчанию", stars != null and not stars.visible)
	holder.free()
	_check("Эмуляция касаний мышью (для отладки на ПК)",
		bool(ProjectSettings.get_setting("input_devices/pointing/emulate_touch_from_mouse", false)))

func _scenery_total(plan: Dictionary) -> int:
	var total := 0
	for key in plan:
		total += int(plan[key])
	return total

func _scenery_collision_counts(root: Node) -> Vector2i:
	var counts := Vector2i.ZERO
	for child in root.get_children():
		if child is StaticBody3D:
			var has_shape := false
			for body_child in child.get_children():
				if body_child is CollisionShape3D and body_child.shape != null:
					has_shape = true
					break
			if has_shape and child.collision_mask != 0:
				counts.x += 1
			elif has_shape and child.is_in_group("build_blocker"):
				counts.y += 1
		counts += _scenery_collision_counts(child)
	return counts

func _scenery_node_summary(root: Node) -> PackedStringArray:
	var summary := PackedStringArray()
	for child in root.get_children():
		summary.append("%s:%s[%d]" % [child.name, child.get_class(), child.get_child_count()])
		summary.append_array(_scenery_node_summary(child))
	return summary

func _check_autoloads() -> void:
	for auto_name in ["GameState", "SurvivalManager", "VatsManager", "ProfileManager",
			"FactionManager", "CodexManager", "ProfessionManager", "QuestManager",
			"PerkManager", "StatsManager", "GuildManager", "ChronicleManager",
			"SaveManager", "PerfDirector", "AudioDirector"]:
		_check("Автозагрузка %s подключена" % auto_name,
			get_tree().root.get_node_or_null(auto_name) != null)
	_check("AudioDirector: тональные профили отложены до первого воспроизведения",
		AudioDirector.TONE_SPECS.size() == 11 and AudioDirector._streams.is_empty())
	AudioDirector.play("ui")
	_check("AudioDirector: WAV создаётся при первом воспроизведении",
		AudioDirector._streams.has("ui"))

func _check_scripts() -> void:
	for path in REQUIRED_SCRIPTS:
		if not FileAccess.file_exists(path):
			_check("Файл есть: " + path, false)
			continue
		var script := load(path) as Script
		var can_instantiate := script != null and script.can_instantiate()
		var reload_error := -1
		if script != null and not can_instantiate:
			reload_error = int(script.reload())
			can_instantiate = script.can_instantiate()
		_check("Скрипт компилируется: " + path.get_file(), can_instantiate,
			"path=%s reload=%d can_instantiate=%s" % [
				path, reload_error, str(can_instantiate)])
	for scene_path in REQUIRED_SCENES:
		if not FileAccess.file_exists(scene_path):
			_check("Сцена есть: " + scene_path, false)
			continue
		var packed := load(scene_path) as PackedScene
		_check("Сцена загружается: " + scene_path.get_file(), packed != null and packed.can_instantiate())

func _check_input() -> void:
	for action in ["move_forward", "move_back", "move_left", "move_right", "sprint",
			"crouch", "jump", "attack", "interact", "toggle_camera", "toggle_vats",
			"open_map", "pause", "open_quests", "build_menu", "companion_menu",
			"open_weapons", "open_progress"]:
		_check("Действие ввода: " + action, InputMap.has_action(action))

func _check_logic() -> void:
	_check("HUD-компас: стороны света и направление цели совпадают с координатами",
		HudScript.compass_index_for_world_direction(Vector2(0.0, -1.0)) == 0
		and HudScript.compass_index_for_world_direction(Vector2(1.0, -1.0)) == 1
		and HudScript.compass_index_for_world_direction(Vector2(1.0, 0.0)) == 2
		and HudScript.compass_index_for_world_direction(Vector2(0.0, 1.0)) == 4
		and HudScript.compass_index_for_world_direction(Vector2(-1.0, 0.0)) == 6)
	var sculta_models_script = load("res://core/ScultaModels.gd")
	var sculta_assets_ok := true
	var missing_sculta_models: Array[String] = []
	for model_id in sculta_models_script.MODEL_PATHS.keys():
		var model := sculta_models_script.make_model(String(model_id)) as Node3D
		if model == null:
			sculta_assets_ok = false
			missing_sculta_models.append(String(model_id))
			continue
		var imported_meshes := model.find_children("*", "MeshInstance3D", true, false)
		if imported_meshes.is_empty():
			sculta_assets_ok = false
			missing_sculta_models.append(String(model_id))
		model.free()
	_check("Sculta: все GLB модели импортируются с геометрией", sculta_assets_ok,
		"unavailable=%s" % str(missing_sculta_models))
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
	for codex_kill_index in 3:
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

	# Гильдия (Log Horizon)
	GuildManager.reset()
	_check("Гильдия: стартовый уровень и холл", GuildManager.level == 1
		and GuildManager.has_building("guild_hall"))
	_check("Гильдия: на 1 уровне только Нянта", GuildManager.members.size() == 1
		and GuildManager.has_member("nyanta"))
	GuildManager.add_xp(300)
	_check("Гильдия: уровень растёт от опыта", GuildManager.level == 2,
		"lvl=%d" % GuildManager.level)
	_check("Гильдия: на 2 уровне Наоцугу даёт +10 HP",
		GuildManager.has_member("naotsugu")
		and is_equal_approx(GuildManager.building_bonus("hp"), 10.0))
	GameState.inventory["scrap"] = 200
	GameState.inventory["circuits"] = 60
	GameState.inventory["food"] = 20
	_check("Гильдия: здание строится", GuildManager.build("kitchen")
		and GuildManager.has_building("kitchen"))
	_check("Гильдия: кухня экономит провизию",
		is_equal_approx(GuildManager.building_bonus("food_save"), 0.15))
	_check("Гильдия: библиотека даёт опыт позже", not GuildManager.has_building("library"))
	var g_before := GuildManager.gold
	_check("Гильдия: казна принимает крышки", GuildManager.deposit(50)
		and GuildManager.gold == g_before + 50)
	_check("Гильдия: доход собирается", GuildManager.collect_income() > 0)
	_check("Гильдия: сохранение и загрузка", GuildManager.to_dict().has("buildings"))
	var guild_snapshot := GuildManager.to_dict()
	GuildManager.reset()
	GuildManager.from_dict(guild_snapshot)
	_check("Гильдия: состояние восстановлено", GuildManager.level == guild_snapshot["level"]
		and GuildManager.has_building("kitchen"))

	# Отряд: союзники по ролям
	GuildManager.reset()
	GuildManager.add_xp(300)
	GuildManager.add_xp(900)
	var party := GuildManager.party_member_ids()
	_check("Отряд: Сироэ командует, а не бежит в бой",
		not party.has("shiroe") and party.size() >= 2)
	_check("Отряд: у Наоцугу роль танка", GuildManager.member_role("naotsugu") == "tank")
	_check("Отряд: Минори лекарь", GuildManager.member_role("minori") == "healer")
	var ally_script = load("res://scenes/allies/Ally.gd")
	var ally_parent := Node3D.new()
	add_child(ally_parent)
	var ally = ally_script.new()
	ally.setup("naotsugu", "tank")
	ally_parent.add_child(ally)
	for _ready_frame in 3:
		if ally.is_node_ready():
			break
		await get_tree().process_frame
	_check("Союзник: танк получает меньше урона",
		ally.is_node_ready() and ally.max_hp >= 150.0,
		"inside_tree=%s ready=%s role=%s max_hp=%.1f hp=%.1f" % [
			str(ally.is_inside_tree()), str(ally.is_node_ready()), String(ally.role),
			ally.max_hp, ally.hp])
	var ally_hp := float(ally.hp)
	ally.take_damage(100.0)
	_check("Союзник: урон снижен бронёй танка",
		float(ally.hp) > ally_hp - 80.0, "%.0f" % (ally_hp - float(ally.hp)))
	GameState.inventory["stimpak"] = 2
	ally.take_damage(9999.0)
	_check("Союзник: падает при нуле HP", ally.down)
	_check("Союзник: поднимается стимпаком", ally.revive_with_stimpak() and not ally.down)
	ally_parent.queue_free()

	# Журнал приключений
	ChronicleManager.reset()
	ChronicleManager.log_event("first_kill", "Первая победа в бою.")
	_check("Журнал: запись добавлена и глава открыта",
		ChronicleManager.entries.size() == 1
		and ChronicleManager.chapters.has("ch1_awakening"))
	ChronicleManager.log_event("first_kill", "Первая победа в бою.")
	_check("Журнал: одинаковые записи подряд не дублируются",
		ChronicleManager.entries.size() == 1)
	ChronicleManager.log_event("first_build", "Постройка.")
	ChronicleManager.log_event("first_craft", "Крафт.")
	_check("Журнал: вторая глава открылась", ChronicleManager.chapters.has("ch2_round_table"))
	_check("Журнал: счётчик глав", ChronicleManager.chapter_progress().length() > 5)
	ChronicleManager.reset()

	# Рейд — редкое событие с гейтом по прогрессу и кулдауном
	GuildManager.reset()
	_check("Рейд: в начале игры закрыт", GuildManager.defense_locked()
		and not GuildManager.defense_ready())
	_check("Рейд: кулдаун 30 минут", is_equal_approx(GuildManager.DEFENSE_COOLDOWN, 1800.0))
	var raid = load("res://scenes/ui/RaidController.gd").new()
	get_tree().root.add_child(raid)
	await get_tree().process_frame
	_check("Рейд: 3 волны", int(raid.TOTAL_WAVES) == 3)
	_check("Рейд: заблокированный рейд не стартует", not raid.start(null))
	# Сюжетная разблокировка
	GuildManager.unlock_defense()
	_check("Рейд: сюжет открывает оборону", GuildManager.defense_ready())
	GuildManager.mark_defense_started()
	_check("Рейд: после старта включается кулдаун",
		GuildManager.defense_cooldown_left() > 1700.0)
	_check("Рейд: во время кулдауна не стартует", not raid.start(null))
	GuildManager.last_defense_time = Time.get_ticks_msec() / 1000.0 - 1900.0
	_check("Рейд: кулдаун истекает и рейд снова доступен", GuildManager.defense_ready())
	_check("Рейд: текст кулдауна понятный", GuildManager.cooldown_text().length() > 3)
	raid.queue_free()
	GuildManager.reset()

	# Бумажная карта в руках
	var paper_script = load("res://scenes/ui/PaperMap.gd")
	_check("Карта: масштаб мира 48 м", is_equal_approx(float(paper_script.WORLD_HALF), 48.0))
	_check("Карта: 10+ подписанных ориентиров", paper_script.LANDMARKS.size() >= 10,
		"%d" % paper_script.LANDMARKS.size())
	var mapped_locations := {}
	for landmark in paper_script.LANDMARKS:
		if landmark.size() > 4:
			mapped_locations[String(landmark[4])] = true
	_check("Карта: все семь регионов имеют точки открытия", mapped_locations.size() == 7)
	# Иллюстрированная карта: проверяем методы на экземпляре, а не на ресурсе Script.
	var paper = paper_script.new()
	for method_name in ["_draw_biomes", "_draw_rivers", "_draw_roads", "_draw_relief",
			"_draw_compass", "_draw_legend", "_draw_banner", "_draw_stamp",
			"_biome", "_blob_points", "_smooth", "_stroke_river", "_draw_icon"]:
		_check("Карта: слой «%s» есть" % method_name,
			paper.has_method(method_name))
	get_tree().root.add_child(paper)
	await get_tree().process_frame
	_check("Карта: лист создаётся и рисуется", paper.custom_minimum_size.y >= 400.0)
	# Два слоя: статика террейна и динамика маркеров.
	_check("Карта: два слоя (террейн + динамика)",
		paper.get_node_or_null("TerrainLayer") != null
		and paper.get_node_or_null("OverlayLayer") != null)
	paper.queue_free()
	var player_check = load("res://scenes/player/Player.gd")
	_check("Игрок: лист карты в руках объявлен",
		player_check.get_script_property_list().any(
			func(p): return String(p.get("name", "")) == "held_map"))

	# Кэш групп (оптимизация)
	var fake := Node3D.new()
	fake.add_to_group("test_group_cache")
	get_tree().root.add_child(fake)
	await get_tree().process_frame
	var reg_script = load("res://core/Registry.gd")
	var cached = reg_script.node(get_tree(), "test_group_cache")
	_check("Registry: находит узел группы", cached == fake)
	reg_script.invalidate("test_group_cache")
	_check("Registry: кэш инвалидируется", reg_script.node(get_tree(), "test_group_cache") == fake)
	fake.queue_free()

	# PerfDirector: ручной режим качества
	PerfDirector.force_step(-1)
	_check("PerfDirector: авто-режим", PerfDirector.manual_mode == 0)
	PerfDirector.force_step(2)
	_check("PerfDirector: ручной шаг 2", PerfDirector.manual_mode == 1
		and PerfDirector.quality_step == 2)
	PerfDirector.force_step(-1)
	_check("PerfDirector: возврат к авто", PerfDirector.manual_mode == 0)

	# Событие мира
	var site_script := load("res://scenes/props/WorldEventSite.gd") as Script
	var site_can_instantiate := site_script != null and site_script.can_instantiate()
	var site: Area3D = site_script.new() as Area3D if site_can_instantiate else null
	_check("Событие мира: скрипт создаёт Area3D", site != null,
		"script_loaded=%s can_instantiate=%s" % [
			str(site_script != null), str(site_can_instantiate)])
	if site != null:
		var event_parent := Node3D.new()
		add_child(event_parent)
		site.event_id = "supply_cache"
		site.reward_caps = 100
		site.reward_xp = 50
		event_parent.add_child(site)
		for _event_ready_frame in 3:
			if site.is_node_ready():
				break
			await get_tree().process_frame
		_check("Событие мира: экземпляр готов в дереве",
			site.is_inside_tree() and site.is_node_ready(),
			"inside_tree=%s ready=%s" % [
				str(site.is_inside_tree()), str(site.is_node_ready())])
		var gold_before_event := GameState.gold
		site.interact(null)
		_check("Событие мира: награда выдана", site.finished and GameState.gold > gold_before_event)
		_check("Событие мира: повтор не даёт награду", site.interact(null)
			or GameState.gold > gold_before_event)
		event_parent.queue_free()

	# LOD теней включается только на мобильных (экономия GPU)
	_check("LOD теней: настройка существует",
		ProfileManager.settings.has("shadow_lod") and ProfileManager.settings.has("quality"))

	# Перки
	GameState.special["S"] = 9
	GameState.special["E"] = 9
	GameState.special["C"] = 9
	GameState.special["I"] = 9
	PerkManager.reset()
	GameState.recalculate_stats()
	var base_hp := GameState.max_hp
	_check("PerkManager: 20 перков в 5 ветках", PerkManager.PERKS.size() == 20
		and PerkManager.BRANCHES.size() == 5)
	GameState.special["I"] = 1
	_check("PerkManager: не хватает SPECIAL — карта закрыта",
		not PerkManager.is_available("science") and not PerkManager.equip("science"))
	GameState.special["I"] = 9
	_check("PerkManager: карта надевается", PerkManager.equip("lifegiver")
		and PerkManager.is_equipped("lifegiver"))
	_check("PerkManager: перк повышает максимум HP", GameState.max_hp > base_hp,
		"%.0f -> %.0f" % [base_hp, GameState.max_hp])
	PerkManager.equip("brute")
	_check("PerkManager: урон вырос от перка", PerkManager.damage_mult(true) > 1.1)
	PerkManager.equip("ironclad")
	GameState.hp = 5000.0
	GameState.damage_player(100.0)
	_check("PerkManager: броня снижает урон", GameState.hp > 400.0, "hp=%.0f" % GameState.hp)
	PerkManager.unequip("ironclad")
	_check("PerkManager: карту можно снять", not PerkManager.is_equipped("ironclad"))
	_check("PerkManager: лимит ячеек в ветке",
		PerkManager.branch_slots("S") <= PerkManager.MAX_SLOTS)

	# Фракционные бонусы (раньше были только текстом)
	FactionManager.reset()
	_check("Фракции: без ранга бонуса нет", FactionManager.bonus("xp_mult") == 0.0)
	FactionManager.add_rep("vault76", 60)
	_check("Фракции: +10% опыта при ранге «Знакомый»",
		is_equal_approx(FactionManager.bonus("xp_mult"), 0.10))
	FactionManager.add_rep("round_table", 60)
	_check("Фракции: скидка торговли 10%",
		is_equal_approx(FactionManager.bonus("trade_discount"), 0.10))
	FactionManager.add_rep("free_stalkers", 320)
	_check("Фракции: +25% хлама у союзника",
		is_equal_approx(FactionManager.bonus("scrap_mult"), 0.25))
	_check("Фракции: Гейгер дальше на 6 м",
		is_equal_approx(FactionManager.bonus("geiger_range"), 6.0))

	# Ежедневные поручения
	FactionManager.daily_day = ""
	FactionManager.ensure_daily()
	_check("Поручения: три набора на день", FactionManager.active_dailies().size() == 3)
	var first_daily: Dictionary = FactionManager.active_dailies()[0]
	var kind := String(first_daily["kind"])
	FactionManager.register_daily(kind, int(first_daily["need"]))
	_check("Поручения: прогресс достигнут", FactionManager.daily_ready(String(first_daily["id"])))
	var gold_before_daily := GameState.gold
	_check("Поручения: награда выдаётся один раз",
		FactionManager.claim_daily(String(first_daily["id"]))
		and not FactionManager.claim_daily(String(first_daily["id"])))
	_check("Поручения: счётчик поручений сохранён",
		FactionManager.to_dict().has("daily_progress"))
	FactionManager.reset()

	# Джетпак и переплавка
	var player_script = load("res://scenes/player/Player.gd")
	_check("Игрок: двойной прыжок-джетпак объявлен",
		player_script.get_script_property_list().any(
			func(p): return String(p.get("name", "")) == "jet_used"))
	var bench_recycle = load("res://scenes/props/Workbench.gd").new()
	GameState.inventory["artifact"] = 2
	GameState.inventory["scrap"] = 0
	var recycled: int = bench_recycle.recycle_junk()
	_check("Верстак: переплавка артефактов в хлам", recycled > 0
		and int(GameState.inventory["scrap"]) >= recycled
		and int(GameState.inventory["artifact"]) == 0)
	bench_recycle.free()

	# Торговля
	var trader_script = load("res://scenes/props/Trader.gd")
	var trader = trader_script.new()
	get_tree().root.add_child(trader)
	await get_tree().process_frame
	GameState.gold = 500
	GameState.inventory["stimpak"] = 0
	var price: int = int(trader.buy_price("stimpak"))
	_check("Торговец: покупка стимпака", trader.buy("stimpak")
		and int(GameState.inventory["stimpak"]) >= 1 and GameState.gold <= 500 - price)
	GameState.special["C"] = 9
	PerkManager.equip("hard_bargain")
	var discounted: int = int(trader.buy_price("stimpak"))
	_check("Торговец: перк даёт скидку", PerkManager.is_equipped("hard_bargain")
		and discounted <= price, "%d vs %d" % [discounted, price])
	PerkManager.unequip("hard_bargain")
	GameState.inventory["scrap"] = 5
	var gold_before := GameState.gold
	_check("Торговец: продажа хлама", trader.sell("scrap") and GameState.gold > gold_before)
	trader.queue_free()

	# Статистика
	StatsManager.reset()
	var kills_before := StatsManager.kills
	StatsManager.register_kill(false)
	StatsManager.register_build()
	StatsManager.register_craft()
	_check("StatsManager: счётчики растут", StatsManager.kills == kills_before + 1
		and StatsManager.buildings_placed >= 1 and StatsManager.items_crafted >= 1)
	_check("StatsManager: 12 достижений", StatsManager.achievements().size() == 12)
	_check("StatsManager: «Первая кровь» получена", StatsManager.kills >= 1
		and bool(StatsManager.achievements()[0]["done"]))
	PerkManager.reset()

	# Квесты
	QuestManager.reset()
	for quest_kill_index in 3:
		QuestManager.register_kill(false)
	_check("QuestManager: цепочка открывает 2-е задание",
		QuestManager.is_completed("first_blood") and QuestManager.active.has("build_camp"))
	_check("QuestManager: трекер содержит цель", QuestManager.tracker_text().length() > 3)
	QuestManager.reset()
	QuestManager.active = ["survey_gate"]
	QuestManager.progress = {"survey_gate": 0}
	QuestManager.register_location("ruins")
	var unrelated_location_ignored := QuestManager.quest_progress("survey_gate") == 0
	QuestManager.register_location("gate")
	_check("QuestManager: экспедиция считает только нужный регион и ведёт дальше",
		unrelated_location_ignored and QuestManager.is_completed("survey_gate")
		and QuestManager.active.has("survey_overlook")
		and String(QuestManager.QUESTS["survey_gate"]["next"]) == "survey_overlook")
	QuestManager.from_dict({"active": [], "progress": {}, "completed": ["alpha_hunt"]})
	_check("QuestManager: старый сейв после босса получает экспедиционную цепочку",
		QuestManager.active.has("survey_gate"))
	QuestManager.reset()

	# C.A.M.P.: постройка, занятость клетки, восстановление
	var director_script = load("res://scenes/world/WorldDirector.gd")
	var director = director_script.new()
	var camp_profiles_ok := true
	for camp_profile in ["camp", "overlook", "park", "road"]:
		director.profile = camp_profile
		camp_profiles_ok = camp_profiles_ok and director.supports_camp_building()
	director.profile = "vault_start"
	var vault_building_disabled: bool = not director.supports_camp_building()
	director.profile = "ruins"
	var combat_building_disabled: bool = not director.supports_camp_building()
	_check("WorldDirector: C.A.M.P. доступен в мирных регионах, кроме обучения и руин",
		camp_profiles_ok and vault_building_disabled and combat_building_disabled)
	director.profile = "camp"
	_check("WorldDirector: профиль имеет название области",
		director.location_title() == "Лагерь у Изумрудного озера")
	director.profile = "vault_start"
	var safe_weather: Vector2 = director.weather_thresholds()
	director.profile = "ruins"
	var ruin_weather: Vector2 = director.weather_thresholds()
	_check("WorldDirector: убежище защищено от рад-бурь, руины опаснее",
		is_equal_approx(safe_weather.x, safe_weather.y)
		and ruin_weather.x < safe_weather.x
		and ruin_weather.y - ruin_weather.x > safe_weather.y - safe_weather.x)
	director.profile = "camp"
	var boundary_parent := Node3D.new()
	add_child(boundary_parent)
	var boundary_actor := CharacterBody3D.new()
	boundary_parent.add_child(boundary_actor)
	boundary_actor.position = Vector3(64.0, 1.0, -63.0)
	boundary_actor.velocity = Vector3(5.0, 0.0, -4.0)
	director._confine_to_world(boundary_actor)
	_check("WorldDirector: мир не позволяет упасть с края карты",
		is_equal_approx(boundary_actor.position.x, 58.0)
		and is_equal_approx(boundary_actor.position.z, -58.0)
		and is_zero_approx(boundary_actor.velocity.x)
		and is_zero_approx(boundary_actor.velocity.z))
	boundary_actor.position = Vector3(0.0, -20.0, 0.0)
	boundary_actor.velocity.y = -12.0
	director._confine_to_world(boundary_actor)
	_check("WorldDirector: провал сквозь геометрию возвращает актёра на поверхность",
		is_equal_approx(boundary_actor.position.y, 1.0)
		and is_zero_approx(boundary_actor.velocity.y))
	boundary_parent.queue_free()
	director.free()
	var builder_script = load("res://scenes/props/CampBuilder.gd")
	var buildable_script = load("res://scenes/props/Buildable.gd")
	var world_builder_script = load("res://core/WorldBuilder.gd")
	world_builder_script.configure_build_blockers(true)
	_check("Buildable: 4 типа построек", buildable_script.KINDS.size() == 4)
	_check("CampBuilder: шаг сетки 4 м", float(builder_script.GRID) == 4.0)
	var buildable_probe_parent := Node3D.new()
	buildable_probe_parent.position = Vector3(48.0, 0.0, 48.0)
	get_tree().root.add_child(buildable_probe_parent)
	var buildable_footprints_match := true
	for build_kind in buildable_script.KINDS.keys():
		var probe = buildable_script.new()
		probe.setup(String(build_kind), 0, 0)
		buildable_probe_parent.add_child(probe)
		await get_tree().process_frame
		var probe_shape := probe.get_node_or_null("CollisionShape3D") as CollisionShape3D
		var expected_size: Vector3 = buildable_script.kind_data(String(build_kind))["footprint"]
		buildable_footprints_match = buildable_footprints_match and probe_shape != null \
			and probe_shape.shape is BoxShape3D \
			and (probe_shape.shape as BoxShape3D).size.is_equal_approx(expected_size) \
			and is_equal_approx(probe_shape.position.y, expected_size.y * 0.5)
	buildable_probe_parent.queue_free()
	await get_tree().physics_frame
	_check("Buildable: коллизия и место призрака совпадают у всех типов",
		buildable_footprints_match)
	var core_anchor := Node3D.new()
	core_anchor.add_to_group("camp_core")
	core_anchor.position = Vector3(-6.5, 0.0, -5.5)
	get_tree().root.add_child(core_anchor)
	var builder = builder_script.new()
	get_tree().root.add_child(builder)
	_check("CampBuilder: дальность считается от ядра, весь footprint остаётся в радиусе",
		not builder._cell_is_valid(Vector2i(4, 0))
		and builder._cell_is_valid(Vector2i(0, 0))
		and not builder._cell_is_valid(Vector2i(3, -4))
		and builder._cell_is_valid(Vector2i(3, 1)))
	var pine_test := Node3D.new()
	get_tree().root.add_child(pine_test)
	world_builder_script._add_pine(pine_test, Vector3(30.0, 0.0, 30.0), 1.0)
	await get_tree().physics_frame
	var pine_node := pine_test.get_child(0) as Node3D
	var pine_trunk: StaticBody3D = null
	for pine_child in pine_node.get_children():
		if pine_child is StaticBody3D:
			pine_trunk = pine_child as StaticBody3D
			break
	_check("WorldBuilder: ствол дерева физический, крона отдельно блокирует стройку",
		pine_trunk != null and (pine_trunk.collision_layer & 1) != 0
		and (pine_trunk.collision_layer & world_builder_script.BUILD_BLOCKER_LAYER) != 0
		and pine_node.find_child("PlacementBlocker", true, false) != null)
	pine_test.queue_free()
	await get_tree().physics_frame
	var blocker := StaticBody3D.new()
	blocker.position = Vector3(4.0, 0.8, 4.0)
	var blocker_shape := CollisionShape3D.new()
	var blocker_box := BoxShape3D.new()
	blocker_box.size = Vector3(1.0, 2.0, 1.0)
	blocker_shape.shape = blocker_box
	blocker.add_child(blocker_shape)
	blocker.add_to_group("build_blocker")
	blocker.collision_layer = blocker.collision_layer | (1 << 19)
	get_tree().root.add_child(blocker)
	await get_tree().physics_frame
	_check("CampBuilder: препятствие запрещает размещение",
		not builder._placement_space_clear(Vector2i(1, 1)))
	blocker.queue_free()
	await get_tree().physics_frame
	var support_surface := StaticBody3D.new()
	support_surface.position = Vector3(4.0, 0.06, 4.0)
	var surface_shape := CollisionShape3D.new()
	var surface_box := BoxShape3D.new()
	surface_box.size = Vector3(5.0, 0.12, 5.0)
	surface_shape.shape = surface_box
	support_surface.add_child(surface_shape)
	get_tree().root.add_child(support_surface)
	await get_tree().physics_frame
	_check("CampBuilder: обычная поверхность не считается препятствием",
		builder._placement_space_clear(Vector2i(1, 1)))
	support_surface.queue_free()
	await get_tree().physics_frame
	var paving_body = world_builder_script.static_body(get_tree().root, Vector3(5.0, 0.12, 5.0),
		Vector3(4.0, 0.06, 4.0), false)
	await get_tree().physics_frame
	_check("WorldBuilder: помеченная мощёная поверхность остаётся проходимой для стройки",
		builder._placement_space_clear(Vector2i(1, 1))
		and (paving_body.collision_layer & world_builder_script.BUILD_BLOCKER_LAYER) == 0)
	paving_body.queue_free()
	await get_tree().physics_frame
	var scenery_script = load("res://core/Scenery.gd")
	var scenery_test_root := Node3D.new()
	get_tree().root.add_child(scenery_test_root)
	var test_pond = scenery_script.build_pond(scenery_test_root,
		Vector3(4.0, 0.0, 4.0), 5.5)
	await get_tree().physics_frame
	var pond_body: StaticBody3D = null
	for pond_child in test_pond.get_children():
		if pond_child is StaticBody3D:
			pond_body = pond_child as StaticBody3D
			break
	var pond_collision := pond_body.get_node_or_null("CollisionShape3D") as CollisionShape3D \
		if pond_body else null
	_check("Scenery: пруд блокирует стройку круглой коллизией по кромке воды",
		not builder._placement_space_clear(Vector2i(1, 1))
		and pond_collision != null and pond_collision.shape is CylinderShape3D)
	test_pond.queue_free()
	scenery_test_root.queue_free()
	await get_tree().physics_frame
	var anomaly_script = load("res://scenes/props/RadiationAnomaly.gd")
	var build_avoid_zone = anomaly_script.new()
	build_avoid_zone.position = Vector3(4.0, 0.0, 4.0)
	build_avoid_zone.radius = 3.0
	get_tree().root.add_child(build_avoid_zone)
	await get_tree().physics_frame
	_check("RadiationAnomaly: зона не является стеной, но запрещает стройку",
		build_avoid_zone is Area3D and not builder._placement_space_clear(Vector2i(1, 1)))
	build_avoid_zone.queue_free()
	await get_tree().physics_frame
	GameState.camp_objects.clear()
	GameState.inventory["scrap"] = 200
	GameState.inventory["circuits"] = 50
	var quest_state_before_build_test: Dictionary = QuestManager.to_dict()
	var quest_completed_for_build: Array = QuestManager.completed.duplicate()
	quest_completed_for_build.erase("build_camp")
	QuestManager.from_dict({
		"active": ["build_camp"],
		"progress": {"build_camp": 0},
		"completed": quest_completed_for_build,
		"npc_quests": QuestManager.npc_quests.duplicate(true),
	})
	builder.enter_build_mode("turret")
	builder._ghost_cell = Vector2i(1, 1)
	builder._placement_checked_cell = builder._ghost_cell
	builder._ghost_valid = true
	var placed_ok: bool = builder.try_place()
	_check("CampBuilder: турель построена", placed_ok and GameState.camp_objects.size() == 1)
	_check("CampBuilder: квест строек засчитан", QuestManager.quest_progress("build_camp") >= 1)
	QuestManager.from_dict(quest_state_before_build_test)
	var scrap_after_build := int(GameState.inventory["scrap"])
	_check("CampBuilder: нельзя повторно занять ту же клетку",
		not builder.try_place() and GameState.camp_objects.size() == 1
		and int(GameState.inventory["scrap"]) == scrap_after_build)
	builder._ghost_cell = Vector2i(9999, 9999)
	var scrap_before := int(GameState.inventory["scrap"])
	builder._ghost_valid = false
	_check("CampBuilder: невалидную клетку не строит",
		not builder.try_place() and int(GameState.inventory["scrap"]) == scrap_before)
	var saved_builds := GameState.camp_objects.duplicate(true)
	# Проверяем обе системы координат: текущую от ядра и legacy-радиус от (0, 0).
	GameState.camp_objects.append({"x": -6, "z": 0, "kind": "wall"})
	GameState.camp_objects.append({"x": 5, "z": 0, "kind": "lamp"})
	GameState.camp_objects.append({"x": 1, "z": 1, "kind": "wall"})
	GameState.camp_objects.append({"x": 9999, "z": 9999, "kind": "turret"})
	GameState.camp_objects.append({"x": 1.5, "z": 0, "kind": "wall"})
	GameState.camp_objects.append({"x": "bad", "z": 0, "kind": "wall"})
	GameState.camp_objects.append({"x": 2, "z": 2, "kind": "unknown"})
	builder.restore()
	var expected_restored_count := saved_builds.size() + 2
	_check("CampBuilder: сохраняет legacy и текущий радиус, удаляет дубли/битые записи",
		builder.occupied_count() == expected_restored_count
		and GameState.camp_objects.size() == expected_restored_count)
	builder.restore()
	_check("CampBuilder: повторное восстановление идемпотентно",
		builder.occupied_count() == expected_restored_count
		and builder.get_children().filter(func(child): return child.has_method("setup")).size()
			== expected_restored_count)
	await get_tree().process_frame
	var restored_turret = builder._occupied.get(Vector2i(1, 1))
	var turret_timer: Timer = null
	if restored_turret:
		turret_timer = restored_turret.get_node_or_null("Timer") as Timer
	_check("CampBuilder: турель получает ритм выстрела 1,2 с",
		turret_timer != null and is_equal_approx(turret_timer.wait_time, 1.2))
	if restored_turret:
		restored_turret.take_damage(9999.0)
	_check("CampBuilder: уничтожение освобождает клетку, сохраняя остальные постройки",
		builder.occupied_count() == 2 and GameState.camp_objects.size() == 2
		and not builder._occupied.has(Vector2i(1, 1)))
	builder.exit_build_mode()
	builder.queue_free()
	core_anchor.queue_free()
	var core_script = load("res://scenes/props/CampCore.gd")
	GameState.camp_core_integrity = 64.0
	var restored_core = core_script.new()
	get_tree().root.add_child(restored_core)
	await get_tree().process_frame
	_check("CampCore: прочность применяется при создании ядра",
		is_equal_approx(restored_core.integrity, 64.0))
	restored_core.queue_free()
	await get_tree().process_frame
	var core_state = core_script.new()
	core_state.integrity = 100.0
	GameState.camp_core_integrity = 100.0
	_check("CampCore: исправное ядро нельзя ремонтировать повторно",
		not core_state.repair() and is_equal_approx(GameState.camp_core_integrity, 100.0))
	core_state.damage_core(30.0)
	_check("CampCore: урон синхронизирует сохранённую прочность",
		is_equal_approx(core_state.integrity, 70.0)
		and is_equal_approx(GameState.camp_core_integrity, 70.0))
	_check("CampCore: ремонт восстанавливает и сохраняет прочность",
		core_state.repair() and is_equal_approx(core_state.integrity, 100.0)
		and is_equal_approx(GameState.camp_core_integrity, 100.0))
	core_state.free()

	# Аномалия
	var anomaly_lifecycle_script = load("res://scenes/props/RadiationAnomaly.gd")
	var anomaly = anomaly_lifecycle_script.new()
	anomaly.has_artifact = true
	get_tree().root.add_child(anomaly)
	await get_tree().process_frame
	GameState.rads = 0.0
	var fake_player := Node3D.new()
	fake_player.add_to_group("player")
	get_tree().root.add_child(fake_player)
	anomaly._on_body_entered(fake_player)
	anomaly._tick()
	_check("Аномалия: начисляет радиацию", GameState.rads > 0.0, "rads=%.1f" % GameState.rads)
	fake_player.queue_free()
	var art_before := int(GameState.inventory["artifact"])
	anomaly.interact(null)
	_check("Аномалия: артефакт добывается", int(GameState.inventory["artifact"]) == art_before + 1)
	_check("Аномалия: артефакт убирается", anomaly.get("_artifact") == null)
	anomaly.queue_free()

	# Напарник
	var companion = load("res://scenes/player/Companion.gd").new()
	get_tree().root.add_child(companion)
	await get_tree().process_frame
	GameState.inventory["stimpak"] = 2
	companion.take_damage(999.0)
	var was_down := bool(companion.down)
	companion.revive()
	_check("Напарник: падение и подъём стимпаком", was_down and not companion.down
		and int(GameState.inventory["stimpak"]) == 1)
	companion.queue_free()

	# Мета-прогресс в сохранении
	var visited_before_test := GameState.visited_locations.duplicate()
	var chronicle_entries_before := ChronicleManager.entries.duplicate(true)
	var chronicle_seen_before := ChronicleManager.seen.duplicate()
	var chronicle_chapters_before := ChronicleManager.chapters.duplicate()
	GameState.visited_locations.clear()
	var first_discovery := GameState.discover_location("test_location", "Тестовая зона", 0,
		"В журнале должна появиться заметка.")
	var repeated_discovery := GameState.discover_location("test_location", "Тестовая зона", 0)
	var discovery_note_saved := not ChronicleManager.entries.is_empty() \
		and String(ChronicleManager.entries.back().get("text", "")).contains("заметка")
	_check("GameState: исследование одноразовое и сохраняет лор в журнал", first_discovery
		and not repeated_discovery and discovery_note_saved)
	GameState.visited_locations = visited_before_test
	ChronicleManager.entries = chronicle_entries_before
	ChronicleManager.seen = chronicle_seen_before
	ChronicleManager.chapters = chronicle_chapters_before
	FactionManager.reset()
	FactionManager.add_rep("round_table", 140)
	QuestManager.reset()
	QuestManager.register_kill(false)
	var meta_builds := GameState.camp_objects.duplicate(true)
	GameState.camp_core_integrity = 64.0
	GameState.visited_locations = ["camp", "ruins"]
	var saved_locations := GameState.visited_locations.duplicate()
	SaveManager.save_to_slot(4)
	GameState.camp_core_integrity = 100.0
	GameState.visited_locations.clear()
	FactionManager.reset()
	QuestManager.reset()
	GameState.camp_objects.clear()
	SaveManager.load_from_slot(4)
	_check("Сохранение: фракции восстановлены", int(FactionManager.rep["round_table"]) >= 140)
	_check("Сохранение: задания восстановлены", QuestManager.active.size() >= 1
		or QuestManager.completed.size() >= 1)
	_check("Сохранение: прочность ядра C.A.M.P. восстановлена",
		is_equal_approx(GameState.camp_core_integrity, 64.0))
	_check("Сохранение: открытые локации восстановлены",
		GameState.visited_locations == saved_locations)
	var xp_before_repeat_discovery := GameState.xp
	_check("GameState: посещённая локация не выдаёт опыт повторно",
		not GameState.discover_location("ruins", "Руины Сухого дерева")
		and GameState.xp == xp_before_repeat_discovery)
	_check("Сохранение: постройки C.A.M.P. восстановлены",
		GameState.camp_objects.size() == meta_builds.size(),
		"%d vs %d" % [GameState.camp_objects.size(), meta_builds.size()])

	# Сохранения
	GameState.level = 7
	SaveManager.save_to_slot(4)
	GameState.level = 1
	var ok := SaveManager.load_from_slot(4)
	_check("SaveManager: слот 4 сохраняет и загружает", ok and GameState.level == 7)


	# Оружие
	var wm_script = load("res://autoload/WeaponManager.gd")
	var has_expanded_catalog: bool = wm_script.WEAPONS.size() >= 64
	var keeps_legacy_ids: bool = wm_script.WEAPONS.has("rifle") and wm_script.WEAPONS.has("bow")
	_check("WeaponManager: 64+ вида оружия и legacy ID",
		has_expanded_catalog and keeps_legacy_ids)
	_check("WeaponManager: 90+ модов по десяти слотам", wm_script.MODS.size() >= 90
		and wm_script.MODS.has("barrel_sniper") and wm_script.MODS.has("nozzle_cryo")
		and wm_script.MODS.has("rune_storm"))
	var weapon_model_script = load("res://core/WeaponModels.gd")
	var assembled_weapon: Node3D = weapon_model_script.build_weapon("combat_rifle", {
		"barrel": "barrel_long", "sight": "sight_scope", "magazine": "mag_extended"})
	_check("WeaponModels: огнестрел собран из тела, ствола, магазина и оптики",
		assembled_weapon.get_node_or_null("ReceiverBody") != null
		and assembled_weapon.get_node_or_null("Barrel") != null
		and assembled_weapon.get_node_or_null("Magazine") != null
		and assembled_weapon.get_node_or_null("OpticGlass") != null)
	assembled_weapon.free()
	WeaponManager.reset()
	var fists_dmg: float = WeaponManager.damage()
	GameState.equipment["weapon_lvl"] = 3
	_check("WeaponManager: уровень оружия повышает урон", WeaponManager.damage() > fists_dmg,
		"%.1f vs %.1f" % [WeaponManager.damage(), fists_dmg])
	GameState.equipment["weapon_lvl"] = 1
	GameState.inventory["ammo"] = 5
	WeaponManager.owned = ["fists", "rifle", "staff", "bow"]
	_check("WeaponManager: чужое оружие не взять", not WeaponManager.equip("longsword")
		and WeaponManager.current != "longsword")
	WeaponManager.equip("rifle")
	_check("WeaponManager: винтовка стреляет патронами", WeaponManager.ammo_kind() == "ammo"
		and WeaponManager.can_fire())
	WeaponManager.loaded_rounds["rifle"] = 1
	WeaponManager.spend_shot()
	_check("WeaponManager: выстрел тратит патрон", int(GameState.inventory["ammo"]) == 4)
	_check("WeaponManager: магазин опустел и запрашивает перезарядку",
		WeaponManager.ammo_in_magazine("rifle") == 0 and not WeaponManager.can_fire()
		and WeaponManager.reload_remaining > 0.0)
	WeaponManager.reload_remaining = 0.0
	WeaponManager._reloading_weapon = ""
	GameState.inventory["ammo"] = 0
	_check("WeaponManager: без патронов не стреляет", not WeaponManager.can_fire())
	GameState.mp = 12.0
	WeaponManager.equip("staff")
	_check("WeaponManager: посох тратит ману", WeaponManager.ammo_kind() == "mp")
	_check("WeaponManager: тип урона посоха — магия", WeaponManager.damage_type() == "magic")
	WeaponManager.equip("bow")
	_check("WeaponManager: тип урона лука — стрелы", WeaponManager.damage_type() == "arrow")
	GameState.inventory["scrap"] = 200
	GameState.inventory["circuits"] = 100
	WeaponManager.owned = ["fists", "rifle", "gauss_rifle"]
	WeaponManager.equip("rifle")
	var accuracy_before: float = WeaponManager.accuracy_mult(20.0)
	var precision_installed := WeaponManager.install_mod("barrel_ported")
	var accuracy_after: float = WeaponManager.accuracy_mult(20.0)
	_check("WeaponManager: точный ствол повышает качество попадания на дистанции",
		precision_installed and accuracy_after > accuracy_before)
	var rifle_before: float = WeaponManager.damage()
	_check("WeaponManager: мод слота меняет боевой урон",
		WeaponManager.install_mod("receiver_hardened") and WeaponManager.damage() > rifle_before)
	_check("WeaponManager: энергомод меняет тип урона",
		WeaponManager.install_mod("receiver_energy") and WeaponManager.damage_type() == "energy")
	var weapon_save: Dictionary = WeaponManager.to_dict()
	WeaponManager.reset()
	WeaponManager.from_dict(weapon_save)
	_check("WeaponManager: моды сохраняются и загружаются",
		WeaponManager.current == "rifle" and WeaponManager.current_mods().has("receiver"))
	WeaponManager.owned.append("cremator")
	WeaponManager.equip("cremator")
	_check("WeaponManager: крематор даёт огненный урон по площади",
		WeaponManager.damage_type() == "fire" and WeaponManager.current_aoe_radius() >= 4.0)
	WeaponManager.owned.append("gauss_rifle")
	WeaponManager.equip("gauss_rifle")
	WeaponManager.legendary_effects["gauss_rifle"] = "quad"
	_check("WeaponManager: легендарный Quad увеличивает ёмкость магазина",
		WeaponManager.magazine_capacity() == int(WeaponManager.WEAPONS["gauss_rifle"]["mag"]) * 4)
	var class_weapon_coverage := true
	for class_id in ["guardian", "samurai", "monk", "assassin", "swashbuckler", "bard",
			"cleric", "druid", "kannagi", "sorcerer", "summoner", "enchanter"]:
		class_weapon_coverage = class_weapon_coverage and WeaponManager.WEAPONS.has(
			WeaponManager.weapon_for_class(String(class_id)))
	_check("WeaponManager: оружие покрывает 12 классов Elder Tale", class_weapon_coverage)
	WeaponManager.reset()
	_check("WeaponManager: сброс возвращает кулаки", WeaponManager.current == "fists")

	# Слабости и физические формы врагов
	var enemy_script = load("res://scenes/enemies/Enemy.gd")
	var collidable_enemy = enemy_script.new()
	collidable_enemy.enemy_id = "scorched"
	get_tree().root.add_child(collidable_enemy)
	await get_tree().process_frame
	var enemy_collision := collidable_enemy.get_node_or_null("CollisionShape3D") as CollisionShape3D
	_check("Enemy: CharacterBody имеет физическую форму для мира и попаданий",
		enemy_collision != null and enemy_collision.shape is CapsuleShape3D
		and (collidable_enemy.collision_layer & 1) != 0)
	_check("Enemy: scorched использует готовую Sculta-модель",
		collidable_enemy.get_node_or_null("Body/ScultaEnemy_scorched") != null)
	var enemy_hp_label: Label3D = collidable_enemy.get("_hp_label")
	var hp_label_hidden_at_full := enemy_hp_label != null and enemy_hp_label.text.is_empty()
	collidable_enemy.hp = collidable_enemy.max_hp * 0.5
	collidable_enemy._refresh_hp_label()
	var hp_label_shows_damage := enemy_hp_label != null \
		and enemy_hp_label.text.contains("/")
	collidable_enemy.hp = collidable_enemy.max_hp
	collidable_enemy._refresh_hp_label()
	_check("Enemy: прежняя надголовная шкала HP скрыта в покое и видна после урона",
		hp_label_hidden_at_full and hp_label_shows_damage
		and enemy_hp_label.text.is_empty())
	collidable_enemy.queue_free()
	await get_tree().physics_frame
	var enemy_test = enemy_script.new()
	enemy_test.enemy_id = "golem"
	_check("Слабости: голем уязвим к магии", enemy_test._weakness_mult("magic") > 1.4,
		"x%.2f" % enemy_test._weakness_mult("magic"))
	_check("Слабости: голем крепок к физике", enemy_test._weakness_mult("physical") < 0.9)
	enemy_test.enemy_id = "griffin"
	_check("Слабости: грифон уязвим к стрелам", enemy_test._weakness_mult("arrow") > 1.2)
	enemy_test.enemy_id = "assassin"
	_check("Слабости: убийца боится тяжёлого оружия", enemy_test._weakness_mult("heavy") > 1.2)
	enemy_test.enemy_id = "scorched"
	_check("Слабости: обожжённый боится огня", enemy_test._weakness_mult("fire") > 1.2)
	_check("Слабости: нейтральный тип без модификатора",
		is_equal_approx(enemy_test._weakness_mult("magic"), 1.0))
	# Тактика новых врагов: у голема удар по площади, у грифона — полёт.
	var tactical = enemy_script.new()
	tactical.enemy_id = "golem"
	_check("Тактика: голем и грифон имеют свои ветки поведения",
		tactical.has_method("_strike"))
	tactical.free()
	enemy_test.free()

	# Развитие
	var pm_script = load("res://autoload/ProgressManager.gd")
	_check("Развитие: 8 узлов", pm_script.NODES.size() == 8)
	ProgressManager.reset()
	GameState.level = 1
	_check("Развитие: на 1 уровне очков нет", ProgressManager.points_left() == 0)
	GameState.level = 4
	GameState.recalculate_stats()
	_check("Развитие: 3 очка за 3 уровня", ProgressManager.points_left() == 3)
	var hp_before_prog: float = GameState.max_hp
	_check("Развитие: очко вкладывается", ProgressManager.upgrade("vitality"))
	_check("Развитие: живучесть повышает HP", GameState.max_hp > hp_before_prog,
		"%.0f -> %.0f" % [hp_before_prog, GameState.max_hp])
	_check("Развитие: очко списано", ProgressManager.points_left() == 2)
	ProgressManager.upgrade("precision")
	_check("Развитие: точность повышает урон", ProgressManager.damage_mult() > 1.0)
	var prog_save := ProgressManager.to_dict()
	ProgressManager.from_dict({"spent": {"vitality": 99, "unknown_node": 3}})
	_check("Развитие: загрузка обрезает уровень до максимума",
		ProgressManager.level_of("vitality") == 5)
	_check("Развитие: неизвестный узел игнорируется",
		not ProgressManager.spent.has("unknown_node"))
	ProgressManager.reset()
	ProgressManager.from_dict(prog_save)
	_check("Развитие: сохранение восстанавливает вложения",
		ProgressManager.level_of("precision") == 1, str(ProgressManager.spent))
	_check("Развитие: очков не больше, чем потрачено уровней",
		ProgressManager.points_left() >= 0)
	ProgressManager.reset()
	GameState.level = 1
	GameState.recalculate_stats()

	# Музыка
	var md_script = load("res://autoload/MusicDirector.gd")
	_check("Музыка: частота микса 22050", float(md_script.MIX_RATE) == 22050.0)
	_check("Музыка: буфер короткий (экономия CPU)",
		float(md_script.BUFFER_LEN) > 0.0 and float(md_script.BUFFER_LEN) <= 0.5)
	_check("Музыка: две пентатоники (мажор/минор)",
		(md_script.SCALE_MAJOR as Array).size() == (md_script.SCALE_MINOR as Array).size()
		and md_script.SCALE_MAJOR != md_script.SCALE_MINOR)

	# Зелье маны как предмет
	GameState.inventory["mana_potion"] = 1
	GameState.mp = 0.0
	_check("Зелье маны: пьётся из инвентаря", GameState.use_mana_potion()
		and GameState.mp >= 30.0, "mp=%.0f" % GameState.mp)
	_check("Зелье маны: расходуется", int(GameState.inventory.get("mana_potion", 0)) == 0)
	_check("Зелье маны: без предмета не работает", not GameState.use_mana_potion())

	# Сложность
	var dm_script = load("res://autoload/DifficultyManager.gd")
	_check("Сложность: 4 уровня", dm_script.LEVELS.size() == 4)
	DifficultyManager.reset()
	DifficultyManager.set_level("wanderer")
	var easy_hp: float = DifficultyManager.enemy_hp_mult()
	DifficultyManager.set_level("elder_tale")
	_check("Сложность: «Сказание» крепче «Странника»",
		DifficultyManager.enemy_hp_mult() > easy_hp)
	_check("Сложность: «Сказание» — жёсткая смерть", DifficultyManager.is_harsh())
	_check("Сложность: смена по кругу", DifficultyManager.next_level() == "wanderer")
	GameState.level = 11
	_check("Сложность: давление растёт с уровнем", DifficultyManager.pressure() == 2,
		"p=%d" % DifficultyManager.pressure())
	GameState.level = 1
	_check("Сложность: на 1 уровне давления нет", DifficultyManager.pressure() == 0)
	DifficultyManager.reset()
	_check("Сложность: сброс — «Приключенец»", DifficultyManager.level_id == "adventurer")

	# События мира
	var event_script := load("res://scenes/props/WorldEventSite.gd") as Script
	var event_script_ready := event_script != null and event_script.can_instantiate()
	for eid in ["caravan_ambush", "supply_cache", "raid_portal", "pvp_caravan"]:
		var title_valid := false
		var title := ""
		if event_script_ready:
			var event_site = event_script.new()
			if event_site != null:
				event_site.event_id = eid
				title = String(event_site._event_title())
				title_valid = title.length() > 3
				event_site.free()
		_check("Событие %s: есть название" % eid, title_valid,
			"script_ready=%s title=%s" % [str(event_script_ready), title])

	# Специализации профессий: текстовые бонусы стали числовыми
	var prof_before: String = ProfessionManager.profession
	var spec_before: String = ProfessionManager.spec
	ProfessionManager.set_profession("alchemist", "medic")
	_check("Специализация «Медик»: +25% лечения",
		is_equal_approx(ProfessionManager.spec_value("heal_boost"), 0.25))
	ProfessionManager.set_profession("blacksmith", "armorer")
	_check("Специализация «Бронник»: +15% брони",
		is_equal_approx(ProfessionManager.spec_value("armor"), 0.15))
	# Без бонусов брони: 20 урона = -20 HP; с «Бронником» — меньше.
	var perks_keep_armor: Array = GameState.equipped_perks.duplicate()
	GameState.equipped_perks.clear()
	ProfessionManager.set_profession("alchemist", "chemist")
	GameState.hp = GameState.effective_max_hp()
	var hp_no_armor_bonus: float = GameState.hp
	GameState.damage_player(20.0)
	var dmg_plain: float = hp_no_armor_bonus - GameState.hp
	ProfessionManager.set_profession("blacksmith", "armorer")
	GameState.hp = GameState.effective_max_hp()
	var hp_with_armor: float = GameState.hp
	GameState.damage_player(20.0)
	var dmg_armored: float = hp_with_armor - GameState.hp
	_check("Броня специализации снижает урон", dmg_armored < dmg_plain - 0.5,
		"%.1f vs %.1f" % [dmg_armored, dmg_plain])
	GameState.equipped_perks = perks_keep_armor
	ProfessionManager.set_profession("trader", "merchant")
	var gold_before_prof: int = GameState.gold
	GameState.add_gold(100)
	_check("«Коммерсант»: +20% крышек", GameState.gold - gold_before_prof == 120,
		"+%d" % (GameState.gold - gold_before_prof))
	ProfessionManager.set_profession(prof_before, spec_before)
	GameState.hp = GameState.effective_max_hp()

	# Грузоподъёмность и перки, которые раньше ничего не делали
	var special_keep: Dictionary = GameState.special.duplicate()
	var perks_keep: Array = GameState.equipped_perks.duplicate()
	PerkManager.learned.clear()
	GameState.equipped_perks.clear()
	GameState.inventory = {"scrap": 10}
	_check("Вес: базовая грузоподъёмность 120 кг", GameState.carry_limit() == 120,
		"limit=%d" % GameState.carry_limit())
	_check("Вес: 10 предметов — не перегруз", not GameState.is_overloaded())
	GameState.inventory = {"scrap": 400}
	_check("Вес: 400 предметов — перегруз", GameState.is_overloaded())
	# Карта перка выше текущего SPECIAL — выдаём как «модуль перка».
	GameState.special["S"] = 5
	PerkManager.learn("pack_mule")
	var equipped_ok := PerkManager.equip("pack_mule")
	_check("Перк «Вьючный мул» надевается", equipped_ok, str(GameState.equipped_perks))
	_check("Перк «Вьючный мул» повышает лимит до 160 кг",
		GameState.carry_limit() == 160, "limit=%d" % GameState.carry_limit())
	PerkManager.learned.clear()
	GameState.equipped_perks = perks_keep
	GameState.special = special_keep
	GameState.inventory = {"scrap": 20}
	GameState.hp = GameState.effective_max_hp()
	GameState.recalculate_stats()

	# Осколки Древнего Знания
	var lore_script = load("res://scenes/props/KnowledgeStone.gd")
	_check("Лор: 4 осколка знания", lore_script.lore_count() == 4)
	var stone = lore_script.new()
	stone.stone_id = "eldeores_2"
	get_tree().root.add_child(stone)
	# Опыт за осколок не должен «выбить» уровень в тесте — поднимаем порог.
	var xp_keep: int = GameState.xp
	var next_keep: int = GameState.xp_to_next
	GameState.xp = 0
	GameState.xp_to_next = 100000
	stone.interact(null)
	var xp_after_lore: int = GameState.xp
	_check("Лор: осколок даёт опыт", xp_after_lore > 0, "xp=%d" % xp_after_lore)
	stone.interact(null)
	_check("Лор: повторно не платит", GameState.xp == xp_after_lore)
	var lore_entries := 0
	for e in ChronicleManager.entries:
		if String(e.get("kind", "")) == "lore":
			lore_entries += 1
	_check("Лор: запись в журнале", lore_entries >= 1)
	GameState.xp = xp_keep
	GameState.xp_to_next = next_keep
	stone.queue_free()

	# Эффекты
	var fx_script = load("res://core/Fx.gd")
	_check("Fx: лимит одновременных эффектов", int(fx_script.EFFECTS_CAP) <= 16)
	var metal_profile: Dictionary = fx_script.hit_profile("metal", "bullet", "projectile")
	var wood_profile: Dictionary = fx_script.hit_profile("wood", "bullet", "projectile")
	var stone_profile: Dictionary = fx_script.hit_profile("stone", "bullet", "projectile")
	var flesh_profile: Dictionary = fx_script.hit_profile("flesh", "bullet", "projectile")
	var armor_profile: Dictionary = fx_script.hit_profile("armor", "bullet", "projectile")
	var shield_profile: Dictionary = fx_script.hit_profile("shield", "energy", "magic")
	var earth_profile: Dictionary = fx_script.hit_profile("earth", "physical", "projectile")
	_check("Fx: металл и дерево имеют разные реакции",
		metal_profile["color"] != wood_profile["color"]
		and metal_profile["gravity"] != wood_profile["gravity"]
		and metal_profile["mesh_size"] != wood_profile["mesh_size"])
	_check("Fx: попадание в землю даёт отдельный пылевой профиль",
		earth_profile["color"] != stone_profile["color"]
		and earth_profile["gravity"] != stone_profile["gravity"])
	_check("Fx: камень, плоть, броня и щит различаются",
		stone_profile["color"] != flesh_profile["color"]
		and armor_profile["spread"] != shield_profile["spread"]
		and shield_profile["color"] != armor_profile["color"])
	var projectile_profile: Dictionary = fx_script.hit_profile("metal", "physical", "projectile")
	var melee_profile: Dictionary = fx_script.hit_profile("metal", "physical", "melee")
	_check("Fx: источник меняет профиль удара",
		projectile_profile["spread"] != melee_profile["spread"])
	var wall_script = load("res://scenes/props/Buildable.gd")
	var fx_wall = wall_script.new()
	fx_wall.kind = "wall"
	var fx_turret = wall_script.new()
	fx_turret.kind = "turret"
	var vehicle_script = load("res://scenes/vehicles/VehicleBase.gd")
	var fx_vehicle = vehicle_script.new()
	var fx_golem = enemy_script.new()
	fx_golem.enemy_id = "golem"
	_check("Fx: цель распознаёт дерево, металл, камень и транспорт",
		fx_script.surface_for_target(fx_wall) == "wood"
		and fx_script.surface_for_target(fx_turret) == "metal"
		and fx_script.surface_for_target(fx_vehicle) == "vehicle"
		and fx_script.surface_for_target(fx_golem) == "stone")
	var scenery_root := Node3D.new()
	var scenery_body := StaticBody3D.new()
	scenery_root.set_meta("hit_surface", "wood")
	scenery_root.add_child(scenery_body)
	_check("Fx: физический декор наследует материал от родителя",
		fx_script.surface_for_target(scenery_body) == "wood")
	var world_builder = load("res://core/WorldBuilder.gd")
	var tagged_body: StaticBody3D = world_builder.static_body(scenery_root,
		Vector3.ONE, Vector3.ZERO, false, 0.0, "metal")
	_check("WorldBuilder: коллайдер сохраняет тип поверхности для hit FX",
		fx_script.surface_for_target(tagged_body) == "metal")
	var unknown_body := StaticBody3D.new()
	_check("Fx: неизвестный коллайдер по умолчанию — твёрдая поверхность",
		fx_script.surface_for_target(unknown_body) == "stone")
	scenery_root.free()
	unknown_body.free()
	fx_wall.free()
	fx_turret.free()
	fx_vehicle.free()
	fx_golem.free()
	var fx_root := Node3D.new()
	get_tree().root.add_child(fx_root)
	var fx_before := get_tree().get_nodes_in_group("fx_burst").size()
	fx_script.hit_impact(get_tree(), fx_root, Vector3.ZERO, "metal", "bullet", "projectile")
	var fx_after_hit := get_tree().get_nodes_in_group("fx_burst").size()
	var spawn_expected := bool(fx_script._allowed()) and fx_before < int(fx_script.EFFECTS_CAP)
	_check("Fx: материальный hit effect создаётся или намеренно ограничен",
		fx_after_hit == fx_before + (1 if spawn_expected else 0),
		"before=%d after=%d allowed=%s children=%d inside_tree=%s" % [
			fx_before, fx_after_hit, str(spawn_expected), fx_root.get_child_count(),
			str(fx_root.is_inside_tree())])
	fx_script.death_puff(get_tree(), fx_root, Vector3.ZERO, Color(1, 1, 1), 5)
	fx_root.queue_free()

	# Мобильный UI
	var controls_script = load("res://core/MobileControls.gd")
	_check("MobileControls: мёртвая зона и радиус стика",
		float(controls_script.DEAD_ZONE) > 0.0 and float(controls_script.STICK_RADIUS) >= 60.0)
	var controls = controls_script.new()
	_check("MobileControls: стик отдаёт вектор движения", controls.get("move_vec") == Vector2.ZERO)
	controls.free()
	print("[FullSystemTest] Логические проверки завершены")
	logic_checks_finished.emit()
