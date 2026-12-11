extends Node

## Глобальное состояние персонажа — единственный источник истины.
##
## Стиль Fallout 76:
##  * радиация снижает максимум HP (effective_max_hp);
##  * SPECIAL пересчитывает производные характеристики;
##  * меню/профиль/сохранения читают только отсюда.
##
## Мобильная оптимизация: никакого _process. Сигналы посылаются только
## когда данные реально изменились, чтобы HUD не перерисовывался каждый кадр.

signal stats_updated
signal quest_updated
signal message_logged(text: String)
signal player_hit
signal player_died
signal game_saved
signal game_loaded
signal stealth_changed(is_crouching: bool)
signal level_up(level: int)

const FX := preload("res://core/Fx.gd")

# ---------------------------------------------------------------- персонаж

var player_name: String = "Странник"
var main_class_id: String = "guardian"
var main_class: String = "Страж (Guardian)"
var sub_class: String = "Механик C.A.M.P."
var profession: String = "Оружейник"
var guild_name: String = "Одинокие странники"
var guild_level: int = 1
var gold: int = 120
var player_color: Color = Color(0.33, 0.45, 0.31)
var appearance: Dictionary = {}

var special: Dictionary = {"S": 5, "P": 5, "E": 5, "C": 5, "I": 5, "A": 5, "L": 5}

var max_hp: float = 100.0
var hp: float = 100.0
var max_mp: float = 80.0
var mp: float = 80.0
var max_ap: float = 100.0
var ap: float = 100.0

var hunger: float = 100.0
var thirst: float = 100.0
var rads: float = 0.0

var level: int = 1
var xp: int = 0
var xp_to_next: int = 100

# ---------------------------------------------------------------- мир

var is_crouching: bool = false
var active_vehicle: Node3D = null
var interact_target: Node3D = null

var inventory: Dictionary = {
	"scrap": 20,
	"circuits": 4,
	"water": 2,
	"food": 3,
	"stimpak": 3,
	"radaway": 2,
	"ammo": 40,
	"arrow": 30,
	"planks": 12,
	"fusion_core": 0,
	"artifact": 0,
}
var equipped_perks: Array = []
var equipment: Dictionary = {"weapon_lvl": 1, "armor_lvl": 1, "craft_level": 1}

# База на сетке: {"x": int, "z": int, "kind": String}
var camp_objects: Array = []
var camp_core_integrity: float = 100.0
var visited_locations: Array[String] = []

# ---------------------------------------------------------------- квесты

var quest_title: String = "Зачистить окрестности"
var enemies_total: int = 0
var enemies_defeated: int = 0
var quests: Array = []

# ---------------------------------------------------------------- знания

# Скрытая шкала знаний: всегда 100, изменять нельзя (канон Log Horizon:
# нельзя «потерять» память о мире). Геттер/сеттер — защита от багfix-попыток.
var knowledge: float = 100.0:
	get:
		return 100.0
	set(_value):
		pass

# ---------------------------------------------------------------- данные

