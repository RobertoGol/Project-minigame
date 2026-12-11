extends Node

const EnemyScript := preload("res://scenes/enemies/Enemy.gd")

## Smoke-тест стартового маршрута: загрузка, безопасный выход, NPC, верстак,
## точка снабжения и удалённая радиационная зона.
## Запуск из каталога проекта: ./tools/run_tests.sh vault

var failures := 0

func _check(label: String, condition: bool, detail: String = "") -> void:
	if condition:
		print("[PASS] ", label)
	else:
		failures += 1
		push_error("[FAIL] %s %s" % [label, detail])

func _waypoint_tracks_node(node: Node) -> bool:
	if not (node is Node3D):
		return false
	var target := node as Node3D
	var original := target.global_position
	target.global_position = original + Vector3(1.25, 0.0, -0.75)
	var waypoint: Dictionary = QuestManager.current_waypoint()
	var position: Vector2 = waypoint.get("position", Vector2.INF)
	var follows := is_equal_approx(position.x, target.global_position.x) \
		and is_equal_approx(position.y, target.global_position.z)
	target.global_position = original
	return follows

func _ready() -> void:
	await get_tree().process_frame
	QuestManager.reset()
	GuildManager.reset()
	GameState.inventory["scrap"] = 20
	GameState.inventory["ammo"] = 40
	var packed := load("res://scenes/world/Vault76Start.tscn") as PackedScene
	if packed == null or not packed.can_instantiate():
		push_error("[FAIL] Стартовая сцена не загружается")
		get_tree().quit(1)
		return

	var scene := packed.instantiate()
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	for _frame in 8:
		await get_tree().process_frame

	var start: Vector3 = scene.spawn_point()
	var player := scene.get_node_or_null("Player") as Node3D
	_check("Профиль Vault 76 загружен", scene.profile == "vault_start")
	var player_at_exit := player != null and player.global_position.distance_to(start) < 2.0
	_check("Игрок размещён у выхода", player_at_exit)
	var hud := get_tree().get_first_node_in_group("hud")
	var squad_hud_2d := hud is CanvasLayer and \
		hud.find_child("SquadHud2D", true, false) is PanelContainer
	var target_hud_2d := hud is CanvasLayer and \
		hud.find_child("TargetHud2D", true, false) is PanelContainer
	_check("HUD отряда и цели — 2D-интерфейс поверх 3D-сцены",
		squad_hud_2d and target_hud_2d)
	var scribe := get_tree().get_first_node_in_group("companion")
	var order_preserves_hp := false
	if scribe != null:
		var max_scribe_hp := float(scribe.get("max_hp"))
		scribe.set("hp", max_scribe_hp * 0.55)
		GuildManager.squad_vitals.erase("scribe")
		GuildManager.set_squad_order("scribe", "hold")
		order_preserves_hp = is_equal_approx(float(scribe.get("hp")), max_scribe_hp * 0.55)
		GuildManager._record_squad_vitals("scribe", 0.55, false)
	var order_applied := scribe != null and GuildManager.set_squad_order("scribe", "hold") \
		and String(scribe.get("command_mode")) == "hold"
	GuildManager._record_squad_vitals("scribe", 0.35, false)
	var saved_orders: Dictionary = GuildManager.to_dict()
	GuildManager.set_squad_order("scribe", "passive")
	GuildManager._record_squad_vitals("scribe", 1.0, false)
	GuildManager.from_dict(saved_orders)
	var order_restored := scribe != null and String(scribe.get("command_mode")) == "hold"
	var vitals_restored := scribe != null and is_equal_approx(
		float(scribe.get("hp")) / float(scribe.get("max_hp")), 0.35)
	var zero_hp_forces_down := false
	if scribe != null:
		var invalid_vitals_state: Dictionary = saved_orders.duplicate(true)
		var invalid_vitals: Dictionary = invalid_vitals_state["squad_vitals"]
		invalid_vitals["scribe"] = {"hp_ratio": 0.0, "down": false}
		GuildManager.from_dict(invalid_vitals_state)
		zero_hp_forces_down = bool(scribe.get("down")) and float(scribe.get("hp")) == 0.0
		GuildManager.from_dict(saved_orders)
	var legacy_vitals_reset := false
	if scribe != null:
		var legacy_guild_state := saved_orders.duplicate(true)
		legacy_guild_state.erase("squad_vitals")
		GuildManager.from_dict(legacy_guild_state)
		legacy_vitals_reset = (
			is_equal_approx(float(scribe.get("hp")), float(scribe.get("max_hp")))
			and not bool(scribe.get("down")))
		GuildManager.from_dict(saved_orders)
	GuildManager._record_squad_vitals("scribe", 1.0, false)
	if scribe != null:
		scribe.call("restore_squad_vitals", {"hp_ratio": 1.0, "down": false})
	GuildManager.set_squad_order("scribe", "follow")
	_check("Напарник исполняет тактический приказ и сохраняет его в гильдии",
		order_applied and order_restored)
	_check("Смена приказа не восстанавливает HP без сохранённого состояния",
		order_preserves_hp)
	_check("Ранение напарника восстанавливается из сохранения", vitals_restored)
	_check("Сейв с нулём HP не оставляет спутника живым", zero_hp_forces_down)
	_check("Старый сейв без HP отряда не сохраняет случайное ранение",
		legacy_vitals_reset)
	var allies := get_tree().get_nodes_in_group("ally")
	var ally_order_applied := not allies.is_empty() \
		and GuildManager.set_squad_order("nyanta", "passive") \
		and String(allies[0].get("command_mode")) == "passive"
	var saved_ally_orders: Dictionary = GuildManager.to_dict()
	GuildManager.set_squad_order("nyanta", "follow")
	GuildManager.from_dict(saved_ally_orders)
	var ally_order_persisted := not allies.is_empty() and (
		String(allies[0].get("command_mode")) == "passive")
	GuildManager.set_squad_order("nyanta", "follow")
	_check("Союзник принимает и сохраняет отдельный приказ",
		ally_order_applied and ally_order_persisted)
	var ally_zero_hp_downed := false
	if not allies.is_empty():
		var ally: Node = allies[0]
		var previous_ratio := float(ally.get("hp")) / maxf(1.0, float(ally.get("max_hp")))
		var was_down := bool(ally.get("down"))
		ally.call("restore_squad_vitals", {"hp_ratio": 0.0, "down": false})
		ally_zero_hp_downed = bool(ally.get("down")) and float(ally.get("hp")) == 0.0
		ally.call("restore_squad_vitals", {"hp_ratio": previous_ratio, "down": was_down})
		GuildManager._record_squad_vitals(String(ally.get("ally_id")), previous_ratio, was_down)
	_check("Союзник с нулём HP корректно восстанавливается павшим",
		ally_zero_hp_downed)
	var formation_spread := false
	if scribe != null and not allies.is_empty():
		var scribe_slot: Vector3 = scribe.call("_formation_position")
		var ally_slot: Vector3 = allies[0].call("_formation_position")
		formation_spread = scribe_slot.distance_to(ally_slot) > 0.5
	_check("Писец и союзник занимают разные места 3D-строя", formation_spread)
	var squad_status_available := scribe != null and not allies.is_empty() \
		and scribe.has_method("squad_status_text") \
		and allies[0].has_method("squad_status_text") \
		and String(scribe.call("squad_status_text")) != "" \
		and String(allies[0].call("squad_status_text")) != ""
	_check("Спутники предоставляют 2D HUD состояние своих способностей",
		squad_status_available)
	var ally_gear_attached := not allies.is_empty()
	for ally in allies:
		var left_hand := ally.get("_arm_left") as Node3D
		var right_hand := ally.get("_arm_right") as Node3D
		var gear_on_hand := (
			(left_hand != null and left_hand.get_child_count() > 1)
			or (right_hand != null and right_hand.get_child_count() > 1))
		ally_gear_attached = ally_gear_attached and gear_on_hand
	_check("Оружие и щиты союзников связаны с процедурной анимацией рук",
		ally_gear_attached)
	var cooldown_ratio_works := false
	if scribe != null and scribe.has_method("squad_ability_cooldown_ratio"):
		var saved_cooldown := float(scribe.get("_fire_cd"))
		scribe.set("_fire_cd", float(scribe.get("fire_interval")) * 0.5)
		cooldown_ratio_works = is_equal_approx(
			float(scribe.call("squad_ability_cooldown_ratio")), 0.5)
		scribe.set("_fire_cd", saved_cooldown)
	_check("Перезарядка способности спутника нормализуется для шкалы HUD",
		cooldown_ratio_works)
	var cooldown_meter_present := false
	if hud != null:
		hud.call("_update_squad_hud")
		var hud_rows: Dictionary = hud.get("squad_rows")
		var scribe_row: Dictionary = hud_rows.get("scribe", {})
		cooldown_meter_present = scribe_row.get("cooldown") is ProgressBar
	_check("Кулдаун отряда отображается отдельной полосой в 2D HUD",
		cooldown_meter_present)
	var cooldown_meter_tracks := false
	if hud != null and scribe != null and cooldown_meter_present:
		var saved_meter_cooldown := float(scribe.get("_fire_cd"))
		scribe.set("_fire_cd", float(scribe.get("fire_interval")) * 0.5)
		hud.call("_update_squad_hud")
		var rows: Dictionary = hud.get("squad_rows")
		var row: Dictionary = rows.get("scribe", {})
		var cooldown_bar := row.get("cooldown") as ProgressBar
		cooldown_meter_tracks = cooldown_bar != null and is_equal_approx(
			cooldown_bar.value, 50.0)
		scribe.set("_fire_cd", saved_meter_cooldown)
		hud.call("_update_squad_hud")
	_check("Шкала кулдауна обновляет остаток перезарядки", cooldown_meter_tracks)
	var passive_meter_hidden := false
	if hud != null and scribe != null and cooldown_meter_present:
		GuildManager.set_squad_order("scribe", "passive")
		hud.call("_update_squad_hud")
		var passive_rows: Dictionary = hud.get("squad_rows")
		var passive_row: Dictionary = passive_rows.get("scribe", {})
		var passive_bar := passive_row.get("cooldown") as ProgressBar
		passive_meter_hidden = passive_bar != null and not passive_bar.visible
		GuildManager.set_squad_order("scribe", "follow")
		hud.call("_update_squad_hud")
	_check("Пассивный приказ скрывает шкалу неиспользуемой способности",
		passive_meter_hidden)
	_check("C.A.M.P. и гильдейский зал не вторгаются в стартовую зону",
		scene.find_child("CampCore", true, false) == null
		and scene.find_child("GuildHall", true, false) == null)

	var enemies := get_tree().get_nodes_in_group("enemies")
	var tank_taunt_works := false
	if not allies.is_empty():
		var taunt_probe := EnemyScript.new()
		taunt_probe.taunt(allies[0], 2.0)
		tank_taunt_works = taunt_probe.get("_taunt_target") == allies[0] \
			and float(taunt_probe.get("_taunt_time")) > 0.0
		taunt_probe.free()
	_check("Враг поддерживает провокацию защитника отряда", tank_taunt_works)
	var ally_intercepts_when_scribe_down := false
	if scribe != null and not allies.is_empty():
		var scribe_was_down := bool(scribe.get("down"))
		scribe.set("down", true)
		var intercept_probe := EnemyScript.new()
		get_tree().root.add_child(intercept_probe)
		intercept_probe.global_position = (allies[0] as Node3D).global_position
		var picked_interceptor := intercept_probe.call("_find_intercept_target") as Node3D
		ally_intercepts_when_scribe_down = picked_interceptor == allies[0]
		intercept_probe.free()
		scribe.set("down", scribe_was_down)
	_check("Живой союзник может перехватить агро, если Писец пал",
		ally_intercepts_when_scribe_down)
	var enemy_has_world_hp_label := false
	for enemy in enemies:
		if not enemy.find_children("*", "Label3D", true, false).is_empty():
			enemy_has_world_hp_label = true
	_check("Полосы HP врагов отображаются экранным 2D HUD, не 3D-лейблами",
		not enemy_has_world_hp_label)
	var safe_spawns := true
	var novice_roster := true
	for enemy in enemies:
		if enemy is Node3D and (enemy as Node3D).global_position.distance_to(start) < 27.0:
			safe_spawns = false
		if String(enemy.get("enemy_id")) not in ["scorched", "hound"]:
			novice_roster = false
	_check("Хватает врагов для стартового и сторожевого заданий",
		enemies.size() >= 5, "enemies=%d" % enemies.size())
	_check("В стартовой зоне только простые типы врагов", novice_roster)
	_check("Все стартовые враги удалены от выхода", safe_spawns, "enemies=%d" % enemies.size())
	var enemy_target := QuestManager._resolve_quest_target("nearest_enemy")
	_check("Навигация выбирает живого противника как цель охоты", enemy_target != null)

	var quest_ids: Array[String] = []
	var guard: Node = null
	var innkeeper: Node = null
	var npc_3d_visuals := true
	var npc_gestures_ready := true
	var npc_props_follow_hands := true
	for npc in get_tree().get_nodes_in_group("quest_giver"):
		var npc_id := String(npc.get("npc_id"))
		if npc_id != "": quest_ids.append(npc_id)
		npc_3d_visuals = npc_3d_visuals and npc.find_child("Visual", false, false) is Node3D
		npc_gestures_ready = npc_gestures_ready and (
			npc.get("_arm_left") is Node3D
			and npc.get("_arm_right") is Node3D)
		var prop_hand := npc.get("_arm_right") as Node3D
		npc_props_follow_hands = npc_props_follow_hands and (
			prop_hand != null and prop_hand.get_child_count() > 1)
		if npc_id == "guard": guard = npc
		if npc_id == "innkeeper": innkeeper = npc
	_check("Квестовые жители собраны как отдельные 3D-персонажи", npc_3d_visuals)
	_check("У 3D-NPC есть процедурно анимируемые руки для приветствия",
		npc_gestures_ready)
	_check("Профессии держат свои предметы в правой руке",
		npc_props_follow_hands)
	_check("В поселении доступны страж, хозяйка таверны и кузнец",
		quest_ids.has("guard") and quest_ids.has("innkeeper") and quest_ids.has("blacksmith"))
	var quest_prompt := ""
	if hud != null and innkeeper != null:
		quest_prompt = String(hud.call("_interact_label", innkeeper))
	_check("2D-подсказка различает поручение, которое можно взять",
		quest_prompt.begins_with("Взять поручение"))
	if innkeeper != null and player != null:
		innkeeper.interact(player)
	var innkeeper_accepted := bool(QuestManager._npc_quest_state("innkeeper").get("accepted", false))
	var npc_save: Dictionary = QuestManager.to_dict()
	QuestManager.from_dict(npc_save)
	var innkeeper_state_restored := bool(QuestManager._npc_quest_state(
		"innkeeper").get("accepted", false))
	if innkeeper != null and player != null:
		innkeeper.interact(player)
	var innkeeper_claimed := bool(QuestManager._npc_quest_state("innkeeper").get("claimed", false))
	if innkeeper != null and player != null:
		innkeeper.interact(player)
	var no_duplicate_reward := int(GameState.inventory.get("scrap", 0)) == 8
	_check("Поручение NPC принимается, сохраняется и награда выдаётся один раз",
		innkeeper_accepted and innkeeper_state_restored and innkeeper_claimed
		and no_duplicate_reward)

	var workbench: Node = null
	for node in get_tree().get_nodes_in_group("interactable"):
		if node.has_method("craft"):
			workbench = node
			_check("Верстак стоит у поселения", (node as Node3D).global_position.distance_to(start) > 30.0)
			break
	_check("Стартовая локация содержит верстак", workbench != null)

	var supply_cache: Node = null
	var has_ambush := false
	for event in get_tree().get_nodes_in_group("world_event"):
		var event_id := String(event.get("event_id"))
		if event_id == "supply_cache": supply_cache = event
		has_ambush = has_ambush or event_id == "caravan_ambush"
	_check("В поселении есть спокойная точка снабжения", supply_cache != null)
	_check("У выхода нет внезапной засады", not has_ambush)

	var intro_quest := QuestManager.current_quest()
	var intro_started: bool = intro_quest.get("id", "") == "vault_meet_guard"
	_check("При первом входе активируется цепочка Responders", intro_started)
	_check("Зона контракта имеет читаемое имя для навигации",
		QuestManager.zone_title(String(intro_quest.get("zone", ""))) == "Убежище 76")
	var can_track_side_contract: bool = QuestManager.track("first_blood") \
		and QuestManager.current_quest().get("id", "") == "first_blood"
	var can_restore_intro_track: bool = QuestManager.track("vault_meet_guard") \
		and QuestManager.current_quest().get("id", "") == "vault_meet_guard"
	var cannot_track_locked_contract: bool = not QuestManager.track("build_camp") \
		and QuestManager.current_quest().get("id", "") == "vault_meet_guard"
	_check("Активные цели переключаются, а закрытый контракт нельзя выбрать",
		can_track_side_contract and can_restore_intro_track and cannot_track_locked_contract)
	var tracked_order: Dictionary = QuestManager.to_dict()
	QuestManager.from_dict(tracked_order)
	_check("Выбранная цель сохраняется в порядке активных заданий",
		QuestManager.current_quest().get("id", "") == "vault_meet_guard")
	_check("GPS-точка сигнала следует за стражем",
		guard != null and _waypoint_tracks_node(guard))
	var intro_not_duplicated := not QuestManager.begin_vault_intro() \
		and QuestManager.active.count("vault_meet_guard") == 1
	_check("Повторный вход не дублирует обучающий контракт", intro_not_duplicated)
	var side_target_selected := QuestManager.track("first_blood")
	if guard != null and player != null:
		guard.interact(player)
	var supply_unlocked := QuestManager.active.has("vault_find_supplies")
	var side_target_preserved: bool = QuestManager.current_quest().get("id", "") == "first_blood"
	_check("Новая цель цепочки открывается, не сбивая выбранный контракт",
		side_target_selected and supply_unlocked and side_target_preserved)
	var supply_selected := QuestManager.track("vault_find_supplies")
	var supply_quest := QuestManager.current_quest()
	var supply_stage: bool = supply_selected and supply_quest.get("id", "") == "vault_find_supplies"
	_check("Можно переключиться на следующий этап цепочки", supply_stage)
	_check("GPS-точка припасов следует за контейнером",
		supply_cache != null and _waypoint_tracks_node(supply_cache))
	if supply_cache != null and player != null:
		supply_cache.interact(player)
	var craft_quest := QuestManager.current_quest()
	var craft_stage: bool = craft_quest.get("id", "") == "vault_craft_ammo"
	_check("Обыск контейнера открывает обучение верстаку", craft_stage)
	_check("GPS-точка верстака следует за ним",
		workbench != null and _waypoint_tracks_node(workbench))
	if workbench != null:
		workbench.craft("ammo")
	var intro_complete: bool = (QuestManager.is_completed("vault_craft_ammo")
		and QuestManager.current_quest().get("id", "") == "first_blood")
	_check("Крафт завершает обучение и возвращает основной контракт", intro_complete)
	var first_blood := QuestManager.current_quest()
	var camp_destination := QuestManager.current_waypoint().is_empty() \
		and QuestManager.zone_title(String(first_blood.get("zone", ""))) == "Лагерь"
	_check("Вне нужной зоны HUD направляет игрока в лагерь",
		first_blood.get("id", "") == "first_blood" and camp_destination)
	var campaign_targets_configured := (
		String(QuestManager.QUESTS["first_blood"].get("target", "")) == "nearest_enemy"
		and String(QuestManager.QUESTS["build_camp"].get("target", "")) == "camp_builder"
		and String(QuestManager.QUESTS["craft_gear"].get("target", "")) == "workbench"
		and String(QuestManager.QUESTS["hold_the_line"].get("target", "")) == "camp_core"
		and String(QuestManager.QUESTS["ghost_signal"].get("target", "")) == "anomaly"
		and String(QuestManager.QUESTS["alpha_hunt"].get("target", "")) == "boss"
		and String(QuestManager.QUESTS["survey_gate"].get("counter", "")) == "location:gate"
		and String(QuestManager.QUESTS["survey_road"].get("zone", "")) == "road")
	_check("Все контракты кампании имеют настроенные типы навигационных целей",
		campaign_targets_configured)
	var saved_quest_state: Dictionary = QuestManager.to_dict()
	QuestManager.from_dict(saved_quest_state)
	QuestManager.from_dict(saved_quest_state)
	_check("Состояние цепочки сохраняется без повторов",
		QuestManager.active.count("first_blood") == 1
		and QuestManager.completed.count("vault_meet_guard") == 1)

	var anomaly_is_remote := true
	for anomaly in get_tree().get_nodes_in_group("anomaly"):
		if anomaly is Node3D and (anomaly as Node3D).global_position.distance_to(start) < 40.0:
			anomaly_is_remote = false
	_check("Радиационная зона удалена от выхода", anomaly_is_remote)

	print("Vault 76 start test: %d failures" % failures)
	get_tree().quit(1 if failures > 0 else 0)
