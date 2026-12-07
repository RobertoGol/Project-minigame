extends Node

@export var hunger_rate: float = 0.35
@export var thirst_rate: float = 0.5

func _process(delta: float) -> void:
	GameState.hunger = maxf(0.0, GameState.hunger - hunger_rate * delta)
	GameState.thirst = maxf(0.0, GameState.thirst - thirst_rate * delta)

	if GameState.hunger <= 0.0 or GameState.thirst <= 0.0:
		GameState.hp = maxf(1.0, GameState.hp - 1.5 * delta)
		GameState.emit_signal("stats_updated")

	var effective_max_hp: float = GameState.effective_max_hp()
	if GameState.hp > effective_max_hp:
		GameState.hp = effective_max_hp
