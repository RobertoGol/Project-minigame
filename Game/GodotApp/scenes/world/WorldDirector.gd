extends Node3D

## Директор локации: собирает мир, спавнит врагов/лут/верстак/транспорт,
## следит за циклом дня и ночи, погодой и обороной базы.
##
## Всё создаётся кодом, поэтому в репозитории нет тяжёлых .tscn и .glb —
## проект открывается и запускается сразу, а на телефоне стартует за секунды.

signal wave_started(index: int)
signal wave_cleared(index: int)
signal weather_changed(kind: String)

const WB := preload("res://core/WorldBuilder.gd")
const Scenery := preload("res://core/Scenery.gd")
const Locations := preload("res://core/Locations.gd")
const Landmarks := preload("res://core/Landmarks.gd")
const EnemyScript := preload("res://scenes/enemies/Enemy.gd")
const BossScript := preload("res://scenes/enemies/RaidBoss.gd")
const LootScript := preload("res://scenes/props/LootItem.gd")
const WorkbenchScript := preload("res://scenes/props/Workbench.gd")
const CampCoreScript := preload("res://scenes/props/CampCore.gd")
const RestSpotScript := preload("res://scenes/props/CampRestSpot.gd")
const VehicleScript := preload("res://scenes/vehicles/VehicleBase.gd")
const HeliScript := preload("res://scenes/vehicles/Heli.gd")
const BuilderScript := preload("res://scenes/props/CampBuilder.gd")
const AnomalyScript := preload("res://scenes/props/RadiationAnomaly.gd")
const CompanionScript := preload("res://scenes/player/Companion.gd")
const TraderScript := preload("res://scenes/props/Trader.gd")
const EventSiteScript := preload("res://scenes/props/WorldEventSite.gd")
const KnowledgeScript := preload("res://scenes/props/KnowledgeStone.gd")
const GuildHallScript := preload("res://scenes/props/GuildHall.gd")
const RaidScript := preload("res://scenes/ui/RaidController.gd")
const AllyScript := preload("res://scenes/allies/Ally.gd")
const QuestGiverScript := preload("res://scenes/props/QuestGiver.gd")

## профиль задаёт и геймплей (оборона/рейд), и облик локации.
##   camp   — лагерь у пруда (дом, торговцы, гильдия)
##   ruins  — руины с разливами лавы
##   gate   — площадь у гигантских врат в скале
##   overlook — обзорная площадка с аркой над ущельем
@export_enum("camp", "ruins", "gate", "overlook", "park", "road",
	"vault_start") var profile: String = "camp"
@export var enemy_count: int = 5
@export var spawn_boss: bool = false
@export var day_length_sec: float = 240.0

var rng := RandomNumberGenerator.new()
var sun: DirectionalLight3D
var world_env: WorldEnvironment
var day_time: float = 0.35

var _weather_timer: float = 45.0
var _weather: String = "clear"
var _waves_left: int = 0
var _wave_index: int = 0
var _core: Node3D
var _defense_active: bool = false
var _spawned: Array[Node] = []
var _time_accum: float = 0.0
var _wave_alive: int = 0
var builder: Node3D = null
var companion: Node3D = null

## LOD теней: дальние объекты не отбрасывают тени. Собираем список один раз
## при старте сцены, дальше — только смена флага раз в 0.5 с (дешёвые кэши).
var _shadow_casters: Array[Node3D] = []
var _lod_tick: float = 0.0
var _boundary_warning_timer: float = 0.0
const SHADOW_LOD_DISTANCE := 34.0
const WORLD_BOUNDARY := 58.0
const LOCATION_NAMES := {
	"camp": "Лагерь у Изумрудного озера",
	"ruins": "Руины Сухого дерева",
	"gate": "Врата Акибы",
	"overlook": "Смотровая арка",
	"park": "Старый парк",
	"road": "Развилка 76",
	"vault_start": "Убежище 76",
}
const LOCATION_LORE := {
	"camp": "Костёр гильдии — редкий островок безопасности в заражённом лесу.",
	"ruins": "Сухое дерево обуглилось после катастрофы; в подвалах ещё опасно.",
	"gate": "Древняя механика Врат Акибы отвечает на магию нового мира.",
	"overlook": "Отсюда видны пустошь и башни Акибы — будто два мира сшиты.",
	"park": "Ржавые аттракционы пережили бомбардировку; под ними ищут припасы.",
	"road": "На развилке встречаются караваны вольных торговцев и гильдий.",
	"vault_start": "Responders укрылись у выхода; аварийный сигнал ещё действует.",
}

