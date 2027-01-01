# BELOW for Roblox

Every push to `main` is built and published to Roblox by `.github/workflows/publish.yml`.

- **Secret:** `ROBLOX_KEY`, a Roblox API key with `universe: publish` and `universe-places: write` for BELOW. Never put it in a file.
- **Place:** its number is in `place.txt`.
- **Code:** `src/sim` runs on the server and ahead of it on each device (Server Authority), `src/client` is what you see, `src/server/Game.server.luau` runs the lobby and rounds, `src/Config.luau` has the numbers.
- **Maps:** `build.luau` turns `maps/source` into `maps/*.rbxm`. Change the script, not the results.
- **Check:** `lune run tools/check.luau`, then `lune run build.luau` and `rojo build -o BELOW.rbxl`.

Close BELOW in Studio before pushing: Roblox refuses updates while it is open there. Changes made in Studio are overwritten by the next push, so change the files here instead.

## Stage 1: Zombies
- [x] Part 1: lobby, walking, running, crouching, flashlight, going down and getting helped up, start board
- [ ] Models: players, guns, monsters and furniture (needs uploads)
- [ ] Part 2: guns
- [ ] Part 3: doors, boards, perks, box, power
- [ ] Part 4: monsters and rounds
- [ ] Part 5: power-ups, map, teammates, music, results

The red pad by the clinic's first spawn takes health. It's for testing and only appears in Studio.
