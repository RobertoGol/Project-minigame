# Sculta-generated game models

This folder contains only finished GLB game assets. Sculta authoring sources and tools are kept outside the game repository; only exported models needed at runtime belong here.

| Model ID | GLB | Used for |
| --- | --- | --- |
| `loot_crate` | `loot_crate.glb` | Loot drops |
| `camp_wall` | `camp_wall.glb` | C.A.M.P. barricade |
| `camp_turret` | `camp_turret.glb` | C.A.M.P. turret (upper parts are attached to the rotating gameplay pivot) |
| `camp_purifier` | `camp_purifier.glb` | Water purifier |
| `camp_lamp` | `camp_lamp.glb` | Camp floodlight |
| `workbench` | `workbench.glb` | Crafting station |
| `campfire` | `campfire.glb` | Rest/safe-zone marker |
| `camp_core` | `camp_core.glb` | C.A.M.P. reactor core |
| `vehicle_caravan` | `vehicle_caravan.glb` | Drivable ground vehicle body (wheels remain animated in Godot) |
| `vehicle_heli` | `vehicle_heli.glb` | Helicopter hull (rotor remains animated in Godot) |
| `quest_npc` | `quest_npc.glb` | Customizable quest-giver body (sleeves/arms stay animated in Godot) |
| `trader_stall` | `trader_stall.glb` | Merchant, counter, stock and lantern |
| `enemy_scorched` | `enemy_scorched.glb` | Scorched humanoid |
| `enemy_hound` | `enemy_hound.glb` | Four-legged mutant |
| `enemy_supermutant` | `enemy_supermutant.glb` | Supermutant bruiser |
| `enemy_behemoth` | `enemy_behemoth.glb` | Giant raid boss |
| `enemy_golem` | `enemy_golem.glb` | Basalt golem with glowing core |
| `enemy_griffin` | `enemy_griffin.glb` | Flying griffin |
| `enemy_assassin` | `enemy_assassin.glb` | Hooded assassin |

Models are authored in meters, with local Z as the up axis; Sculta converts GLB output to glTF's Y-up convention. Authoring files and export tooling are maintained separately from this repository. Export the required model outside the game checkout, then copy only the resulting `.glb` into this folder. `--strict` checks mesh invariants; add `--critique` to inspect assembly-level lint warnings. Preview images and authoring sources do not belong in the game asset folder.