func location_title() -> String:
	return String(LOCATION_NAMES.get(profile, "Неизвестная местность"))

func _enter_tree() -> void:
	# Director is the scene root: set the global policy before child Player._ready()
	# marks its collision layers, otherwise transitions from blocked areas can
	# leave the player out of the camp-placement query layer.
	WB.configure_build_blockers(supports_camp_building())

func _ready() -> void:
	SurvivalManager.set_rad_zone(false)
	add_to_group("camp_defense")
	_detect_player()
	rng.seed = 7601 if is_camp_like() else 7619
	_build_environment()
	WB.build_ground(self, 62.0, is_camp_like())
	WB.build_nature(self, rng, 34 if is_camp_like() else 22)
	# Подлесок: 420 пучков листвы в двух MultiMesh-слоях (2 draw call).
	WB.build_understory(self, rng, 52.0)
	if is_ruin_like():
		WB.build_ruins(self, rng, 5)
	elif profile != "vault_start":
		WB.build_camp(self, rng)
	# Декор: 400+ объектов (ящики, бочки, заборы, палатки, телеги, сучья,
	# щебень...). Мелочь уходит в MultiMesh-батчи, крупное — отдельными
	# узлами с общими материалами.
	var scenery := Scenery.populate(self, rng, profile, 44.0)
	# Локация как место: узнаваемый силуэт издалека + детали вблизи.
	match profile:
		"gate":
			Locations.build_gate_plaza(self, rng)
		"overlook":
			Locations.build_overlook(self, rng)
		"camp":
			# У лагеря уже есть пруд и снег — добавляем настил и рощу.
			Locations.build_autumn_grove(self, rng, Vector3(22.0, 0.0, 14.0), 11.0, 26)
		"ruins":
			Locations.build_autumn_grove(self, rng, Vector3(-26.0, 0.0, -14.0), 9.0, 18)
		"park":
			Locations.build_park_entrance(self, rng)
		"road":
			Locations.build_roadside_stop(self, rng)
		"vault_start":
			Locations.build_vault76_start(self, rng)
	# Вода, лава и снег: разные материалы в одном мире, а не только оттенки.
	if profile != "vault_start":
		if is_camp_like():
			Scenery.build_pond(self, Vector3(-24.0, 0.0, 19.0), 5.5)
			Scenery.build_snow_patch(self, Vector3(26.0, 0.0, -21.0), 7.0)
		else:
			Scenery.build_lava(self, Vector3(-21.0, 0.0, 17.0), 2.6)
			Scenery.build_lava(self, Vector3(19.0, 0.0, -23.0), 2.0)
			Scenery.build_snow_patch(self, Vector3(0.0, 0.0, -30.0), 8.0)
	print("[World] Декор: %d объектов, %d батчей" % [
		int(scenery.get_meta("object_count", 0)), int(scenery.get_meta("batches", 0))])
	_build_player_start()
	_spawn_interactables()
	_spawn_builder()
	_spawn_companion()
	_spawn_anomalies()
	_spawn_events()
	_spawn_guild_hall()
	_spawn_allies()
	_spawn_quest_givers()
	_spawn_knowledge_stones()
	var autosave_intro := profile == "vault_start" and QuestManager.begin_vault_intro()
	if spawn_boss:
		_spawn_boss()
	_set_day_time(day_time)
	GameState.discover_location(profile, location_title(), 45,
		String(LOCATION_LORE.get(profile, "")))
	QuestManager.register_location(profile)
	if autosave_intro:
		SaveManager.autosave()
	collect_shadow_casters.call_deferred()

