# Handoff
Updated 2027-01-01. Keep this short: replace old lines, don't add a diary.

## Now
Stage 1 (Zombies), parts 1 and 2 are written:
- **Lobby:** real furniture, eight guns on the long counter to pick up, a shop (two guns and a perk), a dressing table with his eight men, a mirror, a shooting range with signs that add up damage, the start board.
- **Guns:** aiming, firing, kick, reloading, switching, spread, damage that falls with distance, bullet holes, muzzle flash. The server decides every hit. Endless rounds in the lobby, limited in a round, and the 1911 never runs out.
- **Perks:** all five work.
- **Bodies:** everyone is drawn as one of his men with his own walk and run, and you see your own arms.

## Next
1. Gus plays it on his phone, and we fix what he sees.
2. **Sounds.** There are none yet. They're uploads too, so he has to say yes. Roblox allows 10 sound uploads a month without ID, 100 with.
3. Part 3: doors, boards, perk machines, mystery box, ammo boxes, power, upgrade bench. Part 4: monsters and rounds (their models aren't uploaded: ask). Part 5: power-ups, map, teammates, music, results.
4. Left out on purpose until there are monsters: gadgets, "bigger guns bring tougher rounds", aim help on phones and controllers.

Stage 2 is Heist, Stage 3 is Hunted. Rules and numbers are in the browser game's `shared/` folder (raceer, branch `below`).

## Publishing
- A push to `main` runs the checks. If they pass, it's saved on **Below** (private, Gus made it the test place on 2027-01-01), tested on a real Roblox server and published there.
- `production` is empty. When Below goes public, move it to `production` in `places.json` and make a new private test place. From then on it only changes through "Publish to the real game", by hand, with his yes.
- Roblox refuses updates while the place is open in Studio. Close it there first.
- New models: put the .glb in `models/` and push. `models.yml` uploads it once, and commits its id and `models/kit.rbxm`.

## Last seen by a person
| What | When | How |
|---|---|---|
| Lobby, running, crouch, flashlight, start, going down | 2027-01-01 | Claude in Studio, one player, keyboard |
| Clinic after its lamps were dimmed, notes without a shadow | never | |
| Everything in part 2 | never in Roblox | Men, arms and the lobby were drawn outside Roblox from the real files and looked right |
| Phone, controller, two players, rescue | never | |

## Good to know
- The red pad by the clinic's first spawn takes health. It only exists in Studio.
- Priced doors are open until part 3. Boarded ones are shut.
- `SignalBehavior2`, `AuthorityMode` and friends in `default.project.json` are written as numbers on purpose: they match what Studio saves.
