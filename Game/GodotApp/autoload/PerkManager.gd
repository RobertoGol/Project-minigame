extends Node

const REG := preload("res://core/Registry.gd")

## Перки (Fallout 76): 20 карт в 5 ветках — каждый уровень SPECIAL в ветке
## открывает ячейку. Одеть можно не больше 3 карт, по одной на букву.
##
## Эффекты дешёвые: перки возвращают готовые множители, которые читают
## Player/GameState. Никаких подписок и циклов в _process.

signal perks_changed
signal perk_equipped(perk_id: String)

const MAX_SLOTS := 3

## Карты, открытые «модулями перка» — доступны даже при недоборе SPECIAL.
var learned: Array = []

const PERKS := {
	# --- Сила (S)
	"brute": {
		"name": "Медвежья сила", "special": "S", "level": 2,
		"desc": "+12% урона в ближнем бою и оружием.",
		"effect": "damage", "value": 0.12,
	},
	"pack_mule": {
		"name": "Вьючный мул", "special": "S", "level": 3,
		"desc": "+40 кг грузоподъёмности (больше хлама за вылазку).",
		"effect": "carry", "value": 40.0,
	},
	"strong_back": {
		"name": "Крепкая спина", "special": "S", "level": 5,
		"desc": "Постройки C.A.M.P. прочнее на 35%.",
		"effect": "build_hp", "value": 0.35,
	},
	"brawler": {
		"name": "Кулачный бой", "special": "S", "level": 6,
		"desc": "+25% урона без патронов.",
		"effect": "melee", "value": 0.25,
	},
	# --- Восприятие (P)
	"concentrated_fire": {
		"name": "Сосредоточенный огонь", "special": "P", "level": 2,
		"desc": "+12% шанса V.A.T.S.",
		"effect": "vats", "value": 12.0,
	},
	"awareness": {
		"name": "Осознанность", "special": "P", "level": 3,
		"desc": "+20% дальности обнаружения врагов.",
		"effect": "detect", "value": 0.20,
	},
	"scrounger": {
		"name": "Старатель", "special": "P", "level": 4,
		"desc": "+1 патрон в каждом обысканном ящике.",
		"effect": "ammo_loot", "value": 1.0,
	},
	"green_thumb": {
		"name": "Зелёный палец", "special": "P", "level": 6,
		"desc": "Очиститель воды работает вдвое быстрее.",
		"effect": "purifier", "value": 2.0,
	},
	# --- Выносливость (E)
	"lead_belly": {
		"name": "Свинцовый живот", "special": "E", "level": 2,
		"desc": "-20% получаемой радиации.",
		"effect": "rad_resist", "value": 0.20,
	},
	"lifegiver": {
		"name": "Даритель жизни", "special": "E", "level": 3,
		"desc": "+25 к максимуму HP.",
		"effect": "max_hp", "value": 25.0,
	},
	"rejuvenated": {
		"name": "Восстановление", "special": "E", "level": 4,
		"desc": "Отдых у костра восстанавливает на 50% больше.",
		"effect": "rest", "value": 0.5,
	},
	"ironclad": {
		"name": "Броня-утюг", "special": "E", "level": 6,
		"desc": "-15% входящего урона.",
		"effect": "armor", "value": 0.15,
	},
	# --- Харизма (C)
	"lone_wanderer": {
		"name": "Одинокий странник", "special": "C", "level": 2,
		"desc": "+30% урона, когда напарник без сознания.",
		"effect": "lone", "value": 0.30,
	},
	"hard_bargain": {
		"name": "Твёрдый торг", "special": "C", "level": 3,
		"desc": "Скидка 20% у торговца и +10% к продаже.",
		"effect": "trade", "value": 0.20,
	},
	"team_medic": {
		"name": "Медик отряда", "special": "C", "level": 4,
		"desc": "Напарник восстанавливается быстрее и на 40% сильнее.",
		"effect": "companion", "value": 0.40,
	},
	"field_surgeon": {
		"name": "Полевой хирург", "special": "C", "level": 6,
		"desc": "Стимпаки лечат на 50% сильнее.",
		"effect": "stimpak", "value": 0.50,
	},
	# --- Интеллект (I)
	"scrapper": {
		"name": "Разборщик", "special": "I", "level": 2,
		"desc": "+1 хлам в каждом обысканном ящике.",
		"effect": "scrap_loot", "value": 1.0,
	},
	"armorer": {
		"name": "Оружейник", "special": "I", "level": 3,
		"desc": "Крафт и улучшения дешевле на 15%.",
		"effect": "craft_cost", "value": 0.15,
	},
	"hacker": {
		"name": "Взломщик", "special": "I", "level": 4,
		"desc": "+25% электроники из лута и аномалий.",
		"effect": "circuits", "value": 0.25,
	},
	"science": {
		"name": "Наука", "special": "I", "level": 6,
		"desc": "+10% опыта за всё.",
		"effect": "xp", "value": 0.10,
	},
}

## Карты, открытые «модулями перка» — доступны даже при недоборе SPECIAL.
const BRANCHES := {
	"S": "СИЛА", "P": "ВОСПРИЯТИЕ", "E": "ВЫНОСЛИВОСТЬ",
	"C": "ХАРИЗМА", "I": "ИНТЕЛЛЕКТ",
}

