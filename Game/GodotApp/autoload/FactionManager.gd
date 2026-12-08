extends Node

## Репутация трёх сил Акибы (Log Horizon): Круглый стол, гильдия «Акиба»
## (город-крепость) и вольные торговцы. Идентификаторы сохранены ради сейвов.
## Ранги: 0 чужак, 1 знакомый (50), 2 друг (150), 3 союзник (300).

signal rep_changed(faction_id: String, value: int)

const RANKS := [0, 50, 150, 300]
const RANK_TITLES := ["Чужак", "Знакомый", "Друг", "Союзник"]

const FACTIONS := {
	"vault76": {
		"name": "Гильдия «Акиба»",
		"how_to_earn": "Оборона гилд-холла, зачистка окрестностей.",
		"rank1_bonus": "+10% к опыту за зачистку",
		"rank2_reward_name": "Схема очистителя воды",
		"rank3_perk": "Редкие поставки раз в 5 минут",
	},
	"round_table": {
		"name": "Круглый стол",
		"how_to_earn": "Контракты гильдии, победа над рейдовым боссом.",
		"rank1_bonus": "Скидка 10% в магазинах",
		"rank2_reward_name": "Перк «Дуэлянт»",
		"rank3_perk": "Помощь напарника в бою",
	},
	"free_stalkers": {
		"name": "Вольные торговцы",
		"how_to_earn": "Взлом терминалов, экспедиции за Древним Знанием.",
		"rank1_bonus": "Гейгер показывает аномалии точнее",
		"rank2_reward_name": "Силовая броня (краска)",
		"rank3_perk": "+25% к добыче хлама",
	},
}

var rep: Dictionary = {"vault76": 0, "round_table": 0, "free_stalkers": 0}
var claimed_rewards: Dictionary = {}

## Ежедневные поручения: 3 задания, детерминированно по дате (без таймеров).
## Прогресс копится в счётчиках, награда забирается вручную.
var daily_day: String = ""
var daily_progress: Dictionary = {}   # id -> int
var daily_claimed: Array = []

const DAILY_POOL := [
	{"id": "d_kill", "kind": "kills", "need": 8, "reward": {"gold": 120, "xp": 100},
		"title": "Зачистка окрестностей", "faction": "vault76"},
	{"id": "d_build", "kind": "builds", "need": 2, "reward": {"gold": 90, "xp": 80},
		"title": "Укрепить C.A.M.P.", "faction": "vault76"},
	{"id": "d_craft", "kind": "crafts", "need": 3, "reward": {"stimpak": 2, "xp": 70},
		"title": "Снабжение гильдии", "faction": "round_table"},
	{"id": "d_artifact", "kind": "artifacts", "need": 1, "reward": {"circuits": 3, "xp": 110},
		"title": "Артефакт для изучения", "faction": "free_stalkers"},
	{"id": "d_trade", "kind": "trades", "need": 4, "reward": {"gold": 100},
		"title": "Торговая жилка", "faction": "round_table"},
	{"id": "d_event", "kind": "events", "need": 1, "reward": {"gold": 150, "xp": 120},
		"title": "Помочь каравану", "faction": "free_stalkers"},
]

func add_rep(faction_id: String, amount: int) -> void:
	if not rep.has(faction_id):
		return
	var before := get_rank_index(faction_id)
	rep[faction_id] = clampi(int(rep[faction_id]) + amount, -500, 1000)
	if get_rank_index(faction_id) > before:
		GameState.log_msg("%s: новый ранг — %s!" % [
			FACTIONS[faction_id]["name"], get_rank_title(faction_id)])
	emit_signal("rep_changed", faction_id, int(rep[faction_id]))

func get_rank_index(faction_id: String) -> int:
	var value := int(rep.get(faction_id, 0))
	var idx := 0
	for i in RANKS.size():
		if value >= RANKS[i]:
			idx = i
	return idx

func get_rank_title(faction_id: String) -> String:
	return RANK_TITLES[get_rank_index(faction_id)]

func can_claim(faction_id: String, rank: int) -> bool:
	return get_rank_index(faction_id) >= rank and not claimed_rewards.has("%s_rank%d" % [faction_id, rank])

