---
name: map-inspection
description: Use when a BELOW Roblox map changes, something is in the wrong place, a player gets stuck or can't reach something, or a new map is added.
---
# Checking maps

- `maps/source/*.rbxmx` came out of the browser game. `build.luau` turns them into `maps/*.rbxm`. Change `build.luau`, never the results.
- Run `.bin/lune run build.luau && .bin/rojo build default.project.json -o BELOW.rbxl && .bin/lune run tools/map.luau BELOW.rbxl`.
- `tools/map.luau` checks: everything is there, anchored and a sane size; spawns have floor and room; you can walk to every gun, perk, box, bench and room; players can't get where the monsters wait.
- New map or new kind of marker: add it to `NEED`, `PROMPTS` and `REACH` at the top of that file.
- Each map has Walls, FurnitureBlocks, Lamps, Doors, Gates, Signs, Markers, Zones. A marker's front faces the way the thing faces. Attributes: `Price`, `Card`, `Boards`, `Gun`, `Perk`, `Kind`, `Room`, `Number`.
- To look at one thing, write a five-line Lune script that prints it. Don't read the map files: they're huge.
- It works on one floor and straight-up walls. It can't see ugly, dark, or boring.
