# Handoff
Updated 2027-01-01. Keep this short: replace old lines, don't add a diary.

## Now
Stage 1 (Zombies), part 1 is done: walk-around lobby, start board, clinic, walking, running, crouching, flashlight, going down, rescue, back to the lobby. Furniture is plain blocks. No guns or monsters.

## Next
**The full lobby with guns** (Gus asked for it, 2027-01-01): real furniture, gun rack, loadout (any two guns, one gadget, one perk), dressing table with his eight men, mirror, shooting range, and guns that fire.
It needs his models uploaded to his Roblox account. Before that: his clear yes to uploading, and `assets` read and write on the key. Uploads can go through GitHub (Open Cloud Assets API, GLB, 20 MB each). Write their ids in `assets.json`: `tools/refs.py` refuses ids that aren't there.

Then: part 3 doors, boards, perks, box, power. Part 4 monsters and rounds. Part 5 power-ups, map, teammates, music, results. Stage 2 is Heist, Stage 3 is Hunted. The full brief with every rule is `ROBLOX-PROMPT.md` in the pack Gus has, and the numbers and rules are in the browser game's `shared/` folder.

## Publishing
- A push to `main` runs the checks. If they pass and `places.json` has a `test` place, it's saved there, tested on a real Roblox server and published there.
- `test` is **empty**, so nothing is published automatically right now. Gus has to choose: a new private game as the test place, or Below itself while it's private.
- The real game (Below, 128398344799676) only changes through "Publish to the real game" in Actions, by hand.
- Roblox refuses updates while the place is open in Studio. Close it there first.
- The key has `universe: publish` and `universe-places: write`. Cloud tests also need `luau-execution-sessions` read and write.

## Last seen by a person
| What | When | How |
|---|---|---|
| Lobby, running, crouch, flashlight, start, going down | 2027-01-01 | Claude in Studio, one player, keyboard |
| Clinic after its lamps were dimmed, notes without a shadow | never | |
| Phone, controller, two players, rescue | never | |

## Good to know
- The red pad by the clinic's first spawn takes health. It only exists in Studio.
- Priced doors are open until part 3. Boarded ones are shut.
- `SignalBehavior2`, `AuthorityMode` and friends in `default.project.json` are written as numbers on purpose: they match what Studio saves.
