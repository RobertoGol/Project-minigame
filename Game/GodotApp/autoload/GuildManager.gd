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

var guild_name: String = "Акиба"
var level: int = 1
var xp: int = 0
var buildings: Array = ["guild_hall"]
var members: Array = []
var gold: int = 0

func _ready() -> void:
	guild_name = GameState.guild_name
	level = clampi(GameState.guild_level, 1, MAX_LEVEL)
	_sync_members()

# ---------------------------------------------------------------- опыт/уровень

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

func has_member(member_id: String) -> bool:
	return members.has(member_id)

func can_build(id: String) -> bool:
	if not BUILDINGS.has(id) or has_building(id):
		return false
	return GameState.has_items(BUILDINGS[id]["cost"])

func build(id: String) -> bool:
	if not can_build(id):
		GameState.log_msg("Не хватает материалов на «%s»." % String(BUILDINGS.get(id, {}).get("name", id)))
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
	}

func from_dict(data: Dictionary) -> void:
	guild_name = String(data.get("name", guild_name))
	level = clampi(int(float(data.get("level", 1))), 1, MAX_LEVEL)
	xp = int(float(data.get("xp", 0)))
	gold = int(float(data.get("gold", 0)))
	var b = data.get("buildings", [])
	if b is Array:
		buildings.clear()
		for id in b:
			if BUILDINGS.has(String(id)) and not buildings.has(String(id)):
				buildings.append(String(id))
	GameState.guild_name = guild_name
	GameState.guild_level = level
	_sync_members()
	guild_changed.emit()

func reset() -> void:
	guild_name = "Акиба"
	level = 1
	xp = 0
	buildings = ["guild_hall"]
	gold = 0
	_sync_members()
	guild_changed.emit()

func summary_line() -> String:
	return "«%s» · ур. %d · %d/%d · участников %d/%d" % [
		guild_name, level, xp, xp_to_next(), members.size(), population_slots()]
