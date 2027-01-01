---
name: roblox-dev
description: Use when writing or changing any Luau in src/, adding a mechanic, control, screen, sound, monster or model to BELOW for Roblox.
---
# Writing code for BELOW

1. Find the file in the map in CLAUDE.md. Read only that file and `src/Config.luau`.
2. Numbers go in `src/Config.luau`. Browser-game metres x 3.6 = studs.
3. Pick the side:
   - **Movement, guns, monsters, anything a player can feel lag in:** a group in `src/sim`, run by both sides.
   - **Health, money, loot, rounds:** the server decides. `Life.hurt` and `Life.raise` are the pattern.
   - **Looks, sound, screen:** `src/client`. It reads attributes and never changes the game.
4. Write a test in `tests/logic` for the rule first, then the code, then `python3 tools/ci.py`.

## Inside src/sim (Server Authority: the server re-runs every step, and devices rewind and replay)
- Anything that changes lives in an attribute on the HumanoidRootPart. A Luau variable doesn't rewind. Never put it on the Player.
- Use `time()`. Not `tick`, `os.clock` or `os.time`. Random numbers need a fresh `Random.new(seed)` each step, seeded from `time()`.
- No `task.wait`, `WaitForChild`, remotes, sounds, `Destroy`, or setting `Health`, `Transparency`, `Color`, `Parent` or `Name`. Write an attribute and act on it in `RunService.PostSimulation` (server) or `RenderStepped` (client).
- Skip anything whose `GetPredictionStatus` is `None`. Anchored parts need `SetPredictionMode(part, On)` from the client in `Start()`.
- Controls: add a row to the group's `Actions`. Phone buttons fire the `Touch` binding. Names must be unique and never `JumpAction`.
- Only server code may touch `hits` and `raised` style tables, behind `RunService:IsServer()`.

## Read one of these only when the job is about it
`references/`: `input` controls, `ui` screens and phones, `camera` first person, `audio` sound, `npc-ai` monsters and teammates, `animation-vfx` animation and effects, `studio-mcp` when a laptop with Studio is connected.
Roblox changes often: check an API you're unsure of at create.roblox.com/docs/reference/engine before using it.