## Геймплейные классы локаций: gate играет как руины, overlook — как лагерь.
func is_camp_like() -> bool:
	return profile == "camp" or profile == "overlook" or profile == "park" \
		or profile == "road" or profile == "vault_start"

func is_ruin_like() -> bool:
	return profile == "ruins" or profile == "gate"

func _build_environment() -> void:
	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnv"
	world_env.environment = WB.make_environment()
	add_child(world_env)
	sun = WB.make_sun(self)
	WB.make_stars(self)

func _build_player_start() -> void:
	if is_ruin_like():
		return
	var marker := Marker3D.new()
	marker.name = "Spawn"
	marker.position = Vector3(0, 0.2, -23.0) if profile == "vault_start" else Vector3(0, 0.2, 8.0)
	add_child(marker)

func _detect_player() -> void:
	var player := get_node_or_null("Player") as Node3D
	if player:
		player.add_to_group("player")
		if not is_camp_like():
			# В руинах игрок появляется у входа, а не в центре арены.
			player.global_position = Vector3(0, 0.6, 24)

func spawn_point() -> Vector3:
	if is_ruin_like():
		return Vector3(0, 0.3, 0)
	if profile == "vault_start":
		return Vector3(0, 0.3, -23.0)
	return Vector3(0, 0.3, 8.0)

func _spawn_interactables() -> void:
	# Верстак
	var bench := WorkbenchScript.new()
	bench.name = "Workbench"
	var bench_pos: Vector3
	if profile == "vault_start":
		bench_pos = Vector3(0.0, 0.0, 40.0)
	elif is_camp_like():
		bench_pos = Vector3(4.2, 0.0, 3.2)
	else:
		bench_pos = Vector3(2.5, 0.0, -2.0)
	bench.position = bench_pos
	add_child(bench)
	_stand_visual(bench, bench_pos, Color(0.30, 0.44, 0.58))

	# Костёр (безопасная зона отдыха)
	if is_camp_like():
		var rest := RestSpotScript.new()
		rest.name = "Campfire"
		rest.position = Vector3(-8.0, 0.0, -8.0) if profile == "vault_start" else Vector3(-4.0, 0.0, 2.0)
		var cs := CollisionShape3D.new()
		var shape := SphereShape3D.new()
		shape.radius = 1.6
		cs.shape = shape
		cs.position = Vector3(0, 0.6, 0)
		rest.add_child(cs)
		add_child(rest)

		if profile != "vault_start":
			# Ядро C.A.M.P.
			_core = CampCoreScript.new()
			_core.name = "CampCore"
			_core.position = Vector3(-6.5, 0.0, -5.5)
			# Оборона больше не висит на ядре: единственный вход — рейд гильдии.
			add_child(_core)

			# Транспорт
			var car := VehicleScript.new()
			car.name = "Караван"
			car.vehicle_name = "Караван"
			car.position = Vector3(-9.0, 0.2, 4.0)
			car.rotation.y = 1.2
			add_child(car)

			var trader := TraderScript.new()
			trader.name = "Trader"
			trader.position = Vector3(-8.2, 0.0, 6.4)
			trader.rotation.y = 0.5
			add_child(trader)

			var heli := HeliScript.new()
			heli.name = "Вертолёт"
			heli.position = Vector3(9.0, 0.2, -6.0)
			heli.rotation.y = -0.6
			add_child(heli)

	# Лут
	for i in (6 if is_camp_like() else 9):
		var loot := LootScript.new()
		loot.name = "Loot%d" % i
		var p := WB.random_point(rng, 7.0, 30.0)
		loot.position = p + Vector3(0, 0.35, 0)
		loot.scrap_amount = rng.randi_range(3, 7)
		loot.ammo_amount = rng.randi_range(4, 10)
		if i % 3 == 0:
			loot.bonus_item = "water" if i % 2 == 0 else "food"
			loot.bonus_amount = 1
		add_child(loot)
		_stand_visual(loot, p + Vector3(0, 0.35, 0), Color(0.55, 0.45, 0.25))

	# Враги: число зависит от сложности (0.8× на «Страннике» … 1.3× на «Сказании»).
	var spawn_count := maxi(2, int(round(float(enemy_count) * DifficultyManager.enemy_count_mult())))
	for i in spawn_count:
		var p := WB.random_point(rng, 12.0, 34.0)
		if is_camp_like():
			while p.length() < 16.0:
				p = WB.random_point(rng, 12.0, 34.0)
		if profile == "vault_start":
			var attempts := 0
			while p.distance_to(Vector3(0, 0, -23)) < 28.0 and attempts < 24:
				p = WB.random_point(rng, 24.0, 42.0)
				attempts += 1
			if p.distance_to(Vector3(0, 0, -23)) < 28.0:
				p = Vector3(32.0, 0.0, rng.randf_range(-30.0, -12.0))
		_spawn_enemy(p, _pick_enemy_type(i))

