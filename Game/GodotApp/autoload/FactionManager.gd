extends Node

## Репутация трёх фракций (Log Horizon «Династия» / F76 «Убежище 76» / «Свободные»).
## Ранги: 0 чужак, 1 знакомый (50), 2 друг (150), 3 союзник (300).

signal rep_changed(faction_id: String, value: int)

const RANKS := [0, 50, 150, 300]
const RANK_TITLES := ["Чужак", "Знакомый", "Друг", "Союзник"]

const FACTIONS := {
	"vault76": {
		"name": "Убежище 76",
		"how_to_earn": "Оборона C.A.M.P., зачистка лагеря.",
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
		"name": "Свободные сталкеры",
		"how_to_earn": "Взлом терминалов, экспедиции.",
		"rank1_bonus": "Гейгер показывает аномалии точнее",
		"rank2_reward_name": "Силовая броня (краска)",
		"rank3_perk": "+25% к добыче хлама",
	},
}

var rep: Dictionary = {"vault76": 0, "round_table": 0, "free_stalkers": 0}
var claimed_rewards: Dictionary = {}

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

func reset() -> void:
	for key in rep.keys():
		rep[key] = 0
	claimed_rewards.clear()

func to_dict() -> Dictionary:
	return {"rep": rep.duplicate(), "claimed": claimed_rewards.duplicate()}

func from_dict(data: Dictionary) -> void:
	var r = data.get("rep", {})
	if typeof(r) == TYPE_DICTIONARY:
		for k in r.keys():
			if rep.has(k):
				rep[k] = int(r[k])
	var c = data.get("claimed", {})
	if typeof(c) == TYPE_DICTIONARY:
		claimed_rewards = c.duplicate()
