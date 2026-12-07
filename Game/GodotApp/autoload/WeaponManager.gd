extends Node

## Оружие (Log Horizon: у каждого класса своё). До этого был только
## безликий «weapon_lvl» — теперь 6 типов с реальными характеристиками,
## масштабированием от уровня кузнеца и переключением в бою.
##
## Экономия: пересчёт одного оружия — арифметика на словаре, кэш урона
## инвалидируется при смене оружия/уровня.

signal weapon_changed(weapon_id: String)

const WEAPONS := {
	"kukri": {
		"name": "Кукры Акацуки", "class": "assassin", "icon": "нож",
		"dmg": 9.0, "rate": 0.34, "range": 2.6, "spread": 0.0,
		"desc": "Быстрые парные клинки, почти без перезарядки.",
		"cost": {"scrap": 12, "circuits": 2},
	},
	"longsword": {
		"name": "Длинный меч стража", "class": "guardian", "icon": "меч",
		"dmg": 16.0, "rate": 0.7, "range": 3.0, "spread": 0.0,
		"desc": "Тяжёлый удар, хорош против одиночной цели.",
		"cost": {"scrap": 18, "circuits": 3},
	},
	"bow": {
		"name": "Следопытский лук", "class": "ranger", "icon": "лук",
		"dmg": 13.0, "rate": 0.85, "range": 22.0, "spread": 0.0,
		"desc": "Дальний бой без патронов, но медленный.",
		"cost": {"scrap": 14, "food": 2},
	},
	"staff": {
		"name": "Посох писца", "class": "scribe", "icon": "посох",
		"dmg": 11.0, "rate": 0.6, "range": 12.0, "spread": 0.0,
		"desc": "Магический снаряд, расходует MP вместо патронов.",
		"cost": {"circuits": 6, "scrap": 8},
	},
	"rifle": {
		"name": "Карабин рейдера", "class": "soldier", "icon": "винтовка",
		"dmg": 20.0, "rate": 1.0, "range": 30.0, "spread": 0.02,
		"desc": "Самый сильный выстрел, но патроны кончаются.",
		"cost": {"scrap": 24, "circuits": 5},
	},
	"fists": {
		"name": "Кулаки", "class": "any", "icon": "кулак",
		"dmg": 7.0, "rate": 0.55, "range": 2.2, "spread": 0.0,
		"desc": "Всегда с собой. Урон растёт от силы.",
		"cost": {},
	},
}

var current: String = "fists"
var owned: Array = ["fists"]
var _cached_dmg: float = -1.0
var _cache_key: String = ""

func _ready() -> void:
	# Оружие по умолчанию — по классу персонажа.
	var class_weapon := weapon_for_class(GameState.main_class_id)
	if class_weapon != "" and owned.has(class_weapon):
		current = class_weapon

func weapon_for_class(class_id: String) -> String:
	for id in WEAPONS.keys():
		if String(WEAPONS[id]["class"]) == class_id:
			return String(id)
	return "fists"

func has_weapon(id: String) -> bool:
	return owned.has(id)

func equip(id: String) -> bool:
	if not WEAPONS.has(id) or not owned.has(id):
		GameState.log_msg("Этого оружия у вас нет — сделайте его на верстаке.")
		return false
	current = id
	_cached_dmg = -1.0
	GameState.log_msg("Оружие: %s." % String(WEAPONS[id]["name"]))
	AudioDirector.play("ui")
	weapon_changed.emit(id)
	return true

## Кузнец покупает оружие за материалы; цена растёт с уровнем.
func buy(id: String) -> bool:
	if not WEAPONS.has(id) or owned.has(id):
		return false
	var cost: Dictionary = WEAPONS[id]["cost"]
	if not GameState.has_items(cost):
		GameState.log_msg("Не хватает материалов на «%s»." % String(WEAPONS[id]["name"]))
		return false
	GameState.spend_items(cost)
	owned.append(id)
	GameState.log_msg("Изготовлено оружие: %s." % String(WEAPONS[id]["name"]))
	ChronicleManager.log_event("first_weapon", "Изготовлено оружие.")
	return equip(id)

## Урон текущего оружия с учётом уровня кузнеца и специализации.
func damage() -> float:
	var key := "%s|%d|%s" % [current, int(GameState.equipment.get("weapon_lvl", 1)),
		GameState.profession]
	if _cache_key == key and _cached_dmg >= 0.0:
		return _cached_dmg
	var data: Dictionary = WEAPONS.get(current, WEAPONS["fists"])
	var dmg := float(data["dmg"])
	dmg += float(GameState.equipment.get("weapon_lvl", 1) - 1) * 3.5
	if String(data["class"]) == GameState.main_class_id:
		dmg *= 1.2   # родное оружие класса
	_cached_dmg = dmg
	_cache_key = key
	return dmg

func attack_rate() -> float:
	return float(WEAPONS.get(current, WEAPONS["fists"])["rate"])

func range() -> float:
	return float(WEAPONS.get(current, WEAPONS["fists"])["range"])

## Расход ресурса: огнестрел ест патроны, посох — MP, остальное бесплатно.
func ammo_kind() -> String:
	match current:
		"rifle":
			return "ammo"
		"staff":
			return "mp"
	return ""

func can_fire() -> bool:
	match ammo_kind():
		"ammo":
			return int(GameState.inventory.get("ammo", 0)) > 0
		"mp":
			return GameState.mp >= 4.0
	return true

func spend_shot() -> void:
	match ammo_kind():
		"ammo":
			GameState.inventory["ammo"] = maxi(0, int(GameState.inventory.get("ammo", 0)) - 1)
		"mp":
			GameState.mp = maxf(0.0, GameState.mp - 4.0)

## Тип урона для системы слабостей врага.
func damage_type() -> String:
	match current:
		"staff":
			return "magic"
		"bow":
			return "arrow"
		"rifle":
			return "bullet"
		"longsword":
			return "heavy"
		"kukri":
			return "physical"
	return "physical"

func current_name() -> String:
	return String(WEAPONS.get(current, WEAPONS["fists"])["name"])

# ---------------------------------------------------------------- сохранение

func to_dict() -> Dictionary:
	return {"current": current, "owned": owned.duplicate()}

func from_dict(data: Dictionary) -> void:
	current = String(data.get("current", "fists"))
	var list = data.get("owned", ["fists"])
	owned = ["fists"]
	if list is Array:
		for id in list:
			if WEAPONS.has(String(id)) and not owned.has(String(id)):
				owned.append(String(id))
	if not owned.has(current):
		current = "fists"
	_cached_dmg = -1.0
	weapon_changed.emit(current)

func reset() -> void:
	current = "fists"
	owned = ["fists"]
	_cached_dmg = -1.0
	weapon_changed.emit(current)