func supports_camp_building() -> bool:
	# Сохраняем прежнюю возможность строить в безопасных лагерных локациях;
	# обучающий выход из Убежища 76 и боевые руины остаются без C.A.M.P.
	return is_camp_like() and profile != "vault_start"

func _spawn_builder() -> void:
	if not supports_camp_building():
		return
	builder = BuilderScript.new()
	builder.name = "CampBuilder"
	add_child(builder)
	builder.bind_player(get_tree().get_first_node_in_group("player") as Node3D)
	builder.restore()

## Союзники-со-партийцы: гильдия выставляет в отряд всех, кроме Сироэ.
## В лагере — полный отряд, в руинах — только танк и лекарь (мобильная сцена
## не должна тянуть 5 NPC одновременно).
## NPC-квестодатели: в лагере трое, в руинах один (страж у входа).
func _spawn_quest_givers() -> void:
	var spots: Array = []
	if profile == "vault_start":
		spots = [["guard", Vector3(3.0, 0.0, -3.0)],
			["innkeeper", Vector3(7.0, 0.0, 39.0)],
			["blacksmith", Vector3(-8.0, 0.0, 39.0)]]
	elif is_camp_like():
		spots = [["innkeeper", Vector3(6.5, 0.0, 8.0)],
			["blacksmith", Vector3(-2.0, 0.0, -9.0)],
			["architect", Vector3(-16.0, 0.0, 6.0)]]
	else:
		spots = [["guard", Vector3(3.0, 0.0, 20.0)]]
	for entry in spots:
		var npc := QuestGiverScript.new()
		npc.name = "NPC_" + String(entry[0])
		npc.npc_id = String(entry[0])
		npc.position = entry[1]
		add_child(npc)

func _spawn_allies() -> void:
	var ids := GuildManager.party_member_ids()
	if not is_camp_like():
		var filtered: Array[String] = []
		for id in ids:
			var role := GuildManager.member_role(String(id))
			if role == "tank" or role == "healer":
				filtered.append(String(id))
		ids = filtered
	var idx := 0
	for id in ids:
		var ally := AllyScript.new()
		ally.name = "Ally_" + String(id)
		var ang := TAU * float(idx) / 5.0
		ally.position = Vector3(cos(ang) * 3.4, 0.4, sin(ang) * 3.4 + 2.0)
		ally.setup(String(id), GuildManager.member_role(String(id)))
		add_child(ally)
		idx += 1

