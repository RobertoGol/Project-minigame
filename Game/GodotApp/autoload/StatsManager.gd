extends Node

## Статистика рейдера (Fallout 76 «Достижения»): считается по событиям,
## не опросом. Хранится в сейве вместе с мета-прогрессом.

signal stats_changed

var kills: int = 0
var boss_kills: int = 0
var deaths: int = 0
var items_crafted: int = 0
var buildings_placed: int = 0
var artifacts_found: int = 0
var caps_earned: int = 0
var caps_spent: int = 0
var distance_walked: float = 0.0
var play_seconds: float = 0.0

var _tick_accum: float = 0.0

func _ready() -> void:
	# Время в игре копим раз в секунду, а не каждый кадр.
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.autostart = true
	timer.timeout.connect(func() -> void:
		play_seconds += 1.0
		if int(play_seconds) % 30 == 0:
			emit_signal("stats_changed"))
	add_child(timer)

func register_kill(is_boss: bool = false) -> void:
	kills += 1
	if is_boss:
		boss_kills += 1
	emit_signal("stats_changed")

func register_death() -> void:
	deaths += 1
	emit_signal("stats_changed")

func register_craft() -> void:
	items_crafted += 1
	emit_signal("stats_changed")

func register_build() -> void:
	buildings_placed += 1
	emit_signal("stats_changed")

func register_artifact() -> void:
	artifacts_found += 1
	emit_signal("stats_changed")

func register_caps(amount: int) -> void:
	if amount > 0:
		caps_earned += amount
	else:
		caps_spent += -amount
	emit_signal("stats_changed")

func add_distance(meters: float) -> void:
	distance_walked += meters
	if distance_walked - _tick_accum >= 100.0:
		_tick_accum = distance_walked
		emit_signal("stats_changed")

# ---------------------------------------------------------------- отчёты

func play_time_text() -> String:
	var total := int(play_seconds)
	return "%d ч %02d мин" % [total / 3600, (total % 3600) / 60]

func rows() -> Array:
	return [
		["Убито врагов", str(kills)],
		["Убито боссов", str(boss_kills)],
		["Смертей", str(deaths)],
		["Предметов создано", str(items_crafted)],
		["Построек C.A.M.P.", str(buildings_placed)],
		["Артефактов найдено", str(artifacts_found)],
		["Крышек заработано", str(caps_earned)],
		["Крышек потрачено", str(caps_spent)],
		["Пройдено, м", str(int(distance_walked))],
		["Время в игре", play_time_text()],
	]

## Достижения: id -> {name, desc, done}
func achievements() -> Array:
	return [
		{"id": "first_blood", "name": "Первая кровь", "desc": "Убить 1 врага",
			"done": kills >= 1},
		{"id": "hunter", "name": "Охотник", "desc": "Убить 50 врагов",
			"done": kills >= 50},
		{"id": "legion_slayer", "name": "Гроза легиона", "desc": "Убить босса",
			"done": boss_kills >= 1},
		{"id": "survivor", "name": "Выживший", "desc": "Пережить 10 смертей",
			"done": deaths >= 10},
		{"id": "engineer", "name": "Инженер", "desc": "Поставить 10 построек",
			"done": buildings_placed >= 10},
		{"id": "artificer", "name": "Артефактор", "desc": "Найти 3 артефакта",
			"done": artifacts_found >= 3},
		{"id": "trader", "name": "Делец", "desc": "Заработать 1000 крышек",
			"done": caps_earned >= 1000},
		{"id": "wanderer", "name": "Странник", "desc": "Пройти 5000 м",
			"done": distance_walked >= 5000.0},
		{"id": "centurion", "name": "Центурион", "desc": "Убить 200 врагов",
			"done": kills >= 200},
		# Достижения новых систем: оружие, развитие, рейды, сложность.
		{"id": "armory", "name": "Арсенал", "desc": "Изготовить 4 вида оружия",
			"done": _weapons_owned() >= 4},
		{"id": "enlightened", "name": "Просветлённый", "desc": "Вложить 8 очков развития",
			"done": _progress_spent() >= 8},
		{"id": "tale_keeper", "name": "Хранитель сказаний", "desc": "Открыть 3 главы журнала",
			"done": _chapters_open() >= 3},
	]

## Данные из автозагрузок берём через дерево, чтобы StatsManager не зависел
## от порядка загрузки.
func _node(name: String) -> Node:
	return get_tree().root.get_node_or_null(name) if is_inside_tree() else null

func _weapons_owned() -> int:
	var wm := _node("WeaponManager")
	return (wm.owned as Array).size() if wm else 0

func _progress_spent() -> int:
	var pm := _node("ProgressManager")
	return pm.points_spent() if pm else 0

func _chapters_open() -> int:
	var cm := _node("ChronicleManager")
	return (cm.chapters as Array).size() if cm else 0

func completed_achievements() -> int:
	var out := 0
	for a in achievements():
		if bool(a["done"]):
			out += 1
	return out

# ---------------------------------------------------------------- сохранение

func to_dict() -> Dictionary:
	return {
		"kills": kills, "boss_kills": boss_kills, "deaths": deaths,
		"items_crafted": items_crafted, "buildings_placed": buildings_placed,
		"artifacts_found": artifacts_found, "caps_earned": caps_earned,
		"caps_spent": caps_spent, "distance_walked": distance_walked,
		"play_seconds": play_seconds,
	}

func from_dict(data: Dictionary) -> void:
	kills = int(float(data.get("kills", 0)))
	boss_kills = int(float(data.get("boss_kills", 0)))
	deaths = int(float(data.get("deaths", 0)))
	items_crafted = int(float(data.get("items_crafted", 0)))
	buildings_placed = int(float(data.get("buildings_placed", 0)))
	artifacts_found = int(float(data.get("artifacts_found", 0)))
	caps_earned = int(float(data.get("caps_earned", 0)))
	caps_spent = int(float(data.get("caps_spent", 0)))
	distance_walked = float(data.get("distance_walked", 0.0))
	play_seconds = float(data.get("play_seconds", 0.0))
	emit_signal("stats_changed")

func reset() -> void:
	kills = 0
	boss_kills = 0
	deaths = 0
	items_crafted = 0
	buildings_placed = 0
	artifacts_found = 0
	caps_earned = 0
	caps_spent = 0
	distance_walked = 0.0
	play_seconds = 0.0
	emit_signal("stats_changed")