const CLASS_DATA := {
	"guardian": {
		"name": "Страж (Guardian)", "role": "Танк / защитник", "sub": "Механик C.A.M.P.",
		"color": Color(0.42, 0.62, 0.90),
		"desc": "Держит удар, стягивает агро и защищает группу.",
		"skills": [
			{"name": "Удар Щитом", "cost": 10.0, "type": "damage", "power": 1.5, "range": 3.8,
				"desc": "Мощный удар вблизи."},
			{"name": "Якорный Клич", "cost": 15.0, "type": "taunt", "power": 0.0, "range": 15.0,
				"desc": "Все враги рядом переключают агро на вас."},
		],
	},
	"assassin": {
		"name": "Убийца (Assassin)", "role": "Урон / скрытность", "sub": "Ночной торговец",
		"color": Color(0.62, 0.30, 0.80),
		"desc": "Критические удары из тени и мгновенное устранение.",
		"skills": [
			{"name": "Удар в Спину", "cost": 12.0, "type": "damage", "power": 2.4, "range": 3.4,
				"desc": "Критический удар по ближайшей цели."},
			{"name": "Дымовая Завеса", "cost": 14.0, "type": "stealth", "power": 0.0, "range": 8.0,
				"desc": "Сбрасывает агро и включает скрытность."},
		],
	},
	"cleric": {
		"name": "Клирик (Cleric)", "role": "Лекарь / поддержка", "sub": "Алхимик",
		"color": Color(0.95, 0.85, 0.45),
		"desc": "Восстанавливает HP и усиливает союзников.",
		"skills": [
			{"name": "Исцеление", "cost": 15.0, "type": "heal", "power": 45.0, "range": 0.0,
				"desc": "Восстанавливает 45 HP."},
			{"name": "Благословение", "cost": 18.0, "type": "buff", "power": 30.0, "range": 0.0,
				"desc": "Восстанавливает AP и MP."},
		],
	},
	"sorcerer": {
		"name": "Чародей (Sorcerer)", "role": "Магический урон", "sub": "Писарь",
		"color": Color(0.30, 0.75, 0.95),
		"desc": "Атакует на расстоянии и накрывает врагов стихиями.",
		"skills": [
			{"name": "Огненный Шар", "cost": 18.0, "type": "damage", "power": 1.9, "range": 18.0,
				"desc": "Дальний магический удар."},
			{"name": "Ледяная Буря", "cost": 26.0, "type": "aoe", "power": 0.9, "range": 8.0,
				"desc": "Урон всем врагам в радиусе 8 м."},
		],
	},
	"bard": {
		"name": "Бард (Bard)", "role": "Поддержка / контроль", "sub": "Дипломат",
		"color": Color(0.95, 0.55, 0.75),
		"desc": "Вдохновляет группу и ослабляет противников.",
		"skills": [
			{"name": "Песнь Стойкости", "cost": 12.0, "type": "heal", "power": 30.0, "range": 0.0,
				"desc": "Восстанавливает 30 HP."},
			{"name": "Вдохновение", "cost": 16.0, "type": "buff", "power": 40.0, "range": 0.0,
				"desc": "Восстанавливает AP и MP."},
		],
	},
	"druid": {
		"name": "Друид (Druid)", "role": "Природа / лечение", "sub": "Травник",
		"color": Color(0.40, 0.80, 0.45),
		"desc": "Черпает силу земли: лечит и бьёт по области.",
		"skills": [
			{"name": "Регенерация", "cost": 14.0, "type": "heal", "power": 35.0, "range": 0.0,
				"desc": "Восстанавливает 35 HP."},
			{"name": "Корни Земли", "cost": 20.0, "type": "aoe", "power": 0.7, "range": 7.0,
				"desc": "Урон всем врагам вокруг."},
		],
	},
	"monk": {
		"name": "Монах (Monk)", "role": "Ближний бой", "sub": "Повар",
		"color": Color(0.90, 0.60, 0.35),
		"desc": "Серии быстрых ударов и концентрация ци.",
		"skills": [
			{"name": "Серия Ударов", "cost": 10.0, "type": "damage", "power": 1.6, "range": 3.4,
				"desc": "Быстрый удар по ближайшей цели."},
			{"name": "Ци-Удар", "cost": 18.0, "type": "damage", "power": 2.2, "range": 4.5,
				"desc": "Пробивающий удар."},
		],
	},
	"samurai": {
		"name": "Самурай (Samurai)", "role": "Ближний бой / АоЕ", "sub": "Кузнец",
		"color": Color(0.85, 0.35, 0.35),
		"desc": "Мгновенные удары катаной и широкие рассекающие атаки.",
		"skills": [
			{"name": "Иайдо", "cost": 12.0, "type": "damage", "power": 2.1, "range": 3.6,
				"desc": "Мгновенный рубящий удар."},
			{"name": "Стрела Духа", "cost": 22.0, "type": "aoe", "power": 1.0, "range": 7.0,
				"desc": "Волна по всем врагам рядом."},
		],
	},
	"summoner": {
		"name": "Призыватель (Summoner)", "role": "Призыв / магия", "sub": "Дрессировщик",
		"color": Color(0.55, 0.45, 0.95),
		"desc": "Духи наносят дальний урон и отвлекают врагов.",
		"skills": [
			{"name": "Дух-Клинок", "cost": 16.0, "type": "damage", "power": 1.8, "range": 16.0,
				"desc": "Духовный удар на расстоянии."},
			{"name": "Зов Духов", "cost": 24.0, "type": "buff", "power": 50.0, "range": 0.0,
				"desc": "Восстанавливает AP и MP."},
		],
	},
	"swashbuckler": {
		"name": "Фехтовальщик (Swashbuckler)", "role": "Weapon Attack / уклонение", "sub": "Дуэлянт",
		"color": Color(0.35, 0.82, 0.78),
		"desc": "Быстрые выпады и мобильность; мастер ближнего боя.",
		"skills": [
			{"name": "Выпад дуэлянта", "cost": 11.0, "type": "damage", "power": 1.8, "range": 4.0,
				"desc": "Быстрый выпад рапирой."},
			{"name": "Танец клинка", "cost": 17.0, "type": "aoe", "power": 0.8, "range": 5.0,
				"desc": "Короткая серия по ближайшим противникам."},
		],
	},
	"kannagi": {
		"name": "Каннаги (Kannagi)", "role": "Recovery / духовная поддержка", "sub": "Жрица святилища",
		"color": Color(0.88, 0.74, 0.48),
		"desc": "Защитные обряды и сила духов; канонический класс сервера Yamato.",
		"skills": [
			{"name": "Оберег духов", "cost": 12.0, "type": "buff", "power": 25.0, "range": 0.0,
				"desc": "Восстанавливает AP и MP."},
			{"name": "Свет святилища", "cost": 18.0, "type": "heal", "power": 38.0, "range": 0.0,
				"desc": "Лечит героя и изгоняет тьму."},
		],
	},
	"enchanter": {
		"name": "Зачарователь (Enchanter)", "role": "Magic Attack / поддержка", "sub": "Магический ремесленник",
		"color": Color(0.48, 0.70, 0.92),
		"desc": "Накладывает чары на оружие и контролирует поле боя.",
		"skills": [
			{"name": "Усиление оружия", "cost": 14.0, "type": "buff", "power": 35.0, "range": 0.0,
				"desc": "Усиливает атаку и восстанавливает ресурс."},
			{"name": "Магическая печать", "cost": 20.0, "type": "damage", "power": 1.7, "range": 15.0,
				"desc": "Дальний магический удар."},
		],
	},
	"alchemist": {
		"name": "Алхимик (Alchemist)", "role": "Крафт / АоЕ", "sub": "Механик C.A.M.P.",
		"color": Color(0.75, 0.85, 0.35),
		"desc": "Бомбы, зелья и поддержка группы.",
		"skills": [
			{"name": "Осколочная Бомба", "cost": 18.0, "type": "aoe", "power": 0.95, "range": 8.0,
				"desc": "Урон всем врагам в радиусе 8 м."},
			{"name": "Лечебный Эликсир", "cost": 14.0, "type": "heal", "power": 40.0, "range": 0.0,
				"desc": "Восстанавливает 40 HP."},
		],
	},
}

