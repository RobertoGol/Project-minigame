extends Node

signal stats_updated
signal stealth_changed(is_crouching: bool)
signal message_logged(text: String)
signal player_hit
signal quest_updated
signal game_saved

var special := {
	"S": 5, "P": 5, "E": 5, "C": 5, "I": 5, "A": 5, "L": 5
}

var player_name: String = "Странник"
var main_class_id: String = "guardian"
var main_class: String = "Страж (Guardian)"
var sub_class: String = "Механик C.A.M.P."
var profession: String = "Оружейник"
var guild_name: String = "Одинокие странники"
var guild_level: int = 1
var gold: int = 120
var player_color: Color = Color(0.33, 0.45, 0.31)

# Скрытая шкала знаний. Она всегда 100%, нигде не отображается
# и не может быть изменена ни игроком, ни эффектами, ни сохранением.
var knowledge: float = 100.0:
	get:
		return 100.0
	set(_value):
		pass

var max_hp: float = 100.0
var hp: float = 100.0
var max_mp: float = 80.0
var mp: float = 80.0
var max_ap: float = 100.0
var ap: float = 100.0

var hunger: float = 100.0
var thirst: float = 100.0
var rads: float = 0.0

var is_crouching: bool = false
var active_vehicle: Node3D = null

# Внешность в стиле Fallout 76 (редактор персонажа). Цвета хранятся как Color,
# сериализуются в JSON как массивы [r,g,b].
var appearance: Dictionary = {}

var inventory := {
	"scrap": 20,
	"stimpak": 3,
	"radaway": 2,
	"ammo": 40
}

# Перк-карты SPECIAL, экипированные игроком ( билд Fallout 76 )
var equipped_perks: Array = []

var level: int = 1
var xp: int = 0
var xp_to_next: int = 100
var enemies_total: int = 0
var enemies_defeated: int = 0
var quest_title: String = "Зачистить лагерь"

var quests: Array = []

const SAVE_PATH := "user://savegame.json"