func _spawn_guild_hall() -> void:
	if not is_camp_like() or profile == "vault_start":
		return
	var hall := GuildHallScript.new()
	hall.name = "GuildHall"
	hall.position = Vector3(-12.0, 0.0, -1.0)
	hall.rotation.y = 0.35
	add_child(hall)
	var raid := RaidScript.new()
	raid.name = "RaidController"
	add_child(raid)

func _spawn_events() -> void:
	if profile == "vault_start":
		# Учебная зона остаётся спокойной у выхода; событие ждёт игрока в поселении.
		_spawn_event("supply_cache", Vector3(14.0, 0.0, 38.0))
		return
	if is_camp_like():
		_spawn_event("caravan_ambush", Vector3(19.0, 0.0, -4.0))
	else:
		_spawn_event("caravan_ambush", Vector3(-14.0, 0.0, 14.0))
		_spawn_event("supply_cache", Vector3(12.0, 0.0, -16.0))
		# Руины — место рейдов: портал Древнего Знания и караван ПвП-гильдии.
		_spawn_event("raid_portal", Vector3(-22.0, 0.0, -12.0))
		_spawn_event("pvp_caravan", Vector3(24.0, 0.0, 18.0))

## Осколки Древнего Знания — лор и опыт за исследование мира.
## В лагере один осколок у таверны, в руинах — три у ориентиров.
func _spawn_knowledge_stones() -> void:
	var spots: Array = []
	if is_camp_like():
		spots = [["eldeores_3", Vector3(-8.0, 0.0, 6.0)]]
	else:
		spots = [["eldeores_1", Vector3(4.0, 0.0, 16.0)],
			["eldeores_2", Vector3(-18.0, 0.0, -6.0)],
			["eldeores_4", Vector3(14.0, 0.0, -18.0)]]
	for item in spots:
		var stone := KnowledgeScript.new()
		stone.name = "Knowledge_" + String(item[0])
		stone.stone_id = String(item[0])
		stone.position = item[1]
		add_child(stone)

func _spawn_event(id: String, pos: Vector3) -> void:
	var site := EventSiteScript.new()
	site.name = "Event_" + id
	site.event_id = id
	site.position = pos
	add_child(site)

func _spawn_companion() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	companion = CompanionScript.new()
	companion.name = "Companion"
	companion.position = player.global_position + Vector3(1.6, 0.4, 1.6) if player \
		else Vector3(2.0, 0.4, 9.5)
	add_child(companion)

func _spawn_anomalies() -> void:
	var zones: Array[Vector3] = []
	if profile == "vault_start":
		# Не заражаем выход и торговую площадку; аномалия — на окраине леса.
		zones = [Vector3(26.0, 0.0, 48.0)]
	elif is_camp_like():
		zones = [Vector3(-24.0, 0.0, -18.0)]
	else:
		zones = [Vector3(-16.0, 0.0, -6.0), Vector3(18.0, 0.0, 12.0), Vector3(-20.0, 0.0, 20.0)]
	for pos in zones:
		var anomaly := AnomalyScript.new()
		anomaly.name = "Anomaly_%d_%d" % [int(pos.x), int(pos.z)]
		anomaly.position = pos
		anomaly.radius = 5.0 if is_camp_like() else 6.0
		add_child(anomaly)

## Пул врагов расширен: в руинах появляются големы и «убийцы», в лагере —
## грифоны. Тип выбирается по индексу, чтобы состав волн был предсказуем.
func _pick_enemy_type(index: int) -> String:
	# Убежище: несколько простых целей для первых заданий, без элитных врагов.
	if profile == "vault_start":
		return "hound" if index % 4 == 3 else "scorched"
	# В лагере — полегче, в руинах — элитные: големы и «убийцы».
	if is_ruin_like():
		match index % 6:
			3:
				return "golem"
			4:
				return "assassin"
			5:
				return "supermutant"
			1:
				return "hound"
	elif index % 5 == 2:
		return "griffin"
	if index % 4 == 3:
		return "supermutant"
	if index % 3 == 1:
		return "hound"
	return "scorched"

