extends Area3D

func _ready() -> void:
	add_to_group("interactable")

func interact(_player: Node3D) -> void:
	if GameState.inventory["scrap"] >= 5:
		GameState.inventory["scrap"] -= 5
		GameState.inventory["stimpak"] += 1
		GameState.inventory["ammo"] += 15
		GameState.log_msg("Верстак C.A.M.P. (%s): созданы 1 Стимпак и 15 патронов!" % GameState.sub_class)
	else:
		GameState.log_msg("Верстак C.A.M.P.: нужно минимум 5 хлама для крафта.")
