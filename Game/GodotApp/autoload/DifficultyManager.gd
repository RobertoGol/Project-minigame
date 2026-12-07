extends Node

## Сложность мира: 4 уровня, выбираются при создании персонажа и меняются
## в настройках. Раньше «сложности» не было вовсе — все играли на одном.
##
## Уровень влияет на HP/урон/число врагов и награды, а ещё мягко растёт сам:
## каждый 5-й уровень игрока добавляет 1 ступень «давления» (не больше +3),
## чтобы к середине игры не было скучно, но и не было нечестно.

signal difficulty_changed

const LEVELS := {
	"wanderer": {
		"name": "Странник", "desc": "Для знакомства с миром. Враги слабее, награды скромнее.",
		"hp": 0.8, "dmg": 0.7, "count": 0.8, "reward": 0.9, "permadeath": false,
	},
	"adventurer": {
		"name": "Приключенец", "desc": "Сбалансированный мир — как задумано.",
		"hp": 1.0, "dmg": 1.0, "count": 1.0, "reward": 1.0, "permadeath": false,
	},
	"raider": {
		"name": "Рейдер", "desc": "Враги крепче и злее, но и добыча весомее.",
		"hp": 1.3, "dmg": 1.25, "count": 1.15, "reward": 1.2, "permadeath": false,
	},
	"elder_tale": {
		"name": "Сказание Elder Tail", "desc": "Смерть отбрасывает к последнему костру без части добычи.",
		"hp": 1.6, "dmg": 1.5, "count": 1.3, "reward": 1.45, "permadeath": true,
	},
}

const ORDER := ["wanderer", "adventurer", "raider", "elder_tale"]

var level_id: String = "adventurer"

## «Давление» растёт от уровня игрока: +1 ступень за каждые 5 уровней, максимум 3.
func pressure() -> int:
	return clampi(int((GameState.level - 1) / 5), 0, 3)

func data() -> Dictionary:
	return LEVELS.get(level_id, LEVELS["adventurer"])

func set_level(id: String) -> bool:
	if not LEVELS.has(id) or id == level_id:
		return false
	level_id = id
	GameState.log_msg("Сложность: %s." % String(LEVELS[id]["name"]))
	difficulty_changed.emit()
	return true

func next_level() -> String:
	var idx := ORDER.find(level_id)
	return ORDER[(idx + 1) % ORDER.size()]

func cycle() -> void:
	set_level(next_level())

func enemy_hp_mult() -> float:
	return float(data()["hp"]) * (1.0 + 0.08 * float(pressure()))

func enemy_damage_mult() -> float:
	return float(data()["dmg"]) * (1.0 + 0.06 * float(pressure()))

func enemy_count_mult() -> float:
	return float(data()["count"])

func reward_mult() -> float:
	return float(data()["reward"])

## «Сказание Elder Tail»: смерть дороже, добыча частично теряется.
func is_harsh() -> bool:
	return bool(data().get("permadeath", false))

func label() -> String:
	return "%s · давление +%d" % [String(data()["name"]), pressure()]

func to_dict() -> Dictionary:
	return {"level_id": level_id}

func from_dict(data_in: Dictionary) -> void:
	var id := String(data_in.get("level_id", "adventurer"))
	level_id = id if LEVELS.has(id) else "adventurer"

func reset() -> void:
	level_id = "adventurer"