func _spawn_enemy(pos: Vector3, type_id: String) -> Node3D:
	var enemy := EnemyScript.new()
	enemy.enemy_id = type_id
	enemy.position = pos + Vector3(0, 0.2, 0)
	add_child(enemy)
	_spawned.append(enemy)
	return enemy

func _spawn_boss() -> void:
	var boss := BossScript.new()
	boss.name = "RaidBoss"
	boss.position = Vector3(0, 0.2, -22.0)
	add_child(boss)
	GameState.log_msg("Рейдовый босс Альфа-Бегемот замечен в руинах!")

func _stand_visual(parent: Node3D, _pos: Vector3, color: Color) -> void:
	# Небольшой подиум под интерактивным объектом, чтобы его было видно на земле.
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.9
	cyl.bottom_radius = 0.9
	cyl.height = 0.06
	cyl.radial_segments = 12
	disc.mesh = cyl
	disc.position = Vector3(0, 0.03, 0)
	disc.material_override = WB.mat(color.darkened(0.35), 0.0, 0.9)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(disc)

# ---------------------------------------------------------------- границы мира

func _physics_process(delta: float) -> void:
	_boundary_warning_timer = maxf(0.0, _boundary_warning_timer - delta)
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if player and not bool(player.get("in_vehicle")):
		_confine_to_world(player)
	for group_name in ["enemies", "ally", "companion", "vehicle"]:
		for actor in get_tree().get_nodes_in_group(group_name):
			if is_instance_valid(actor) and actor is CharacterBody3D:
				_confine_to_world(actor as CharacterBody3D)

func _confine_to_world(body: CharacterBody3D) -> void:
	var pos := body.global_position
	var clipped_x := absf(pos.x) > WORLD_BOUNDARY
	var clipped_z := absf(pos.z) > WORLD_BOUNDARY
	var fell_below_world := pos.y < -12.0
	if not clipped_x and not clipped_z and not fell_below_world:
		return
	pos.x = clampf(pos.x, -WORLD_BOUNDARY, WORLD_BOUNDARY)
	pos.z = clampf(pos.z, -WORLD_BOUNDARY, WORLD_BOUNDARY)
	if fell_below_world:
		pos.y = 1.0
	body.global_position = pos
	if clipped_x:
		body.velocity.x = 0.0
	if clipped_z:
		body.velocity.z = 0.0
	if fell_below_world:
		body.velocity.y = 0.0
	if _boundary_warning_timer <= 0.0:
		_boundary_warning_timer = 3.0
		GameState.log_msg("Вы вернулись на поверхность у края разведанной местности.")

# ---------------------------------------------------------------- время/погода

func _process(delta: float) -> void:
	# LOD теней — 2 раза в секунду, вместе с ночным циклом.
	_lod_tick += delta
	if _lod_tick >= 0.5:
		_lod_tick = 0.0
		_update_shadow_lod()

	# Ночной цикл обновляем 4 раза в секунду — этого достаточно для плавного
	# света и не грузит мобильный CPU.
	_time_accum += delta
	day_time = fmod(day_time + delta / day_length_sec, 1.0)
	_weather_timer -= delta
	if _time_accum < 0.25:
		return
	_time_accum = 0.0
	_set_day_time(day_time)
	# Музыка следует за миром: ночь — тихая, бой — быстрая.
	_update_music()
	if _weather_timer <= 0.0:
		_weather_timer = rng.randf_range(45.0, 80.0)
		_roll_weather()

