extends Node

## Рейд «Оборона Акибы» (Log Horizon): 3 волны, финальный босс, таймер,
## награда гильдии. Запускается из гильдейского экрана или по ДЕЙСТВИЮ у
## гилд-холла, поэтому это не отдельная сцена, а контроллер над текущим миром.
##
## Оптимизация: никакого _process — волны двигаются таймерами (1 Гц) и
## сигналом died каждого врага.

signal raid_started
signal raid_wave(number: int, of_total: int)
signal raid_finished(success: bool)

const TOTAL_WAVES := 3
const CORE_DAMAGE_ON_FAILURE := 25.0

var active: bool = false
var wave: int = 0
var alive: int = 0
var time_left: float = 0.0
var director: Node3D = null

var _spawned: Array[Node] = []
var _timer: Timer
var _boss_wave: int = TOTAL_WAVES

func _ready() -> void:
	add_to_group("raid")
	_timer = Timer.new()
	_timer.wait_time = 1.0
	_timer.autostart = false
	_timer.timeout.connect(_tick)
	add_child(_timer)

func start(director_node: Node3D = null) -> bool:
	if active:
		return false
	# Оборона — редкое событие: в начале игры закрыта, потом — не чаще
	# чем раз в 30 минут внутриигрового времени.
	if GuildManager.defense_locked():
		GameState.log_msg("Оборона ещё закрыта: %s." % GuildManager.cooldown_text())
		return false
	var cooldown_left := GuildManager.defense_cooldown_left()
	if cooldown_left > 0.0:
		GameState.log_msg("Оборона недавно была. %s." % GuildManager.cooldown_text())
		return false
	if director_node:
		director = director_node
	if director == null:
		director = get_tree().get_first_node_in_group("camp_defense") as Node3D
	if director == null:
		GameState.log_msg("Рейд проводится в лагере гильдии.")
		return false
	active = true
	wave = 0
	time_left = 240.0
	_spawned.clear()
	_timer.start()
	GuildManager.mark_defense_started()
	GameState.log_msg("РЕЙД «ОБОРОНА АКИБЫ»: %d волны, последняя — босс. 4 минуты!" % TOTAL_WAVES)
	AudioDirector.play("levelup")
	MusicDirector.set_mood("combat")
	raid_started.emit()
	_next_wave()
	return true

func _next_wave() -> void:
	if not active:
		return
	wave += 1
	if wave > TOTAL_WAVES:
		_finish(true)
		return
	var count := 2 + wave
	var enemy_script = load("res://scenes/enemies/Enemy.gd")
	var origin: Vector3 = director.global_position if director else Vector3.ZERO
	var rng := RandomNumberGenerator.new()
	rng.seed = 700 + wave
	for i in count:
		var ang := TAU * float(i) / float(count) + rng.randf_range(-0.3, 0.3)
		var dist := rng.randf_range(16.0, 22.0)
		var enemy = enemy_script.new()
		# 1-я волна — разведка, 2-я вводит грифонов и големов, 3-я — убийц.
		var kinds: Array = ["scorched", "hound", "supermutant"]
		if wave >= 2:
			kinds.append("griffin")
		if wave >= 3:
			kinds.append("assassin")
			kinds.append("golem")
		enemy.set("enemy_id", kinds[(wave * 2 + i) % kinds.size()])
		enemy.position = origin + Vector3(cos(ang) * dist, 0.3, sin(ang) * dist)
		director.add_child(enemy)
		enemy.died.connect(_on_enemy_died)
		_spawned.append(enemy)
	if wave == _boss_wave:
		var boss_script = load("res://scenes/enemies/RaidBoss.gd")
		var boss = boss_script.new()
		boss.name = "RaidBossAki"
		boss.position = origin + Vector3(0, 0.3, 20.0)
		director.add_child(boss)
		boss.died.connect(_on_enemy_died)
		_spawned.append(boss)
		GameState.log_msg("ВОЛНА %d: «Король Убийц» вышел на поле!" % wave)
	else:
		GameState.log_msg("ВОЛНА %d/%d: %d противников." % [wave, TOTAL_WAVES, count])
	alive = count
	raid_wave.emit(wave, TOTAL_WAVES)

func _on_enemy_died(_enemy: Node3D) -> void:
	if not active:
		return
	alive = maxi(0, alive - 1)
	if alive <= 0:
		# Небольшая пауза между волнами, без бага с мертвым деревом.
		await get_tree().create_timer(1.8).timeout
		if active and is_inside_tree():
			_next_wave()

func _tick() -> void:
	if not active:
		return
	time_left -= 1.0
	if time_left <= 0.0:
		GameState.log_msg("Время вышло: защитники Акибы отступили.")
		_finish(false)
	elif int(time_left) % 30 == 0:
		GameState.log_msg("Рейд: %d сек до конца." % int(time_left))

func _finish(success: bool) -> void:
	if not active:
		return
	active = false
	_timer.stop()
	if success:
		var xp_gain := 250 + GuildManager.level * 60
		GuildManager.add_xp(xp_gain)
		GuildManager.collect_income()
		GameState.add_gold(180)
		GameState.add_item("stimpak", 2)
		FactionManager.add_rep("round_table", 60)
		QuestManager.register_wave()
		StatsManager.register_kill(true)
		GameState.log_msg("РЕЙД ПРОЙДЕН: «Оборона Акибы»! Гильдия получила %d опыта." % xp_gain)
		ChronicleManager.log_event("first_raid", "Отбита «Оборона Акибы».")
		AudioDirector.play("levelup")
	else:
		GuildManager.add_xp(60)
		var core := get_tree().get_first_node_in_group("camp_core")
		if core and core.has_method("damage_core"):
			core.damage_core(CORE_DAMAGE_ON_FAILURE)
		GameState.log_msg("Рейд провален — ядро потеряло 25% прочности, гильдия получила опыт.")
	MusicDirector.set_mood("road")
	raid_finished.emit(success)
	cleanup()

func cleanup() -> void:
	for node in _spawned:
		if is_instance_valid(node) and not node.is_queued_for_deletion():
			node.queue_free()
	_spawned.clear()
	alive = 0

func time_text() -> String:
	return "%d:%02d" % [int(maxf(0.0, time_left)) / 60, int(maxf(0.0, time_left)) % 60]
