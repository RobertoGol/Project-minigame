extends RefCounted

## Runtime loader for generated Sculta GLB assets. Keeping this registry small
## makes it easy to replace or add models without coupling gameplay scripts to
## importer details.

const MODEL_PATHS := {
	"loot_crate": "res://assets/models/sculta/loot_crate.glb",
	"camp_wall": "res://assets/models/sculta/camp_wall.glb",
	"camp_turret": "res://assets/models/sculta/camp_turret.glb",
	"camp_purifier": "res://assets/models/sculta/camp_purifier.glb",
	"camp_lamp": "res://assets/models/sculta/camp_lamp.glb",
	"workbench": "res://assets/models/sculta/workbench.glb",
	"campfire": "res://assets/models/sculta/campfire.glb",
	"camp_core": "res://assets/models/sculta/camp_core.glb",
	"vehicle_caravan": "res://assets/models/sculta/vehicle_caravan.glb",
	"vehicle_heli": "res://assets/models/sculta/vehicle_heli.glb",
	"quest_npc": "res://assets/models/sculta/quest_npc.glb",
	"trader_stall": "res://assets/models/sculta/trader_stall.glb",
	"enemy_scorched": "res://assets/models/sculta/enemy_scorched.glb",
	"enemy_hound": "res://assets/models/sculta/enemy_hound.glb",
	"enemy_supermutant": "res://assets/models/sculta/enemy_supermutant.glb",
	"enemy_behemoth": "res://assets/models/sculta/enemy_behemoth.glb",
	"enemy_golem": "res://assets/models/sculta/enemy_golem.glb",
	"enemy_griffin": "res://assets/models/sculta/enemy_griffin.glb",
	"enemy_assassin": "res://assets/models/sculta/enemy_assassin.glb",
}

static func make_model(model_id: String) -> Node3D:
	var path := String(MODEL_PATHS.get(model_id, ""))
	if path.is_empty():
		push_warning("ScultaModels: unknown model '%s'." % model_id)
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		push_warning("ScultaModels: model could not be loaded: %s" % path)
		return null
	var instance := packed.instantiate() as Node3D
	if instance == null:
		push_warning("ScultaModels: model root is not Node3D: %s" % path)
		return null
	instance.name = "Sculta_%s" % model_id
	return instance