## Прячет тени у объектов дальше SHADOW_LOD_DISTANCE. На телефоне это
## освобождает значительную часть draw-calls shadow-pass при том же виде
## вблизи игрока.
func _update_shadow_lod() -> void:
	if _shadow_casters.is_empty():
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var origin := player.global_position
	for node in _shadow_casters:
		if not is_instance_valid(node):
			continue
		var far := node.global_position.distance_squared_to(origin) \
			> SHADOW_LOD_DISTANCE * SHADOW_LOD_DISTANCE
		var want := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if far \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if node.cast_shadow != want:
			node.cast_shadow = want

## Регистрирует меши-кандидаты на LOD теней (вызывается после сборки сцены).
func collect_shadow_casters() -> void:
	_shadow_casters.clear()
	_collect_recursive(self)
	print("[LOD] Объектов с тенями под контролем: %d" % _shadow_casters.size())

func _collect_recursive(node: Node) -> void:
	for child in node.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).cast_shadow \
				!= GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			_shadow_casters.append(child as Node3D)
		_collect_recursive(child)

func _update_music() -> void:
	var director_music := MusicDirector
	if director_music == null:
		return
	if _defense_active:
		director_music.set_mood("combat")
	elif is_night():
		director_music.set_mood("night")
	else:
		director_music.set_mood("road")

func _set_day_time(t: float) -> void:
	if sun == null:
		return
	# t=0 рассвет, 0.25 полдень, 0.5 закат, 0.75 глубокая ночь.
	var angle := t * TAU - PI * 0.5
	sun.rotation = Vector3(-0.9 + sin(angle) * 1.0, angle, 0.0)
	var daylight := clampf(sin(t * TAU) * 1.6 + 0.35, 0.06, 1.0)
	sun.light_energy = 1.25 * daylight
	# Закат/рассвет теплее (низкое солнце), ночь — холоднее и синее.
	var warm := clampf(1.0 - daylight, 0.0, 1.0)
	sun.light_color = Color(1.0, 0.94 - 0.30 * warm, 0.80 - 0.16 * warm).lerp(
		Color(0.55, 0.68, 1.0), clampf((0.28 - daylight) * 1.6, 0.0, 0.55))
	var env := world_env.environment
	if env:
		env.ambient_light_energy = 0.22 + 0.6 * daylight
		env.background_energy_multiplier = 0.35 + 0.8 * daylight
		match _weather:
			"radstorm":
				env.fog_density = 0.018
				env.fog_light_color = Color(0.48, 0.62, 0.43)
			"ash":
				env.fog_density = 0.014
				env.fog_light_color = Color(0.65, 0.53, 0.41)
			_:
				env.fog_density = 0.006
				env.fog_light_color = Color(0.56, 0.55, 0.47)
		# Небо перекрашивается вместе со светом: тёплый закат и синяя ночь
		# читаются даже без облаков и текстур — только цвета процедурного неба.
		var sky_mat := (env.sky.sky_material as ProceduralSkyMaterial) if env.sky else null
		var night: float = clampf((0.45 - daylight) * 2.0, 0.0, 1.0)
		if sky_mat != null:
			var dusk := clampf((daylight - 0.25) * 2.0, 0.0, 1.0) * (1.0 - night)
			var day_top := Color(0.22, 0.30, 0.36)
			var day_hor := Color(0.72, 0.66, 0.52)
			var dusk_top := Color(0.20, 0.16, 0.26)
			var dusk_hor := Color(0.86, 0.44, 0.26)
			var night_top := Color(0.035, 0.05, 0.10)
			var night_hor := Color(0.10, 0.13, 0.22)
			var top := day_top.lerp(dusk_top, dusk).lerp(night_top, night)
			var hor := day_hor.lerp(dusk_hor, dusk).lerp(night_hor, night)
			sky_mat.sky_top_color = top
			sky_mat.sky_horizon_color = hor
			sky_mat.ground_horizon_color = hor.darkened(0.35)
			sky_mat.ground_bottom_color = top.darkened(0.7)
			sky_mat.sky_energy_multiplier = 0.55 + 0.7 * daylight
		# Звёзды: только ночью и только если хватает кадров (не на шаге 2).
		for star_node in get_tree().get_nodes_in_group("stars"):
			star_node.visible = night > 0.55 and not (_stars_low_quality())