var CLASS_DATA := {
	"guardian": {
		"name": "Страж (Guardian)",
		"role": "Танк / защитник",
		"sub": "Механик C.A.M.P.",
		"color": Color(0.42, 0.62, 0.90),
		"desc": "Держит удар, притягивает агро и защищает группу.",
		"skills": [
			{"name": "Удар Щитом", "cost": 10.0, "type": "damage", "power": 1.5, "range": 3.8,
				"desc": "Мощный удар вблизи. Наносит повышенный урон."},
			{"name": "Якорный Клич", "cost": 15.0, "type": "taunt", "power": 0.0, "range": 15.0,
				"desc": "Все враги рядом переключают агро на вас."}
		]
	},
	"assassin": {
		"name": "Убийца (Assassin)",
		"role": "Урон / скрытность",
		"sub": "Ночной торговец",
		"color": Color(0.62, 0.30, 0.80),
		"desc": "Критические удары из тени и мгновенное устранение целей.",
		"skills": [
			{"name": "Удар в спину", "cost": 12.0, "type": "damage", "power": 2.4, "range": 3.4,
				"desc": "Критический удар по ближайшей цели."},
			{"name": "Дымовая Завеса", "cost": 14.0, "type": "stealth", "power": 0.0, "range": 8.0,
				"desc": "Снижает агро врагов и включает скрытность."}
		]
	},
	"cleric": {
		"name": "Клирик (Cleric)",
		"role": "Лекарь / поддержка",
		"sub": "Алхимик",
		"color": Color(0.95, 0.85, 0.45),
		"desc": "Восстанавливает здоровье и усиливает союзников.",
		"skills": [
			{"name": "Исцеление", "cost": 15.0, "type": "heal", "power": 45.0, "range": 0.0,
				"desc": "Восстанавливает 45 HP."},
			{"name": "Благословение", "cost": 18.0, "type": "buff", "power": 30.0, "range": 0.0,
				"desc": "Восстанавливает AP и MP."}
		]
	},
	"sorcerer": {
		"name": "Чародей (Sorcerer)",
		"role": "Магический урон",
		"sub": "Писарь",
		"color": Color(0.30, 0.75, 0.95),
		"desc": "Атакует на расстоянии и накрывает врагов стихиями.",
		"skills": [
			{"name": "Огненный Шар", "cost": 18.0, "type": "damage", "power": 1.9, "range": 18.0,
				"desc": "Дальний магический удар."},
			{"name": "Ледяная Буря", "cost": 26.0, "type": "aoe", "power": 0.9, "range": 8.0,
				"desc": "Урон всем врагам в радиусе 8 м."}
		]
	},
	"bard": {
		"name": "Бард (Bard)",
		"role": "Поддержка / контроль",
		"sub": "Дипломат",
		"color": Color(0.95, 0.55, 0.75),
		"desc": "Вдохновляет группу и ослабляет противников.",
		"skills": [
			{"name": "Песнь Стойкости", "cost": 12.0, "type": "heal", "power": 30.0, "range": 0.0,
				"desc": "Восстанавливает 30 HP."},
			{"name": "Вдохновение", "cost": 16.0, "type": "buff", "power": 40.0, "range": 0.0,
				"desc": "Восстанавливает AP и MP."}
		]
	},
	"druid": {
		"name": "Друид (Druid)",
		"role": "Природа / лечение",
		"sub": "Травник",
		"color": Color(0.40, 0.80, 0.45),
		"desc": "Черпает силу земли: лечит и наносит урон области.",
		"skills": [
			{"name": "Регенерация", "cost": 14.0, "type": "heal", "power": 35.0, "range": 0.0,
				"desc": "Восстанавливает 35 HP."},
			{"name": "Корни Земли", "cost": 20.0, "type": "aoe", "power": 0.7, "range": 7.0,
				"desc": "Урон и замедление врагов вокруг."}
		]
	},
	"monk": {
		"name": "Монах (Monk)",
		"role": "Ближний бой",
		"sub": "Повар",
		"color": Color(0.90, 0.60, 0.35),
		"desc": "Серии быстрых ударов и концентрация ци.",
		"skills": [
			{"name": "Серия Ударов", "cost": 10.0, "type": "damage", "power": 1.6, "range": 3.4,
				"desc": "Быстрый удар по ближайшей цели."},
			{"name": "Ци-Удар", "cost": 18.0, "type": "damage", "power": 2.2, "range": 4.5,
				"desc": "Пробивающий удар с большим уроном."}
		]
	},
	"samurai": {
		"name": "Самурай (Samurai)",
		"role": "Ближний бой / АоЕ",
		"sub": "Кузнец",
		"color": Color(0.85, 0.35, 0.35),
		"desc": "Мгновенные удары катаной и широкие рассекающие атаки.",
		"skills": [
			{"name": "Иайдо", "cost": 12.0, "type": "damage", "power": 2.1, "range": 3.6,
				"desc": "Мгновенный рубящий удар."},
			{"name": "Стрела Духа", "cost": 22.0, "type": "aoe", "power": 1.0, "range": 7.0,
				"desc": "Рассекающая волна по всем врагам рядом."}
		]
	},
	"summoner": {
		"name": "Призыватель (Summoner)",
		"role": "Призыв / магия",
		"sub": "Дрессировщик",
		"color": Color(0.55, 0.45, 0.95),
		"desc": "Управляет духами и наносит дальний урон.",
		"skills": [
			{"name": "Дух-Клинок", "cost": 16.0, "type": "damage", "power": 1.8, "range": 16.0,
				"desc": "Духовный удар на расстоянии."},
			{"name": "Зов Духов", "cost": 24.0, "type": "buff", "power": 50.0, "range": 0.0,
				"desc": "Восстанавливает AP и MP."}
		]
	},
	"alchemist": {
		"name": "Алхимик (Alchemist)",
		"role": "Крафт / АоЕ",
		"sub": "Механик C.A.M.P.",
		"color": Color(0.75, 0.85, 0.35),
		"desc": "Бомбы, зелья и поддержка группы.",
		"skills": [
			{"name": "Осколочная Бомба", "cost": 18.0, "type": "aoe", "power": 0.95, "range": 8.0,
				"desc": "Урон всем врагам в радиусе 8 м."},
			{"name": "Лечебный Эликсир", "cost": 14.0, "type": "heal", "power": 40.0, "range": 0.0,
				"desc": "Восстанавливает 40 HP."}
		]
	}
}