func _ready() -> void:
	recalculate_stats()
	hp = max_hp
	mp = max_mp
	ap = max_ap
	reset_quests()

# ---------------------------------------------------------------- классы

func get_class_data(class_id: String) -> Dictionary:
	return CLASS_DATA.get(class_id, CLASS_DATA["guardian"])

func get_skills() -> Array:
	return get_class_data(main_class_id)["skills"]

func get_skill(slot: int) -> Dictionary:
	var skills := get_skills()
	if slot >= 1 and slot <= skills.size():
		return skills[slot - 1]
	return {}

func set_character(nick: String, class_id: String, special_values: Dictionary,
		color: Color = Color(0.33, 0.45, 0.31), appearance_values: Dictionary = {}) -> void:
	player_name = nick.strip_edges() if nick.strip_edges() != "" else "Странник"
	main_class_id = class_id if CLASS_DATA.has(class_id) else "guardian"
	var data := get_class_data(main_class_id)
	main_class = String(data["name"])
	sub_class = String(data["sub"])
	player_color = color
	special = {"S": 5, "P": 5, "E": 5, "C": 5, "I": 5, "A": 5, "L": 5}
	for key in special.keys():
		if special_values.has(key):
			special[key] = clampi(int(special_values[key]), 1, 15)
	appearance = appearance_values.duplicate(true)
	reset_progress()
	emit_signal("stats_updated")
	emit_signal("quest_updated")

