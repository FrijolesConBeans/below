# Handoff
Updated 2027-01-01. Keep this short: replace old lines, don't add a diary.

## Now
Stage 1 (Zombies), parts 1 and 2 are written:
- **Lobby:** real furniture, eight guns on the long counter to pick up, a shop (two guns and a perk), a dressing table with his eight men, a mirror, a shooting range with signs that add up damage, the start board.
- **Guns:** aiming, firing, kick, reloading, switching, spread, damage that falls with distance, bullet holes, muzzle flash. The server decides every hit. Endless rounds in the lobby, limited in a round, and the 1911 never runs out.
- **Look:** the lobby is an old abandoned hospital (his pick): peeling cream over faded green, worn tiles, tube lights that flicker, stains, pipes, a bed bay. `tools/dress.luau` does all of it from `textures/`, which were made from the browser game's own surfaces. The clinic only has the surfaces so far, not the panels, stains and tubes.
- **Sounds:** room air, far-off noises, footsteps, shots, reloading (`src/client/Sounds.client.luau`).
- **Flashlight:** `src/client/Torch.client.luau`. Two cones that both stop at walls, a bounce light and a steady hand. The old one was blocked by the player's own shoulder, so your own body and gun cast no shadow on your screen. Only lamps within 140 studs shine.
- **Sound and picture permission:** both are private, so `tools/cloud.py` gives the game permission on every push, 50 at a time. 54 of 54 accepted on 2027-01-01. Not heard on a phone yet.
- **Perks:** all five work.
- **Bodies:** everyone is drawn as one of his men with his own walk and run, and you see your own arms.

- **Heist, part 1 (2027-01-01):** hospital map, 309 or so things to take (three times the browser game, his pick) with twelve bigger ones, glowing outlines, all five ranked cards, 106 doors, lockpicks, six computer puzzles, bag, bandages, medkits, vests, lockers, exits, vault, sabotage and the 90 second lockdown, and the computer-played Alpha with four styles and three levels. The host picks mode and difficulty on two boards in the lobby. Code: `src/server/{Heist,Hunter,Bags}.luau`, `src/{Loot,Puzzles}.luau`, `src/client/{Heist,Hack,Beast}.client.luau`, `BeastPose.luau`.
- **Heist, saving (2027-01-01):** money, rank and a stash of guns and vests. Rules in `src/Progress.luau`, storage in `src/server/Saves.luau` (DataStore `Players1`, one server holds a save at a time), shop and results in `src/client/Panel.client.luau`. You go in with nothing unless you bring something from the stash, and lose it if you don't get out. Real-server tests save and load on Roblox's storage.
- **Heist, teams and monsters (2027-01-01):** rules in `src/Teams.luau`. `Heist.luau` keeps a list of up to three monsters, each with a `brain` (the computer) or a `player`. A person's monster moves in `src/sim/Monster.luau`, and its claws work on people, doors, lockers and generators in `Heist.luau` (`claw`). `Crew.client` writes names, `Beast.client` draws every monster but your own.
- **Heist, classes and jobs (2027-01-01):** all rules in `src/Progress.luau` (`skill`, `jobs`). Jobs change at midnight in Houston (six hours behind UTC, summer time isn't counted).
- `maps/source/hospital-plan.json` was worked out by the browser game's own walking grid: for every loot spot, how many ranks of card it takes to get there. If the map changes it has to be made again.

## Next
1. Gus plays Heist, and we fix what he sees. He wants loot to glow at the outline and big things that fill the bag.
2. Heist as a full game: `docs/HEIST-PLAN.md`. Steps 1 to 3 are built and none of it has been played by a person. Next is step 4 (computer teammates), then 5 and 6.
   - Roblox decides how many fit in a server. It has to be 12 in the place settings. Not checked.
3. Not tested: what Roblox does with gear when a server is shut down mid-round (`Saves.start` gives it back if it gets the chance).
4. Zombies has a map but no monsters yet. All seven monster models are uploaded.
5. Dress the clinic the way the lobby is.

Stage 3 is Hunted. Rules and numbers are in the browser game's `shared/` folder (raceer, branch `below`).

## Publishing
- A push to `main` runs the checks. If they pass, it's saved on **Below** (private, Gus made it the test place on 2027-01-01), tested on a real Roblox server and published there.
- `production` is empty. When Below goes public, move it to `production` in `places.json` and make a new private test place. From then on it only changes through "Publish to the real game", by hand, with his yes.
- Roblox refuses updates while the place is open in Studio. Close it there first.
- New models, pictures and sounds: put them in `models/`, `textures/` or `sounds/` and push. `models.yml` uploads each once and commits its id. He said yes to guns, men, furniture, textures, sounds and all his monsters. Music: ask. All 16 sounds went up in one go on 2027-01-01.

## Last seen by a person
| What | When | How |
|---|---|---|
| Lobby, running, crouch, flashlight, start, going down | 2027-01-01 | Claude in Studio, one player, keyboard |
| Clinic after its lamps were dimmed, notes without a shadow | never | |
| Part 2 on a phone: lobby, guns, aiming, mirror | 2027-01-01 | Gus, three screenshots |
| The hospital look, sounds, flicker, mirror background, new hand positions | never in Roblox | Room and hands were drawn outside Roblox from the real files. Brightness there proves nothing |
| Heist start, hospital hallway, lobby look, boards | 2027-01-01 | Gus, six screenshots: dressing and boards look right |
| New flashlight, mirror, pistol hands | never in Roblox | Tested on a pretend device and drawn outside Roblox |
| Heist: loot, puzzles, monster, escape | never | Real-server tests: the monster walked from the basement to the front doors, hunted, lost people and wandered five minutes without sticking. Screens ran on a pretend device. Items, rooms and the Alpha were drawn outside Roblox |
| Teams board, vote, a person as the monster, several monsters, jobs, classes | never | Rules and screens tested. Real-server tests have no players, so a person as the monster has never run at all |
| Shop, results, guns in the bag, rank and money in the lobby | never | Screens ran on a pretend device |
| Controller, two players, rescue | never | |

## Good to know
- The red pad by the clinic's first spawn takes health. It only exists in Studio.
- Priced doors are open until part 3. Boarded ones are shut.
- `SignalBehavior2`, `AuthorityMode` and friends in `default.project.json` are written as numbers on purpose: they match what Studio saves.
