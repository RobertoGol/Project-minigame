extends Area3D

## Костёр: отдых (лагерный бафф «Отдохнувший»), лечение и заряд сверхнавыка.

func _ready() -> void:
	add_to_group("interactable")

func interact(_player: Node3D) -> void:
	GameState.heal(25.0)
	ProfessionManager.apply_camp_rest(60.0)
	ProfessionManager.add_overskill_charge(20.0)
	AudioDirector.play("ui")
	GameState.log_msg("Вы отдохнули у костра: +25 HP, +10% опыта на минуту.")
