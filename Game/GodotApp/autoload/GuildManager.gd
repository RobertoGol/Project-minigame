extends Node

## Гильдия (Log Horizon): как в аниме/манге — это не просто название, а здание,
## участники и уровень, который открывает perks.
##
## Гилд-холл строится в лагере из материалов; уровень растёт от опыта гильдии,
## который капает за контракты, рейды и поручения. Каждый уровень даёт
## эффект: места в отряде, доход, скидки, силу Сверхнавыка.

signal guild_changed
signal guild_level_up(level: int)

const MAX_LEVEL := 8
## Опыт гильдии, нужный для следующего уровня (индекс = текущий уровень).
const LEVEL_XP := [0, 300, 800, 1600, 2800, 4400, 6500, 9200]

## Здания гильдии: id -> {name, desc, cost, effect}
const BUILDINGS := {
	"guild_hall": {
		"name": "Гилд-холл",
		"desc": "Сердце гильдии: сюда возвращаются после рейда.",
		"cost": {"scrap": 25, "circuits": 8},
		"effect": "+1 участник и сейв-точка",
	},
	"kitchen": {
		"name": "Кухня",
		"desc": "Готовит еду на весь отряд.",
		"cost": {"scrap": 14, "food": 4},
		"effect": "+15% восстановления голода и жажды",
	},
	"library": {
		"name": "Библиотека",
		"desc": "Древнее Знание: +10% опыта с каждого убийства.",
		"cost": {"scrap": 18, "circuits": 6},
		"effect": "+10% опыта",
	},
	"workshop": {
		"name": "Мастерская",
		"desc": "Кузнецы гильдии работают быстрее.",
		"cost": {"scrap": 20, "circuits": 5},
		"effect": "-10% цены крафта",
	},
	"infirmary": {
		"name": "Лазарет",
		"desc": "Лекари поднимают напарника дешевле.",
		"cost": {"scrap": 16, "circuits": 4, "stimpak": 2},
		"effect": "стимпак на напарника не тратится каждый 2-й раз",
	},
	"stable": {
		"name": "Стойла",
		"desc": "Транспорт быстрее и дальше.",
		"cost": {"scrap": 22, "circuits": 5},
		"effect": "+20% скорости транспорта",
	},
}

## Участники гильдии (Лог Горизонт: каждый со своей ролью).
const MEMBERS := [
	{"id": "nyanta", "name": "Нянта", "role": "Шеф-повар", "class": "Ассасин",
		"perk": "голод и жажда тратятся на 15% медленнее", "join_level": 1},
	{"id": "naotsugu", "name": "Наоцугу", "role": "Страж", "class": "Страж",
		"perk": "+10 к максимуму HP", "join_level": 2},
	{"id": "akatsuki", "name": "Акацуки", "role": "Разведчица", "class": "Ассасин",
		"perk": "обнаружение врагов на 4 м дальше", "join_level": 3},
	{"id": "minori", "name": "Минори", "role": "Хранительница", "class": "Друид",
		"perk": "+15% к лечению", "join_level": 4},
	{"id": "shiroe", "name": "Сироэ", "role": "Стратег", "class": "Зачарователь",
		"perk": "+10% опыта гильдии", "join_level": 5},
	{"id": "tetora", "name": "Тэтора", "role": "Гид", "class": "Жрец",
		"perk": "карта открывает ориентиры точнее", "join_level": 6},
]

## Оборона — редкое событие: между рейдами минимум DEFENSE_COOLDOWN секунд
## внутриигрового времени, и первый рейд доступен только по сюжету.
const DEFENSE_COOLDOWN := 1800.0   # 30 минут
const DEFENSE_UNLOCK_LEVEL := 2    # гильдия должна дорасти до 2 уровня
const SQUAD_ORDERS := ["follow", "hold", "passive"]

var squad_orders: Dictionary = {"scribe": "follow"}
var squad_vitals: Dictionary = {}
var guild_name: String = "Акиба"
var level: int = 1
var xp: int = 0
var buildings: Array = ["guild_hall"]
var members: Array = []
var gold: int = 0

## Время последнего рейда и признак «кампания пройдена до рейда».
var last_defense_time: float = -99999.0
var defense_unlocked: bool = false

func _ready() -> void:
	guild_name = GameState.guild_name
	level = clampi(GameState.guild_level, 1, MAX_LEVEL)
	_sync_members()

# ---------------------------------------------------------------- опыт/уровень

## Рейд ещё закрыт? В начале игры оборона не запускается вообще:
## нужен 2-й уровень гильдии (или принудительная разблокировка сюжетом).
func defense_locked() -> bool:
	return not defense_unlocked and level < DEFENSE_UNLOCK_LEVEL

func defense_cooldown_left() -> float:
	if last_defense_time < 0.0:
		return 0.0
	var elapsed := Time.get_ticks_msec() / 1000.0 - last_defense_time
	return maxf(0.0, DEFENSE_COOLDOWN - elapsed)

func defense_ready() -> bool:
	return not defense_locked() and defense_cooldown_left() <= 0.0

