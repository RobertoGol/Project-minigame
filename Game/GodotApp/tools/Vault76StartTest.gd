extends SceneTree

## Smoke-тест стартового маршрута: загрузка, безопасный выход, NPC, верстак,
## точка снабжения и удалённая радиационная зона.
## Запуск: godot --headless --path . --script res://tools/Vault76StartTest.gd

var failures := 0

func _check(label: String, condition: bool, detail: String = "") -> void:
	if condition:
		print("[PASS] ", label)
	else:
		failures += 1
		push_error("[FAIL] %s %s" % [label, detail])

func _initialize() -> void:
	await process_frame
	var packed := load("res://scenes/world/Vault76Start.tscn") as PackedScene
	if packed == null or not packed.can_instantiate():
		push_error("[FAIL] Стартовая сцена не загружается")
		quit(1)
		return

	var scene := packed.instantiate()
	root.add_child(scene)
	current_scene = scene
	for _frame in 8:
		await process_frame

	var start: Vector3 = scene.spawn_point()
	var player := scene.get_node_or_null("Player") as Node3D
	_check("Профиль Vault 76 загружен", scene.profile == "vault_start")
	var player_at_exit := player != null and player.global_position.distance_to(start) < 2.0
	_check("Игрок размещён у выхода", player_at_exit)
	_check("C.A.M.P. и гильдейский зал не вторгаются в стартовую зону",
		scene.find_child("CampCore", true, false) == null
		and scene.find_child("GuildHall", true, false) == null)

	var enemies := get_nodes_in_group("enemies")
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

	var quest_ids: Array[String] = []
	for npc in get_nodes_in_group("quest_giver"):
		var npc_id := String(npc.get("npc_id"))
		if npc_id != "": quest_ids.append(npc_id)
	_check("В поселении доступны страж, хозяйка таверны и кузнец",
		quest_ids.has("guard") and quest_ids.has("innkeeper") and quest_ids.has("blacksmith"))

	var has_workbench := false
	for node in get_nodes_in_group("interactable"):
		if node.has_method("craft"):
			has_workbench = true
			_check("Верстак стоит у поселения", (node as Node3D).global_position.distance_to(start) > 30.0)
			break
	_check("Стартовая локация содержит верстак", has_workbench)

	var has_supply_cache := false
	var has_ambush := false
	for event in get_nodes_in_group("world_event"):
		var event_id := String(event.get("event_id"))
		has_supply_cache = has_supply_cache or event_id == "supply_cache"
		has_ambush = has_ambush or event_id == "caravan_ambush"
	_check("В поселении есть спокойная точка снабжения", has_supply_cache)
	_check("У выхода нет внезапной засады", not has_ambush)

	var anomaly_is_remote := true
	for anomaly in get_nodes_in_group("anomaly"):
		if anomaly is Node3D and (anomaly as Node3D).global_position.distance_to(start) < 40.0:
			anomaly_is_remote = false
	_check("Радиационная зона удалена от выхода", anomaly_is_remote)

	print("Vault 76 start test: %d failures" % failures)
	quit(1 if failures > 0 else 0)