func _ready() -> void:
	recalculate_stats()
	hp = max_hp
	mp = max_mp
	ap = max_ap

func get_class_data(class_id: String) -> Dictionary:
	if CLASS_DATA.has(class_id):
		return CLASS_DATA[class_id]
	return CLASS_DATA["guardian"]

func get_skills() -> Array:
	var data := get_class_data(main_class_id)
	return data["skills"]

func get_skill(slot: int) -> Dictionary:
	var skills := get_skills()
	if slot >= 1 and slot <= skills.size():
		return skills[slot - 1]
	return {}

func set_character(nick: String, class_id: String, special_values: Dictionary,
		color: Color = Color(0.33, 0.45, 0.31), appearance_values: Dictionary = {}) -> void:
	player_name = nick
	main_class_id = class_id
	player_color = color
	var data := get_class_data(class_id)
	main_class = data["name"]
	sub_class = data["sub"]
	special = special_values.duplicate()
	appearance = _decode_appearance(appearance_values)
	recalculate_stats()
	reset_progress()
	emit_signal("stats_updated")
	emit_signal("quest_updated")

func reset_progress() -> void:
	level = 1
	xp = 0
	xp_to_next = 100
	enemies_total = 0
	enemies_defeated = 0
	hp = max_hp
	mp = max_mp
	ap = max_ap
	hunger = 100.0
	thirst = 100.0
	rads = 0.0
	is_crouching = false
	active_vehicle = null
	inventory = {"scrap": 20, "stimpak": 3, "radaway": 2, "ammo": 40}
	reset_quests()

func reset_quests() -> void:
	quests = [
		{"title": "Зачистить лагерь", "desc": "Уничтожьте противников в лагере.", "done": false}
	]

func recalculate_stats() -> void:
	max_hp = 80.0 + float(special["E"]) * 10.0 + float(level - 1) * 5.0
	max_ap = 70.0 + float(special["A"]) * 10.0 + float(level - 1) * 3.0
	max_mp = 50.0 + float(special["I"]) * 10.0 + float(level - 1) * 3.0
	hp = minf(hp, max_hp)
	ap = minf(ap, max_ap)
	mp = minf(mp, max_mp)
	emit_signal("stats_updated")

func effective_max_hp() -> float:
	return maxf(10.0, max_hp - rads)

func set_crouch(state: bool) -> void:
	is_crouching = state
	emit_signal("stealth_changed", is_crouching)

func log_msg(text: String) -> void:
	print("[GAME] ", text)
	emit_signal("message_logged", text)

func damage_player(amount: float) -> void:
	hp = maxf(0.0, hp - amount)
	emit_signal("stats_updated")
	emit_signal("player_hit")
	if hp <= 0.0:
		log_msg("Вы потеряли сознание... Возрождение в лагере.")
		hp = maxf(25.0, effective_max_hp() * 0.25)
		rads = minf(rads, 20.0)
		hunger = maxf(hunger, 40.0)
		thirst = maxf(thirst, 40.0)

func use_stimpak() -> void:
	if int(inventory["stimpak"]) <= 0:
		log_msg("Стимпаков нет. Ищите лут или крафтите на верстаке.")
		return
	if hp >= effective_max_hp():
		log_msg("HP уже полны.")
		return
	inventory["stimpak"] = int(inventory["stimpak"]) - 1
	hp = minf(effective_max_hp(), hp + 45.0)
	log_msg("Стимпак использован: +45 HP.")
	emit_signal("stats_updated")