func _ready() -> void:
	# Чистим сохранение от неизвестных/лишних карт.
	var clean: Array = []
	for id in GameState.equipped_perks:
		if PERKS.has(String(id)) and _slot_free_for(String(id), clean):
			clean.append(String(id))
	GameState.equipped_perks = clean

## Сколько ячеек открыто в ветке: 1 + уровень SPECIAL / 2 (как в F76 — порог).
func branch_slots(branch: String) -> int:
	var sp := int(GameState.special.get(branch, 1))
	return clampi(1 + int(float(sp - 1) / 2.0), 1, 3)

func total_slots() -> int:
	return MAX_SLOTS

func is_available(perk_id: String) -> bool:
	var data: Dictionary = PERKS.get(perk_id, {})
	if data.is_empty():
		return false
	if learned.has(perk_id):
		return true
	return int(GameState.special.get(String(data["special"]), 1)) >= int(data["level"])

## Модуль перка: открывает карту вне зависимости от уровня SPECIAL.
func learn(perk_id: String) -> bool:
	if not PERKS.has(perk_id) or learned.has(perk_id):
		return false
	learned.append(perk_id)
	perks_changed.emit()
	return true

func is_equipped(perk_id: String) -> bool:
	return GameState.equipped_perks.has(perk_id)

func _slot_free_for(perk_id: String, list: Array) -> bool:
	var data: Dictionary = PERKS.get(perk_id, {})
	if data.is_empty():
		return false
	if list.size() >= MAX_SLOTS:
		return false
	var branch := String(data["special"])
	var used := 0
	for id in list:
		if String(PERKS.get(String(id), {}).get("special", "")) == branch:
			used += 1
	return used < branch_slots(branch)

func can_equip(perk_id: String) -> bool:
	if is_equipped(perk_id) or not is_available(perk_id):
		return false
	return _slot_free_for(perk_id, GameState.equipped_perks)

func equip(perk_id: String) -> bool:
	if not can_equip(perk_id):
		return false
	GameState.equipped_perks.append(perk_id)
	_on_changed()
	GameState.log_msg("Перк «%s» надет." % String(PERKS[perk_id]["name"]))
	perk_equipped.emit(perk_id)
	return true

func unequip(perk_id: String) -> bool:
	if not is_equipped(perk_id):
		return false
	GameState.equipped_perks.erase(perk_id)
	_on_changed()
	return true

func toggle(perk_id: String) -> bool:
	return unequip(perk_id) if is_equipped(perk_id) else equip(perk_id)

func _on_changed() -> void:
	GameState.recalculate_stats()
	perks_changed.emit()
	GameState.emit_signal("stats_updated")

# ---------------------------------------------------------------- эффекты

## Суммарное значение всех надетых перков с данным эффектом.
func bonus(effect: String) -> float:
	var total := 0.0
	for id in GameState.equipped_perks:
		var data: Dictionary = PERKS.get(String(id), {})
		if String(data.get("effect", "")) == effect:
			total += float(data["value"])
	return total

func has(effect: String) -> bool:
	return bonus(effect) > 0.0

func damage_mult(has_ammo: bool) -> float:
	var mult := 1.0 + bonus("damage")
	if not has_ammo:
		mult += bonus("melee")
	var tree := Engine.get_main_loop() as SceneTree
	var companion := REG.node(tree, "companion") if tree else null
	if companion and bool(companion.get("down")):
		mult += bonus("lone")
	return mult

func vats_bonus() -> int:
	return int(bonus("vats"))

func armor_mult() -> float:
	return clampf(1.0 - bonus("armor"), 0.5, 1.0)

func rad_mult() -> float:
	return clampf(1.0 - bonus("rad_resist"), 0.1, 1.0)

# ---------------------------------------------------------------- сохранение

func to_dict() -> Dictionary:
	return {"equipped": GameState.equipped_perks.duplicate(), "learned": learned.duplicate()}

func from_dict(data: Dictionary) -> void:
	var list = data.get("equipped", [])
	if not (list is Array):
		return
	var clean: Array = []
	for id in list:
		if PERKS.has(String(id)) and _slot_free_for(String(id), clean):
			clean.append(String(id))
	GameState.equipped_perks = clean
	var learned_in = data.get("learned", [])
	learned.clear()
	if learned_in is Array:
		for id in learned_in:
			if PERKS.has(String(id)):
				learned.append(String(id))
	GameState.recalculate_stats()
	perks_changed.emit()

func reset() -> void:
	learned.clear()
	GameState.equipped_perks.clear()
	GameState.recalculate_stats()
	perks_changed.emit()

# ---------------------------------------------------------------- UI-хелперы

func perks_by_branch(branch: String) -> Array:
	var out: Array = []
	for id in PERKS.keys():
		if String(PERKS[id]["special"]) == branch:
			out.append(String(id))
	return out

func equipped_names() -> Array[String]:
	var out: Array[String] = []
	for id in GameState.equipped_perks:
		out.append(String(PERKS.get(String(id), {}).get("name", id)))
	return out

func summary_line() -> String:
	if GameState.equipped_perks.is_empty():
		return "Перки не надеты — откройте экран НАВЫКИ."
	return "Перки: " + ", ".join(PackedStringArray(equipped_names()))