func reset_progress() -> void:
	level = 1
	xp = 0
	xp_to_next = 100
	recalculate_stats()
	hp = max_hp
	mp = max_mp
	ap = max_ap
	hunger = 100.0
	thirst = 100.0
	rads = 0.0
	is_crouching = false
	active_vehicle = null
	inventory = {"scrap": 20, "circuits": 4, "water": 2, "food": 3,
		"stimpak": 3, "radaway": 2, "ammo": 40, "arrow": 30, "planks": 12,
		"fusion_core": 0, "artifact": 0}
	equipment = {"weapon_lvl": 1, "armor_lvl": 1, "craft_level": 1}
	camp_objects.clear()
	camp_core_integrity = 100.0
	visited_locations.clear()
	reset_quests()
	# Новая игра начинается с чистого мета-прогресса.
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		var core := tree.get_first_node_in_group("camp_core")
		if core and core.has_method("restore_integrity"):
			core.restore_integrity()
		var builder := tree.get_first_node_in_group("camp_builder")
		if builder and builder.has_method("restore"):
			builder.restore()
		for name in ["FactionManager", "CodexManager", "QuestManager", "PerkManager",
				"StatsManager", "GuildManager", "ChronicleManager", "WeaponManager",
				"ProgressManager", "DifficultyManager"]:
			var node := tree.root.get_node_or_null(name)
			if node and node.has_method("reset"):
				node.reset()

func recalculate_stats() -> void:
	max_hp = 80.0 + float(special["E"]) * 10.0 + float(level - 1) * 5.0 \
		+ _perk_bonus("max_hp") + _guild_bonus("hp") + _progress_bonus("hp")
	max_ap = 70.0 + float(special["A"]) * 10.0 + float(level - 1) * 3.0 \
		+ _progress_bonus("ap")
	max_mp = 50.0 + float(special["I"]) * 10.0 + float(level - 1) * 3.0
	hp = minf(hp, max_hp)
	ap = minf(ap, max_ap)
	mp = minf(mp, max_mp)
	emit_signal("stats_updated")

func effective_max_hp() -> float:
	return maxf(10.0, max_hp - rads)

# ---------------------------------------------------------------- выживание

func set_crouch(state: bool) -> void:
	if is_crouching == state:
		return
	is_crouching = state
	emit_signal("stealth_changed", is_crouching)

func add_rads(amount: float) -> void:
	rads = clampf(rads + amount * _perk_rad_mult()
		* (1.0 - ProfessionManager.spec_value("rad_resist")), 0.0, max_hp - 10.0)
	if hp > effective_max_hp():
		hp = effective_max_hp()
	emit_signal("stats_updated")

func add_hunger(amount: float) -> void:
	hunger = clampf(hunger + amount, 0.0, 100.0)

func add_thirst(amount: float) -> void:
	thirst = clampf(thirst + amount, 0.0, 100.0)

func heal(amount: float) -> void:
	hp = minf(effective_max_hp(), hp + amount * (1.0 + _guild_bonus("heal")))
	emit_signal("stats_updated")