func use_radaway() -> void:
	if int(inventory["radaway"]) <= 0:
		log_msg("Радавейна нет.")
		return
	if rads <= 0.0:
		log_msg("Радиация в норме.")
		return
	inventory["radaway"] = int(inventory["radaway"]) - 1
	rads = maxf(0.0, rads - 40.0)
	log_msg("Радавейн использован: -40 RAD.")
	emit_signal("stats_updated")

func add_gold(amount: int) -> void:
	gold += amount
	emit_signal("stats_updated")

func register_enemy_total(count: int) -> void:
	enemies_total = count
	enemies_defeated = 0
	emit_signal("quest_updated")
	if count > 0:
		log_msg("Задача: зачистить лагерь (%d противников)." % count)

func register_kill() -> void:
	enemies_defeated += 1
	add_xp(25)
	add_gold(12)
	emit_signal("quest_updated")
	if enemies_total > 0 and enemies_defeated >= enemies_total:
		log_msg("Задача выполнена: лагерь зачищен!")
		add_xp(100)
		for q in quests:
			if String(q.get("title", "")) == quest_title:
				q["done"] = true

func add_xp(amount: int) -> void:
	xp += amount
	while xp >= xp_to_next:
		xp -= xp_to_next
		level += 1
		xp_to_next = int(float(xp_to_next) * 1.35)
		recalculate_stats()
		hp = effective_max_hp()
		mp = max_mp
		ap = max_ap
		log_msg("Новый уровень %d! Характеристики повышены." % level)
	emit_signal("stats_updated")