## На минимальном шаге качества звёзды не рисуем (лишний овердрай).
func _stars_low_quality() -> bool:
	var perf := get_node_or_null("/root/PerfDirector")
	return perf != null and int(perf.quality_step) >= 2

func is_night() -> bool:
	return day_time > 0.52 and day_time < 0.94

func weather_thresholds() -> Vector2:
	var clear_threshold := 0.62
	var storm_threshold := 0.86
	match profile:
		"camp", "overlook":
			clear_threshold = 0.72
			storm_threshold = 0.86
		"ruins":
			clear_threshold = 0.38
			storm_threshold = 0.78
		"gate":
			clear_threshold = 0.46
			storm_threshold = 0.82
		"road":
			clear_threshold = 0.48
			storm_threshold = 0.68
		"vault_start":
			clear_threshold = 0.82
			storm_threshold = 0.82 # обучающая зона не получает рад-бурю
	return Vector2(clear_threshold, storm_threshold)

func _roll_weather() -> void:
	var thresholds := weather_thresholds()
	var roll := rng.randf()
	if roll < thresholds.x:
		_weather = "clear"
	elif roll < thresholds.y:
		_weather = "radstorm"
	else:
		_weather = "ash"
	match _weather:
		"clear":
			GameState.log_msg("Погода: ясно. Радиационный фон в норме.")
			SurvivalManager.set_rad_zone(false)
		"radstorm":
			GameState.log_msg("Радиационная буря! Ищите укрытие или принимайте радавейн.")
			SurvivalManager.set_rad_zone(true, 0.9)
		"ash":
			GameState.log_msg("Пепельная дымка. Видимость снижена.")
			if profile == "vault_start":
				SurvivalManager.set_rad_zone(false)
			else:
				SurvivalManager.set_rad_zone(true, 0.3)
	emit_signal("weather_changed", _weather)

func weather() -> String:
	return _weather

# ---------------------------------------------------------------- оборона лагеря

## Совместимость с тестами: ручной запуск обороны (та же логика волн).
func start_defense(player: Node3D = null) -> void:
	if _defense_active:
		return
	_defense_active = true
	_waves_left = 3
	_wave_index = 0
	_next_wave(player)

func _next_wave(_player: Node3D) -> void:
	if _waves_left <= 0:
		_finish_defense()
		return
	_wave_index += 1
	_waves_left -= 1
	var count := maxi(1, int(round(float(2 + _wave_index) * DifficultyManager.enemy_count_mult())))
	for i in count:
		var ang := rng.randf() * TAU
		var pos := Vector3(cos(ang) * 24.0, 0.2, sin(ang) * 24.0)
		var enemy := _spawn_enemy(pos, "supermutant" if _wave_index >= 3 else "scorched")
		enemy.aggro = 30.0
		enemy.died.connect(_on_wave_enemy_died)
	_wave_alive += count
	wave_started.emit(_wave_index)
	GameState.log_msg("Волна %d/3: защитите ядро C.A.M.P.!" % _wave_index)

func _on_wave_enemy_died(_enemy: Node3D) -> void:
	if not _defense_active:
		return
	_wave_alive = maxi(0, _wave_alive - 1)
	if _wave_alive <= 0:
		wave_cleared.emit(_wave_index)
		await get_tree().create_timer(1.6).timeout
		if not is_inside_tree():
			return
		_next_wave(null)

func _finish_defense() -> void:
	_defense_active = false
	# Один рейд = один зачёт в контракт (не три), чтобы не фармилось.
	QuestManager.register_wave()
	if _core and _core.has_method("on_wave_cleared"):
		_core.on_wave_cleared()
	FactionManager.add_rep("vault76", 45)

func is_defense_active() -> bool:
	return _defense_active