func damage_player(amount: float, damage_type: String = "", source_type: String = "") -> void:
	# Броня: перк + древо развития + кодекс «Убийцы» (+5% сопротивления).
	var armor := _perk_armor_mult()
	if CodexManager.has_bonus("armor_bonus"):
		armor *= 0.95
	armor *= 1.0 - ProfessionManager.spec_value("armor")
	hp = maxf(0.0, hp - amount * armor)
	emit_signal("stats_updated")
	emit_signal("player_hit")
	if hp <= 0.0:
		_on_death()
	# Periodic/environmental damage keeps the old API; combat callers supply a type.
	# Emit cosmetic particles only after lethal handling has completed.
	if not damage_type.is_empty():
		var player := get_tree().get_first_node_in_group("player") as Node3D
		if player != null:
			var surface := "armor" if int(equipment.get("armor_lvl", 1)) > 1 else "flesh"
			var parent := player.get_parent() as Node3D
			if parent != null:
				FX.hit_impact(get_tree(), parent, player.global_position + Vector3.UP * 0.95,
					surface, damage_type, source_type)

func _on_death() -> void:
	log_msg("Вы потеряли сознание... Возрождение у костра лагеря.")
	if DifficultyManager.is_harsh():
		var lost := int(inventory.get("scrap", 0)) >> 2
		inventory["scrap"] = int(inventory.get("scrap", 0)) - lost
		log_msg("Сказание Elder Tail: потеряно %d хлама." % lost)
	StatsManager.register_death()
	hp = maxf(25.0, effective_max_hp() * 0.25)
	rads = minf(rads, 20.0)
	hunger = maxf(hunger, 40.0)
	thirst = maxf(thirst, 40.0)
	emit_signal("player_died")
	emit_signal("stats_updated")

func use_stimpak() -> bool:
	if int(inventory.get("stimpak", 0)) <= 0:
		log_msg("Стимпаков нет. Ищите лут или крафтите на верстаке.")
		return false
	if hp >= effective_max_hp():
		log_msg("HP уже полны.")
		return false
	inventory["stimpak"] = int(inventory["stimpak"]) - 1
	var healed := 45.0 * (1.0 + _perk_bonus("stimpak"))
	heal(healed)
	log_msg("Стимпак: +%d HP." % int(healed))
	return true

func use_radaway() -> bool:
	if int(inventory.get("radaway", 0)) <= 0:
		log_msg("Радавейна нет.")
		return false
	if rads <= 0.0:
		log_msg("Радиация в норме.")
		return false
	inventory["radaway"] = int(inventory["radaway"]) - 1
	rads = maxf(0.0, rads - 40.0)
	if hp > effective_max_hp():
		hp = effective_max_hp()
	log_msg("Радавейн: -40 RAD.")
	emit_signal("stats_updated")
	return true

## Зелье маны с верстака: восстанавливает 30 MP, если оно есть в инвентаре.
func use_mana_potion() -> bool:
	if int(inventory.get("mana_potion", 0)) <= 0:
		log_msg("Зелья маны нет. Сварите на верстаке.")
		return false
	if mp >= max_mp:
		log_msg("MP уже полны.")
		return false
	inventory["mana_potion"] = int(inventory["mana_potion"]) - 1
	mp = minf(max_mp, mp + 30.0)
	log_msg("Зелье маны: +30 MP.")
	emit_signal("stats_updated")
	AudioDirector.play("ui")
	return true

func eat_food() -> bool:
	if int(inventory.get("food", 0)) <= 0:
		log_msg("Еды нет.")
		return false
	inventory["food"] = int(inventory["food"]) - 1
	add_hunger(35.0)
	log_msg("Приём пищи: +35 к сытости.")
	emit_signal("stats_updated")
	return true

func drink_water() -> bool:
	if int(inventory.get("water", 0)) <= 0:
		log_msg("Воды нет.")
		return false
	inventory["water"] = int(inventory["water"]) - 1
	add_thirst(40.0)
	add_rads(2.0)
	log_msg("Вода выпита: +40 к жажде, немного радиации.")
	return true

# ---------------------------------------------------------------- опыт

func add_gold(amount: int) -> void:
	# «Коммерсант» даёт +20% крышек с любых наград (не с продаж — там скидка).
	if amount > 0:
		amount = int(round(float(amount) * (1.0 + ProfessionManager.spec_value("gold_gain"))))
	gold += amount
	var tree := Engine.get_main_loop() as SceneTree
	var stats := tree.root.get_node_or_null("StatsManager") if tree and tree.root else null
	if stats and stats.has_method("register_caps"):
		stats.register_caps(amount)
	emit_signal("stats_updated")

