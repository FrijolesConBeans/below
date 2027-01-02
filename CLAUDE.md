# BELOW for Roblox

Gus's first-person horror game, rebuilt from his browser game (github.com/FrijolesConBeans/raceer, branch `below`). He isn't a programmer and is usually on his phone: short, plain words. Read HANDOFF.md next, then only the files your job needs.

## Rules
- **Never publish to the real game without Gus saying yes to that version.** That means never starting `production.yml` and never adding another way to do it. The private test place is fine.
- Keys live only in GitHub Secrets (`ROBLOX_KEY`). Never in a file, a log or the chat. If he pastes one, tell him to replace it.
- Don't rewrite things that work. Smallest complete change, and match the style of the file.
- Ask when something is his choice. Ask before uploading anything to his Roblox account: uploads are permanent.
- **Out for now: VR.** Later, only when he asks: 1v1, admin panel.
- No names, looks or sounds from other games. Credit the Meshy models (CC BY 4.0).
- Automatic checks are not playtesting. Say which one you did.

## Commands
```
tools/setup.sh            # once per session, gets the tools in rokit.toml
python3 tools/ci.py       # everything. Run before every push. Report in report.md
.bin/stylua src tools tests build.luau    # fix formatting
```
Lint can't run in a Claude cloud session (blocked download). GitHub runs it.

## Where things are
| Path | What |
|---|---|
| `src/Config.luau` | every number |
| `src/sim/init.luau` | the one gameplay loop, both sides (Server Authority). Rarely changes |
| `src/Arms.luau` | every gun, perk and man, and where shots go |
| `src/sim/Movement.luau`, `Life.luau`, `Guns.luau` | walking, sprint, crouch, light / health, down, rescue / firing, aiming, reloading |
| `src/server/Game.server.luau` | host, start board, teleporting, rescue prompt, round end |
| `src/server/Loadouts.luau`, `Hits.luau` | what everyone brings / what shots hit |
| `src/client/View.client.luau`, `Hud.client.luau`, `Panel.client.luau` | camera, kick, flashlights / screen and phone buttons / shop and dressing table |
| `src/client/Bodies.client.luau`, `Pose.luau`, `Mirror.client.luau` | draws the men and guns / where every bone goes (pure maths) / the mirror |
| `src/client/Clips.luau` | made by `tools/clips.py`. Never open |
| `default.project.json` | how files become the place, plus Lighting and Workspace settings |
| `build.luau`, `maps/` | makes the maps and the kit of models. Never open `maps/source`: huge |
| `models/`, `textures/`, `sounds/` | his models, pictures and sounds. A new file pushed here is **uploaded to his account for good** by `models.yml`: ask first |
| `tests/logic`, `tests/cloud` | rules tested here / on a real Roblox server |
| `tools/` | `ci.py` all checks, `map.luau` maps, `refs.py` references and keys, `cloud.py` talks to Roblox |
| `places.json` | which Roblox places are the test one and the real one |

## Skills: load one when the job matches, not all
`roblox-dev` code, `map-inspection` maps, `performance-audit` lag, `multiplayer-validation` anything shared, `gameplay-testing` before saying it works, `visual-consistency` looks.

Lint only runs on GitHub. To catch shadowed and unused names before pushing: `.bin/selene --config <a file with std = "luau"> src` and ignore the unknown-global lines.
