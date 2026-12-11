# Sculta-generated game models

This folder contains project-authored Sculta-Pipe source files and their exported GLB assets. It does **not** contain the Sculta engine or its source/binaries; the engine remains in the separate `H:\Project\sculta` checkout or is run through `npx`.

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

Models are authored in meters, with local Z as the up axis; Sculta converts GLB output to glTF's Y-up convention. Export a model from the Godot project directory with:

```powershell
npx -y sculta-3d eval --strict --scene --out assets/models/sculta/loot_crate.glb assets/models/sculta/loot_crate.sculta
```

Use the matching file stem for other models. `--strict` checks mesh invariants. Add `--critique` to inspect assembly-level lint warnings; expected overlaps between separate bolts, planks, housings, and fittings are intentional. Preview PNGs are generated on demand and are not kept in the game assets folder.