func save_game() -> void:
	var data := {
		"nickname": player_name,
		"class_id": main_class_id,
		"special": special,
		"color": [player_color.r, player_color.g, player_color.b],
		"profession": profession,
		"guild_name": guild_name,
		"guild_level": guild_level,
		"gold": gold,
		"hp": hp, "mp": mp, "ap": ap,
		"hunger": hunger, "thirst": thirst, "rads": rads,
		"level": level, "xp": xp, "xp_to_next": xp_to_next,
		"inventory": inventory,
		"enemies_defeated": enemies_defeated,
		"appearance": _encode_appearance(appearance),
		"equipped_perks": equipped_perks
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		log_msg("Ошибка сохранения: " + error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		var pm := tree.root.get_node_or_null("ProfileManager")
		if pm and pm.has_method("sync_profile_from_state"):
			pm.sync_profile_from_state()
	emit_signal("game_saved")
	log_msg("Игра сохранена.")

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		log_msg("Сохранение не найдено.")
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		log_msg("Ошибка загрузки: " + error_string(FileAccess.get_open_error()))
		return false
	var text := file.get_as_text()
	file.close()

	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		log_msg("Файл сохранения повреждён.")
		return false

	var data: Dictionary = parsed
	player_name = String(data.get("nickname", player_name))
	main_class_id = String(data.get("class_id", main_class_id))
	var cdata := get_class_data(main_class_id)
	main_class = String(cdata["name"])
	sub_class = String(cdata["sub"])
	profession = String(data.get("profession", profession))
	guild_name = String(data.get("guild_name", guild_name))
	guild_level = int(float(data.get("guild_level", guild_level)))
	gold = int(float(data.get("gold", gold)))
	_apply_color_from(data)
	appearance = _decode_appearance(data.get("appearance", {}))

	var sp = data.get("special", special)
	if typeof(sp) == TYPE_DICTIONARY:
		for key in special.keys():
			if sp.has(key):
				special[key] = int(float(sp[key]))

	level = int(float(data.get("level", level)))
	xp = int(float(data.get("xp", xp)))
	xp_to_next = int(float(data.get("xp_to_next", xp_to_next)))
	recalculate_stats()

	hp = minf(float(data.get("hp", hp)), effective_max_hp())
	mp = minf(float(data.get("mp", mp)), max_mp)
	ap = minf(float(data.get("ap", ap)), max_ap)
	hunger = clampf(float(data.get("hunger", hunger)), 0.0, 100.0)
	thirst = clampf(float(data.get("thirst", thirst)), 0.0, 100.0)
	rads = clampf(float(data.get("rads", rads)), 0.0, 100.0)
	enemies_defeated = int(float(data.get("enemies_defeated", enemies_defeated)))

	var inv = data.get("inventory", {})
	if typeof(inv) == TYPE_DICTIONARY:
		for key in inventory.keys():
			if inv.has(key):
				inventory[key] = int(float(inv[key]))

	var eq_perks = data.get("equipped_perks", [])
	if typeof(eq_perks) == TYPE_ARRAY:
		equipped_perks = eq_perks.duplicate()

	emit_signal("stats_updated")
	emit_signal("quest_updated")
	log_msg("Игра загружена.")
	return true

# ---- сериализация внешности (цвета <-> массивы) ----
const APPEARANCE_COLOR_KEYS := ["skin_tone", "eye_color", "hair_color", "beard_color", "armor_color"]

func _encode_appearance(src: Dictionary) -> Dictionary:
	var out := {}
	for k in src.keys():
		var v = src[k]
		if k in APPEARANCE_COLOR_KEYS and v is Color:
			out[k] = [v.r, v.g, v.b]
		else:
			out[k] = v
	return out

func _decode_appearance(src) -> Dictionary:
	var out := {}
	if typeof(src) != TYPE_DICTIONARY:
		return out
	for k in src.keys():
		var v = src[k]
		if k in APPEARANCE_COLOR_KEYS:
			if v is Color:
				out[k] = v
			elif typeof(v) == TYPE_ARRAY and v.size() >= 3:
				out[k] = Color(float(v[0]), float(v[1]), float(v[2]))
			elif typeof(v) == TYPE_DICTIONARY and v.has("r"):
				out[k] = Color(float(v.get("r", 1.0)), float(v.get("g", 1.0)), float(v.get("b", 1.0)))
			else:
				out[k] = v
		else:
			out[k] = v
	return out

func _apply_color_from(data: Dictionary) -> void:
	var col = data.get("color", [])
	if typeof(col) == TYPE_ARRAY and col.size() >= 3:
		player_color = Color(float(col[0]), float(col[1]), float(col[2]))

func character_data() -> Dictionary:
	return {
		"nickname": player_name,
		"class_id": main_class_id,
		"special": special,
		"color": [player_color.r, player_color.g, player_color.b],
		"profession": profession,
		"guild_name": guild_name,
		"guild_level": guild_level,
		"gold": gold,
		"level": level,
		"xp": xp,
		"xp_to_next": xp_to_next,
		"hp": hp, "mp": mp, "ap": ap,
		"hunger": hunger, "thirst": thirst, "rads": rads,
		"inventory": inventory,
		"appearance": _encode_appearance(appearance),
		"equipped_perks": equipped_perks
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
	_apply_color_from(data)
	appearance = _decode_appearance(data.get("appearance", {}))

	var sp = data.get("special", special)
	if typeof(sp) == TYPE_DICTIONARY:
		for key in special.keys():
			if sp.has(key):
				special[key] = int(float(sp[key]))

	level = int(float(data.get("level", level)))
	xp = int(float(data.get("xp", xp)))
	xp_to_next = int(float(data.get("xp_to_next", xp_to_next)))
	recalculate_stats()
	hp = clampf(float(data.get("hp", max_hp)), 1.0, effective_max_hp())
	mp = clampf(float(data.get("mp", max_mp)), 0.0, max_mp)
	ap = clampf(float(data.get("ap", max_ap)), 0.0, max_ap)

	var inv = data.get("inventory", {})
	if typeof(inv) == TYPE_DICTIONARY:
		for key in inventory.keys():
			if inv.has(key):
				inventory[key] = int(float(inv[key]))

	var eq_perks = data.get("equipped_perks", [])
	if typeof(eq_perks) == TYPE_ARRAY:
		equipped_perks = eq_perks.duplicate()

	emit_signal("stats_updated")
	emit_signal("quest_updated")
