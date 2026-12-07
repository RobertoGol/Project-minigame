extends Area3D

## Подбираемый лут: хлам, патроны, вода, еда, стимуляторы.

@export var scrap_amount: int = 4
@export var ammo_amount: int = 6
@export var bonus_item: String = ""
@export var bonus_amount: int = 1

func _ready() -> void:
	add_to_group("interactable")

func interact(_player: Node3D) -> void:
	if scrap_amount > 0:
		GameState.add_item("scrap", scrap_amount)
	if ammo_amount > 0:
		GameState.add_item("ammo", ammo_amount)
	if bonus_item != "" and bonus_amount > 0:
		GameState.add_item(bonus_item, bonus_amount)
	GameState.log_msg("Лут: +%d хлама, +%d патронов%s" % [scrap_amount, ammo_amount,
		"" if bonus_item == "" else ", +%d %s" % [bonus_amount, bonus_item]])
	AudioDirector.play("loot")
	FactionManager.add_rep("free_stalkers", 1)
	queue_free()
