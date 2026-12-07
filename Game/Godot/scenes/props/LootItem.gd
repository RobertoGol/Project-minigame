extends Area3D

@export var scrap_amount: int = 4
@export var ammo_amount: int = 8

func _ready() -> void:
	add_to_group("interactable")

func interact(_player: Node3D) -> void:
	GameState.inventory["scrap"] += scrap_amount
	GameState.inventory["ammo"] += ammo_amount
	GameState.log_msg("Подобрано: +%d хлама, +%d патронов" % [scrap_amount, ammo_amount])
	queue_free()