func add_xp(amount: int) -> void:
	# Перк «Наука» даёт +10% опыта, ранг гильдии «Акиба» — ещё +10%.
	xp += int(round(float(amount) * (1.0 + _perk_bonus("xp") + _faction_bonus("xp_mult")
		+ _guild_bonus("xp") + _progress_bonus("xp"))))
	var leveled := false
	while xp >= xp_to_next:
		xp -= xp_to_next
		level += 1
		xp_to_next = int(float(xp_to_next) * 1.35)
		leveled = true
	if leveled:
		recalculate_stats()
		hp = effective_max_hp()
		mp = max_mp
		ap = max_ap
		log_msg("Новый уровень %d! Характеристики повышены." % level)
		emit_signal("level_up", level)
	emit_signal("stats_updated")

# ---------------------------------------------------------------- квесты

func reset_quests() -> void:
	quests = [
		{"title": quest_title, "desc": "Уничтожьте мутантов в окрестностях лагеря.", "done": false},
		{"title": "Собрать 30 хлама", "desc": "Разбирайте руины и контейнеры.", "done": false},
	]
	enemies_total = 0
	enemies_defeated = 0
	emit_signal("quest_updated")

func register_enemy_total(count: int) -> void:
	enemies_total = count
	enemies_defeated = 0
	if count > 0:
		log_msg("Задача: зачистить окрестности (%d противников)." % count)
	emit_signal("quest_updated")

func register_kill() -> void:
	enemies_defeated += 1
	add_xp(int(round(25.0 * DifficultyManager.reward_mult())))
	add_gold(12)
	if enemies_total > 0 and enemies_defeated == enemies_total:
		log_msg("Задача выполнена: окрестности зачищены!")
		add_xp(100)
		for q in quests:
			if String(q.get("title", "")) == quest_title:
				q["done"] = true
	emit_signal("quest_updated")

# ---------------------------------------------------------------- базовые API

## Одноразовое открытие локации: исследование региона сохраняется в сейве.
func discover_location(location_id: String, display_name: String, reward_xp: int = 45,
		lore_note: String = "") -> bool:
	var id := location_id.strip_edges()
	if id.is_empty() or visited_locations.has(id):
		return false
	visited_locations.append(id)
	var reward := maxi(0, reward_xp)
	var note := " " + lore_note.strip_edges() if not lore_note.strip_edges().is_empty() else ""
	log_msg("Открыта локация: %s.%s%s" % [display_name,
		" +%d опыта за исследование." % reward if reward > 0 else "", note])
	if reward > 0:
		add_xp(reward)
	ChronicleManager.log_event("discover_" + id,
		"Исследована локация: %s.%s" % [display_name, note])
	return true

func log_msg(text: String) -> void:
	print("[GAME] ", text)
	emit_signal("message_logged", text)

## Грузоподъёмность: базовые 120 кг плюс перк «Вьючный мул».
## Вес считается по количеству предметов (1 предмет = 1 кг) — просто и честно.
const BASE_CARRY := 120

func carry_limit() -> int:
	return BASE_CARRY + int(PerkManager.bonus("carry"))

func carry_load() -> int:
	var total := 0
	for id in inventory.keys():
		total += int(inventory[id])
	return total

func is_overloaded() -> bool:
	return carry_load() > carry_limit()

func add_item(id: String, amount: int = 1) -> void:
	inventory[id] = int(inventory.get(id, 0)) + amount
	emit_signal("stats_updated")

func take_item(id: String, amount: int = 1) -> bool:
	if int(inventory.get(id, 0)) < amount:
		return false
	inventory[id] = int(inventory[id]) - amount
	emit_signal("stats_updated")
	return true

func has_items(cost: Dictionary) -> bool:
	for id in cost.keys():
		if int(inventory.get(id, 0)) < int(cost[id]):
			return false
	return true

func spend_items(cost: Dictionary) -> bool:
	if not has_items(cost):
		return false
	for id in cost.keys():
		inventory[id] = int(inventory[id]) - int(cost[id])
	emit_signal("stats_updated")
	return true

