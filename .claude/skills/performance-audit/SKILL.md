---
name: performance-audit
description: Use when BELOW on Roblox lags, before adding many models, lights or monsters, or when asked how heavy the game is, especially on phones.
---
# Keeping it fast on phones

Budgets to aim for (ours, not Roblox's. Change them when a real phone says so):

| Thing | Limit |
|---|---|
| Lamps with shadows | 0. Only the flashlight casts shadows |
| Parts per map | 5,500 |
| Monsters alive | 14, sharing one path map, drawn on each device |
| Work every frame | no loops over the whole map. Tag things and keep a list |

1. Without Studio you can only count: `tools/map.luau` prints things, solid parts and lights per map. Search `RenderStepped`, `Heartbeat`, `GetDescendants` and `while` in `src` for work that grows with the map.
2. With Studio connected, use Roblox's `rbx-perf-profiling` and `rbx-scene-analysis` skills.
3. Say which numbers were counted and which were measured, and on what device. A count is not a frame rate.
4. Details: `references/performance.md`, only when something is actually slow.
