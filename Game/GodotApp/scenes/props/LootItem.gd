extends Area3D

## Подбираемый лут: хлам, патроны, вода, еда, стимуляторы.

@export var scrap_amount: int = 4
@export var ammo_amount: int = 6
@export var bonus_item: String = ""
@export var bonus_amount: int = 1

const WB := preload("res://core/WorldBuilder.gd")
const ScultaModels := preload("res://core/ScultaModels.gd")

func _ready() -> void:
	add_to_group("interactable")
	WB.placement_box(self, Vector3(0.65, 0.65, 0.65), Vector3(0, -0.1, 0))
	if get_node_or_null("CollisionShape3D") == null:
		var cs := CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.0, 1.0, 1.0)
		cs.shape = shape
		add_child(cs)
	# Loot can be instanced from a scene or created at runtime; do not infer
	# visual presence from child_count because placement/collision nodes vary.
	if get_node_or_null("LootCrateVisual") == null:
		var crate_visual := ScultaModels.make_model("loot_crate")
		if crate_visual:
			crate_visual.name = "LootCrateVisual"
			crate_visual.position = Vector3(0, -0.3, 0)
			add_child(crate_visual)
		else:
			var crate := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(0.55, 0.45, 0.55)
			crate.mesh = mesh
			crate.name = "LootCrateVisual"
			crate.position = Vector3(0, -0.1, 0)
			crate.material_override = WB.mat(Color(0.52, 0.42, 0.24))
			add_child(crate)

func interact(_player: Node3D) -> void:
	# Перки «Разборщик»/«Старатель» добавляют ресурсы в каждый ящик.
	var scrap_extra := int(PerkManager.bonus("scrap_loot"))
	var ammo_extra := int(PerkManager.bonus("ammo_loot"))
	if scrap_amount > 0 or scrap_extra > 0:
		scrap_amount = int(round(float(scrap_amount) * ProgressManager.loot_mult()))
	GameState.add_item("scrap", scrap_amount + scrap_extra)
	if ammo_amount > 0 or ammo_extra > 0:
		GameState.add_item("ammo", ammo_amount + ammo_extra)
	var scrap_mult := 1.0 + FactionManager.bonus("scrap_mult") \
		+ ProfessionManager.spec_value("loot")
	if scrap_mult > 1.0:
		var bonus_scrap := int(round(float(scrap_amount) * (scrap_mult - 1.0)))
		GameState.add_item("scrap", bonus_scrap)
		scrap_amount += bonus_scrap
	scrap_amount += scrap_extra
	ammo_amount += ammo_extra
	if bonus_item != "" and bonus_amount > 0:
		# Перк «Взломщик»: электроника из ящиков приходит с надбавкой.
		if bonus_item == "circuits":
			bonus_amount += int(ceil(float(bonus_amount) * PerkManager.bonus("circuits")))
		GameState.add_item(bonus_item, bonus_amount)
	GameState.log_msg("Лут: +%d хлама, +%d патронов%s" % [scrap_amount, ammo_amount,
		"" if bonus_item == "" else ", +%d %s" % [bonus_amount, bonus_item]])
	AudioDirector.play("loot")
	FactionManager.add_rep("free_stalkers", 1)
	queue_free()