# ---------------------------------------------------------------- сохранение

func character_data() -> Dictionary:
	return {
		"nickname": player_name,
		"class_id": main_class_id,
		"special": special.duplicate(),
		"color": [player_color.r, player_color.g, player_color.b],
		"appearance": _encode_colors(appearance),
		"profession": profession,
		"guild_name": guild_name,
		"guild_level": guild_level,
		"gold": gold,
		"level": level,
		"xp": xp,
		"xp_to_next": xp_to_next,
		"hp": hp, "mp": mp, "ap": ap,
		"hunger": hunger, "thirst": thirst, "rads": rads,
		"inventory": inventory.duplicate(),
		"equipment": equipment.duplicate(),
		"camp_objects": camp_objects.duplicate(true),
		"camp_core_integrity": camp_core_integrity,
		"visited_locations": visited_locations.duplicate(),
		"equipped_perks": equipped_perks.duplicate(),
		"meta": _meta_data(),
	}

func apply_character_data(data: Dictionary) -> void:
	player_name = String(data.get("nickname", player_name))
	main_class_id = String(data.get("class_id", main_class_id))
	var cdata := get_class_data(main_class_id)
	main_class = String(cdata["name"])
	sub_class = String(cdata["sub"])
	profession = String(data.get("profession", profession))
	guild_name = String(data.get("guild_name", guild_name))
	guild_level = int(float(data.get("guild_level", guild_level)))
	gold = int(float(data.get("gold", gold)))
	_apply_color(data.get("color", []))
	appearance = _decode_colors(data.get("appearance", {}))

	var sp = data.get("special", {})
	if typeof(sp) == TYPE_DICTIONARY:
		for key in special.keys():
			if sp.has(key):
				special[key] = clampi(int(float(sp[key])), 1, 15)

	level = maxi(1, int(float(data.get("level", level))))
	xp = int(float(data.get("xp", xp)))
	xp_to_next = maxi(50, int(float(data.get("xp_to_next", xp_to_next))))
	recalculate_stats()
	hp = clampf(float(data.get("hp", max_hp)), 1.0, effective_max_hp())
	mp = clampf(float(data.get("mp", max_mp)), 0.0, max_mp)
	ap = clampf(float(data.get("ap", max_ap)), 0.0, max_ap)
	hunger = clampf(float(data.get("hunger", hunger)), 0.0, 100.0)
	thirst = clampf(float(data.get("thirst", thirst)), 0.0, 100.0)
	rads = clampf(float(data.get("rads", rads)), 0.0, 100.0)

	var inv = data.get("inventory", {})
	if typeof(inv) == TYPE_DICTIONARY:
		for key in inventory.keys():
			if inv.has(key):
				inventory[key] = int(float(inv[key]))

	var eq = data.get("equipment", {})
	if typeof(eq) == TYPE_DICTIONARY:
		for key in equipment.keys():
			if eq.has(key):
				equipment[key] = maxi(1, int(float(eq[key])))

	var camp = data.get("camp_objects", [])
	if typeof(camp) == TYPE_ARRAY:
		camp_objects = camp.duplicate(true)
	var saved_integrity = data.get("camp_core_integrity", 100.0)
	if typeof(saved_integrity) in [TYPE_INT, TYPE_FLOAT]:
		var integrity_value := float(saved_integrity)
		camp_core_integrity = clampf(integrity_value, 0.0, 100.0) \
			if Vector3(integrity_value, 0.0, 0.0).is_finite() else 100.0
	else:
		camp_core_integrity = 100.0
	var saved_locations = data.get("visited_locations", [])
	visited_locations.clear()
	if typeof(saved_locations) == TYPE_ARRAY:
		for value in saved_locations:
			if typeof(value) != TYPE_STRING:
				continue
			var location_id := String(value).strip_edges()
			if not location_id.is_empty() and not visited_locations.has(location_id):
				visited_locations.append(location_id)

	var perks = data.get("equipped_perks", [])
	if typeof(perks) == TYPE_ARRAY:
		equipped_perks = perks.duplicate()

	var meta = data.get("meta", {})
	if typeof(meta) == TYPE_DICTIONARY:
		_apply_meta(meta)

	emit_signal("stats_updated")
	emit_signal("quest_updated")