## Вызывается контроллером рейда при успешном старте.
func mark_defense_started() -> void:
	last_defense_time = Time.get_ticks_msec() / 1000.0
	guild_changed.emit()

## Сюжетный триггер: после нужного контракта рейд открывается вручную.
func unlock_defense() -> void:
	if defense_unlocked:
		return
	defense_unlocked = true
	GameState.log_msg("Гильдия готова к обороне: рейд можно начать у гилд-холла.")
	guild_changed.emit()

func cooldown_text() -> String:
	if defense_locked():
		return "рейд откроется на %d уровне гильдии" % DEFENSE_UNLOCK_LEVEL
	var left := defense_cooldown_left()
	if left <= 0.0:
		return "рейд доступен"
	return "следующий рейд через %d:%02d" % [int(left) / 60, int(left) % 60]

func xp_to_next() -> int:
	if level >= MAX_LEVEL:
		return 0
	return int(LEVEL_XP[mini(level, LEVEL_XP.size() - 1)])

func add_xp(amount: int) -> void:
	if level >= MAX_LEVEL:
		return
	xp += amount
	var leveled := false
	while level < MAX_LEVEL and xp >= xp_to_next():
		xp -= xp_to_next()
		level += 1
		leveled = true
	if leveled:
		GameState.guild_level = level
		_sync_members()
		GameState.log_msg("ГИЛЬДИЯ «%s»: уровень %d! Участников: %d" % [
			guild_name, level, members.size()])
		AudioDirector.play("levelup")
		guild_level_up.emit(level)
	guild_changed.emit()

# ---------------------------------------------------------------- здания

func has_building(id: String) -> bool:
	return buildings.has(id)

func population_slots() -> int:
	return mini(6, 1 + level)

func _sync_members() -> void:
	members.clear()
	for m in MEMBERS:
		if int(m["join_level"]) <= level:
			members.append(String(m["id"]))

## Сумарный эффект конкретного вида, например "food_save".
func building_bonus(kind: String) -> float:
	match kind:
		"food_save":
			return 0.15 if has_building("kitchen") else 0.0
		"xp":
			return 0.10 if has_building("library") else 0.0
		"craft":
			return 0.10 if has_building("workshop") else 0.0
		"heal":
			return 0.15 if has_member("minori") else 0.0
		"hp":
			return 10.0 if has_member("naotsugu") else 0.0
		"detect":
			return 4.0 if has_member("akatsuki") else 0.0
		"vehicle":
			return 0.20 if has_building("stable") else 0.0
		"guild_xp":
			return 0.10 if has_member("shiroe") else 0.0
	return 0.0

## Роль участника в отряде: tank / healer / dd / support.
## Используется союзниками-со-партийцами (см. scenes/allies/Ally.gd).
func member_role(member_id: String) -> String:
	match member_id:
		"naotsugu":
			return "tank"
		"minori", "tetora":
			return "healer"
		"nyanta", "akatsuki":
			return "dd"
		"shiroe":
			return "support"
	return "dd"

## Союзники, которых гильдия выставляет в отряд: все, кроме напарника-писца.
func party_member_ids() -> Array[String]:
	var out: Array[String] = []
	for id in members:
		if String(id) == "shiroe":
			continue  # Сироэ командует с холма, а не бежит в бой
		out.append(String(id))
	return out

func _is_known_member(member_id: String) -> bool:
	for entry in MEMBERS:
		if String(entry["id"]) == member_id:
			return true
	return false

func _squad_order(member_id: String) -> String:
	return String(squad_orders.get(member_id, "follow"))

func _squad_vitals(member_id: String) -> Dictionary:
	var state = squad_vitals.get(member_id, {})
	return state.duplicate(true) if state is Dictionary else {}

func _record_squad_vitals(member_id: String, hp_ratio: float, is_down: bool) -> void:
	if member_id != "scribe" and not _is_known_member(member_id):
		return
	var down := is_down or hp_ratio <= 0.0
	squad_vitals[member_id] = {
		"hp_ratio": 0.0 if down else clampf(hp_ratio, 0.0, 1.0),
		"down": down,
	}

## Приказ действует сразу и остаётся сохранённым при переходе между сценами.
func set_squad_order(member_id: String, order: String) -> bool:
	if order not in SQUAD_ORDERS:
		return false
	if member_id != "scribe" and not _is_known_member(member_id):
		return false
	squad_orders[member_id] = order
	_apply_squad_orders()
	guild_changed.emit()
	return true

func _apply_squad_orders() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	for group_name in ["companion", "ally"]:
		for node in tree.get_nodes_in_group(group_name):
			if not is_instance_valid(node) or not node.has_method("set_command_mode"):
				continue
			var node_id := (
				String(node.get("squad_id")) if group_name == "companion"
				else String(node.get("ally_id")))
			node.call("set_command_mode", _squad_order(node_id))

