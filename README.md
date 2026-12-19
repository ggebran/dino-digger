# Dino Digger

First-person fossil excavation game for Godot 4.7 (GDScript). Dig tunnels in a
smooth voxel world, uncover bones and gems, sift dirt at camp, buy upgrades,
and rebuild 5 dinosaur skeletons in your museum.

## Run it
1. Open Godot 4.7, click **Import**, pick this folder's `project.godot`.
2. Press **F5** in the editor (or the Play button).

## Controls
WASD move · Shift sprint · Space jump (hold in the air = jetpack)
Left mouse: click to dig, hold to keep digging. All dug dirt goes into the Dirt Tank; when it is full, digging stops until you sift at camp
E interact/collect · Q scanner ping · F headlamp · R return to camp
M or Tab museum guide · H help · F5 quick save · F9 quick load · Esc free mouse

You can dig anywhere inside the boundary fence except protected ground:
buildings, paths, the road, tree roots, boulders and posts. The dig brush
turns blue there and the HUD names the zone.

## Files
| File | What it does |
| --- | --- |
| `scripts/main.gd` | Builds the scene, input map, lighting; routes stations; save/load |
| `scripts/game_data.gd` | Autoload: cash, upgrades, inventory, museum, loot tables |
| `scripts/sfx_manager.gd` | Autoload: procedural 16-bit sound effects |
| `scripts/voxel_world.gd` | Density + material grid for the whole 192 x 192 m map, digging, no-dig zone mask, 432 chunks |
| `scripts/voxel_chunk.gd` | Marching cubes mesh + trimesh collision per 16^3 chunk |
| `scripts/marching_cubes_tables.gd` | Standard marching cubes lookup tables |
| `scripts/player_controller.gd` | Movement, jetpack, digging, interaction, scanner |
| `scripts/fossil_mesh_builder.gd` | Low-poly bone/gem models from primitives |
| `scripts/buried_item.gd` | A buried item + its 60% exposure check |
| `scripts/fossil_spawner.gd` | Scatters items in 3D, scanner query |
| `scripts/surface_hub.gd` | Camp, stations, museum, camp no-dig zones; builds the world/ nodes below |
| `scripts/world/landmarks.gd` | Boundary fence + gate, Expedition Road, truck, quarry rope fence, signposts |
| `scripts/world/nature.gd` | Trees, boulders, lily pond, grass/flowers/reeds that vanish where you dig |
| `scripts/world/wildlife.gd` | Birds, butterflies, rabbits, ducks, fireflies |
| `scripts/world/weather.gd` | Clouds, wind gusts, windsock, pollen, blowing leaves, campfire smoke |
| `scripts/hud_controller.gd` | HUD and the Workbench / Sell / Museum / Help windows |

## Tests
`godot --headless --path . res://tests/smoke_test.tscn` plays the core loop
in code (dig, rock gate, collect, sift, sell, mount, upgrade, save/load) and
prints PASS/FAIL lines.