# ---------------------------------------------------------------- перки

## GameState грузится раньше PerkManager, поэтому эффекты читаются через
## безопасные обёртки: до готовности менеджера эффект просто равен нулю.

func _has_managers() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	return tree != null and tree.root != null \
		and tree.root.get_node_or_null("PerkManager") != null

func _perk_bonus(effect: String) -> float:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return 0.0
	var perk := tree.root.get_node_or_null("PerkManager")
	if perk and perk.has_method("bonus"):
		return perk.bonus(effect)
	return 0.0

func _faction_bonus(kind: String) -> float:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return 0.0
	var faction := tree.root.get_node_or_null("FactionManager")
	if faction and faction.has_method("bonus"):
		return faction.bonus(kind)
	return 0.0

func _guild_bonus(kind: String) -> float:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return 0.0
	var guild := tree.root.get_node_or_null("GuildManager")
	if guild and guild.has_method("building_bonus"):
		return guild.building_bonus(kind)
	return 0.0

func _progress_bonus(kind: String) -> float:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return 0.0
	var prog := tree.root.get_node_or_null("ProgressManager")
	match kind:
		"hp":
			return prog.bonus_hp() if prog else 0.0
		"ap":
			return prog.bonus_ap() if prog else 0.0
		"armor":
			return prog.armor_mult() if prog else 1.0
		"rad":
			return prog.rad_mult() if prog else 1.0
		"xp":
			return prog.xp_mult() - 1.0 if prog else 0.0
	return 0.0

func _perk_armor_mult() -> float:
	return clampf(_progress_bonus("armor") * (1.0 - _perk_bonus("armor")), 0.4, 1.0)

func _perk_rad_mult() -> float:
	return clampf(_progress_bonus("rad") * (1.0 - _perk_bonus("rad_resist")), 0.1, 1.0)

# ---------------------------------------------------------------- мета-прогресс

## Фракции, Кодекс, Профессии и Задания живут в своих автозагрузках.
## Чтобы они не терялись при сохранении/переходе, их состояние кладётся
## в character_data() и восстанавливается в apply_character_data().

func _meta_data() -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return {}
	var out := {}
	for name in ["FactionManager", "CodexManager", "ProfessionManager", "QuestManager",
			"PerkManager", "StatsManager", "GuildManager", "ChronicleManager",
			"WeaponManager", "ProgressManager", "DifficultyManager"]:
		var node := tree.root.get_node_or_null(name)
		if node and node.has_method("to_dict"):
			out[name] = node.to_dict()
	return out

func _apply_meta(meta: Dictionary) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	for name in meta.keys():
		var node := tree.root.get_node_or_null(String(name))
		if node and node.has_method("from_dict") and typeof(meta[name]) == TYPE_DICTIONARY:
			node.from_dict(meta[name])

# ---------------------------------------------------------------- утилиты

const COLOR_KEYS := ["skin_tone", "eye_color", "hair_color", "beard_color", "armor_color"]

func _encode_colors(src: Dictionary) -> Dictionary:
	var out := {}
	for k in src.keys():
		var v = src[k]
		out[k] = [v.r, v.g, v.b] if (k in COLOR_KEYS and v is Color) else v
	return out

func _decode_colors(src) -> Dictionary:
	var out := {}
	if typeof(src) != TYPE_DICTIONARY:
		return out
	for k in src.keys():
		var v = src[k]
		if k in COLOR_KEYS and typeof(v) == TYPE_ARRAY and v.size() >= 3:
			out[k] = Color(float(v[0]), float(v[1]), float(v[2]))
		else:
			out[k] = v
	return out

func _apply_color(col) -> void:
	if typeof(col) == TYPE_ARRAY and col.size() >= 3:
		player_color = Color(float(col[0]), float(col[1]), float(col[2]))