func claim_reward(faction_id: String, rank: int) -> bool:
	if not can_claim(faction_id, rank):
		return false
	claimed_rewards["%s_rank%d" % [faction_id, rank]] = true
	if faction_id == "round_table":
		GameState.add_gold(120)
	elif faction_id == "vault76":
		GameState.add_item("stimpak", 2)
	else:
		GameState.add_item("circuits", 3)
	GameState.log_msg("Награда фракции получена: %s (ранг %d)." % [FACTIONS[faction_id]["name"], rank])
	return true

# ---------------------------------------------------------------- бонусы рангов

## Реальные эффекты рангов (раньше были только текстом в UI).
func bonus(kind: String) -> float:
	match kind:
		"xp_mult":
			return 0.10 if get_rank_index("vault76") >= 1 else 0.0
		"trade_discount":
			return 0.10 if get_rank_index("round_table") >= 1 else 0.0
		"geiger_range":
			return 6.0 if get_rank_index("free_stalkers") >= 1 else 0.0
		"scrap_mult":
			return 0.25 if get_rank_index("free_stalkers") >= 3 else 0.0
		"companion_help":
			return 1.0 if get_rank_index("round_table") >= 3 else 0.0
	return 0.0

# ---------------------------------------------------------------- ежедневки

func _today() -> String:
	var d := Time.get_date_string_from_system()
	return d

## Гарантирует, что набор поручений соответствует текущей дате.
func ensure_daily() -> void:
	var today := _today()
	if daily_day == today:
		return
	daily_day = today
	daily_progress.clear()
	daily_claimed.clear()
	for task in active_dailies():
		daily_progress[String(task["id"])] = 0

## Три поручения на сегодня: выбор по дате, поэтому стабилен без сохранения.
func active_dailies() -> Array:
	var day_number := int(daily_day.replace("-", "")) if daily_day != "" else 20260101
	var out: Array = []
	for i in 3:
		out.append(DAILY_POOL[(day_number + i * 2) % DAILY_POOL.size()])
	return out

func register_daily(kind: String, amount: int = 1) -> void:
	ensure_daily()
	for task in active_dailies():
		if String(task["kind"]) != kind:
			continue
		var id := String(task["id"])
		daily_progress[id] = int(daily_progress.get(id, 0)) + amount

func daily_ready(task_id: String) -> bool:
	ensure_daily()
	for task in active_dailies():
		if String(task["id"]) == task_id:
			return int(daily_progress.get(task_id, 0)) >= int(task["need"])
	return false

func daily_done(task_id: String) -> bool:
	return daily_claimed.has(task_id)

func claim_daily(task_id: String) -> bool:
	if not daily_ready(task_id) or daily_done(task_id):
		return false
	daily_claimed.append(task_id)
	for task in active_dailies():
		if String(task["id"]) != task_id:
			continue
		var reward: Dictionary = task["reward"]
		for key in reward.keys():
			if key == "xp":
				GameState.add_xp(int(reward[key]))
			elif key == "gold":
				GameState.add_gold(int(reward[key]))
			else:
				GameState.add_item(String(key), int(reward[key]))
		add_rep(String(task["faction"]), 25)
		GameState.log_msg("Поручение выполнено: «%s»" % String(task["title"]))
		var guild := get_node_or_null("/root/GuildManager")
		if guild and guild.has_method("add_xp"):
			guild.add_xp(40)
		AudioDirector.play("levelup")
	return true

func reset() -> void:
	for key in rep.keys():
		rep[key] = 0
	claimed_rewards.clear()
	daily_day = ""
	daily_progress.clear()
	daily_claimed.clear()

func to_dict() -> Dictionary:
	return {"rep": rep.duplicate(), "claimed": claimed_rewards.duplicate(),
		"daily_day": daily_day, "daily_progress": daily_progress.duplicate(),
		"daily_claimed": daily_claimed.duplicate()}

func from_dict(data: Dictionary) -> void:
	var r = data.get("rep", {})
	if typeof(r) == TYPE_DICTIONARY:
		for k in r.keys():
			if rep.has(k):
				rep[k] = int(r[k])
	var c = data.get("claimed", {})
	if typeof(c) == TYPE_DICTIONARY:
		claimed_rewards = c.duplicate()
	daily_day = String(data.get("daily_day", ""))
	var dp = data.get("daily_progress", {})
	daily_progress = dp.duplicate() if typeof(dp) == TYPE_DICTIONARY else {}
	var dc = data.get("daily_claimed", [])
	daily_claimed = dc.duplicate() if typeof(dc) == TYPE_ARRAY else []
	ensure_daily()