func _apply_squad_vitals() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	for group_name in ["companion", "ally"]:
		for node in tree.get_nodes_in_group(group_name):
			if not is_instance_valid(node) or not node.has_method("restore_squad_vitals"):
				continue
			var node_id := (
				String(node.get("squad_id")) if group_name == "companion"
				else String(node.get("ally_id")))
			var vitals := _squad_vitals(node_id)
			if vitals.is_empty():
				vitals = {"hp_ratio": 1.0, "down": false}
			node.call("restore_squad_vitals", vitals)

func has_member(member_id: String) -> bool:
	return members.has(member_id)

func can_build(id: String) -> bool:
	if not BUILDINGS.has(id) or has_building(id):
		return false
	return GameState.has_items(BUILDINGS[id]["cost"])

func build(id: String) -> bool:
	if not can_build(id):
		var building_name := String(BUILDINGS.get(id, {}).get("name", id))
		GameState.log_msg("Не хватает материалов на «%s»." % building_name)
		return false
	GameState.spend_items(BUILDINGS[id]["cost"])
	buildings.append(id)
	GameState.log_msg("Построено здание гильдии: «%s» — %s" % [
		String(BUILDINGS[id]["name"]), String(BUILDINGS[id]["effect"])])
	AudioDirector.play("levelup")
	guild_changed.emit()
	return true

# ---------------------------------------------------------------- казна

func deposit(amount: int) -> bool:
	if amount <= 0 or GameState.gold < amount:
		return false
	GameState.add_gold(-amount)
	gold += amount
	guild_changed.emit()
	return true

func withdraw(amount: int) -> bool:
	if amount <= 0 or gold < amount:
		GameState.log_msg("В казне гильдии недостаточно крышек.")
		return false
	gold -= amount
	GameState.add_gold(amount)
	guild_changed.emit()
	return true

## Ежедневная «работа гильдии»: пассивный доход за здания и участников.
func daily_income() -> int:
	var base := 8 + level * 4
	if has_building("kitchen"):
		base += 6
	if has_building("workshop"):
		base += 6
	return base

func collect_income() -> int:
	var amount := daily_income()
	gold += amount
	GameState.log_msg("Гильдия заработала %d крышек (содержание построек и отряд)." % amount)
	guild_changed.emit()
	return amount

# ---------------------------------------------------------------- сохранение

func to_dict() -> Dictionary:
	return {
		"name": guild_name, "level": level, "xp": xp,
		"buildings": buildings.duplicate(), "gold": gold,
		"last_defense_time": last_defense_time,
		"defense_unlocked": defense_unlocked,
		"squad_orders": squad_orders.duplicate(),
		"squad_vitals": squad_vitals.duplicate(true),
	}

func from_dict(data: Dictionary) -> void:
	guild_name = String(data.get("name", guild_name))
	level = clampi(int(float(data.get("level", 1))), 1, MAX_LEVEL)
	xp = int(float(data.get("xp", 0)))
	gold = int(float(data.get("gold", 0)))
	last_defense_time = float(data.get("last_defense_time", -99999.0))
	defense_unlocked = bool(data.get("defense_unlocked", false))
	squad_orders = {"scribe": "follow"}
	var saved_orders = data.get("squad_orders", {})
	if saved_orders is Dictionary:
		for member_id in saved_orders.keys():
			var id := String(member_id)
			var order := String(saved_orders[member_id])
			if order in SQUAD_ORDERS and (id == "scribe" or _is_known_member(id)):
				squad_orders[id] = order
	squad_vitals.clear()
	var saved_vitals = data.get("squad_vitals", {})
	if saved_vitals is Dictionary:
		for member_id in saved_vitals.keys():
			var id := String(member_id)
			var state = saved_vitals[member_id]
			if (id != "scribe" and not _is_known_member(id)) or not (state is Dictionary):
				continue
			var hp_ratio := clampf(float(state.get("hp_ratio", 1.0)), 0.0, 1.0)
			var is_down := bool(state.get("down", false)) or hp_ratio <= 0.0
			squad_vitals[id] = {
				"hp_ratio": 0.0 if is_down else hp_ratio,
				"down": is_down,
			}
	var b = data.get("buildings", [])
	if b is Array:
		buildings.clear()
		for id in b:
			if BUILDINGS.has(String(id)) and not buildings.has(String(id)):
				buildings.append(String(id))
	GameState.guild_name = guild_name
	GameState.guild_level = level
	_sync_members()
	_apply_squad_orders()
	_apply_squad_vitals()
	guild_changed.emit()

func reset() -> void:
	guild_name = "Акиба"
	level = 1
	xp = 0
	buildings = ["guild_hall"]
	gold = 0
	last_defense_time = -99999.0
	defense_unlocked = false
	squad_orders = {"scribe": "follow"}
	squad_vitals.clear()
	_sync_members()
	_apply_squad_orders()
	_apply_squad_vitals()
	guild_changed.emit()

func summary_line() -> String:
	return "«%s» · ур. %d · %d/%d · участников %d/%d" % [
		guild_name, level, xp, xp_to_next(), members.size(), population_slots()]
