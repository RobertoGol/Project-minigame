extends Node

## Голод, жажда и радиация — один тик в секунду, а не 30/60 в секунду.
## Пока игра на паузе или идёт экран меню, тик пропускается.

@export var hunger_rate: float = 0.30
@export var thirst_rate: float = 0.42
@export var starvation_dps: float = 1.2
@export var rad_zone_dps: float = 0.6

var in_rad_zone: bool = false
var rad_zone_strength: float = 0.0
var _ui_accum: float = 0.0

func _ready() -> void:
	set_process(false)
	# Периодический таймер вместо _process: 1 тик/сек.
	var timer := Timer.new()
	timer.name = "SurvivalTimer"
	timer.wait_time = 1.0
	timer.autostart = true
	timer.timeout.connect(_tick)
	add_child(timer)

func _tick() -> void:
	var tree := get_tree()
	if tree == null or tree.paused:
		return
	# Кухня гильдии (Нянта) экономит провизию на 15%.
	var guild := get_node_or_null("/root/GuildManager")
	var save := 0.0
	if guild and guild.has_method("building_bonus"):
		save = guild.building_bonus("food_save")
	GameState.hunger = maxf(0.0, GameState.hunger - hunger_rate * (1.0 - save))
	GameState.thirst = maxf(0.0, GameState.thirst - thirst_rate * (1.0 - save))

	if in_rad_zone:
		GameState.add_rads(rad_zone_strength)

	var starving := GameState.hunger <= 0.0 or GameState.thirst <= 0.0
	if starving:
		GameState.hp = maxf(1.0, GameState.hp - starvation_dps)
	if GameState.hp > GameState.effective_max_hp():
		GameState.hp = GameState.effective_max_hp()

	if starving or in_rad_zone:
		GameState.emit_signal("stats_updated")
	else:
		# Раз в 4 секунды обновляем только индикаторы запасов, не весь HUD.
		_ui_accum += 1.0
		if _ui_accum >= 4.0:
			_ui_accum = 0.0
			GameState.emit_signal("stats_updated")

## Для тестов: прогнать n секунд выживания мгновенно.
func simulate(seconds: float) -> void:
	var steps := maxi(1, int(seconds))
	for i in steps:
		_tick()

func set_rad_zone(active: bool, strength: float = 0.6) -> void:
	in_rad_zone = active
	rad_zone_strength = maxf(0.0, strength)
