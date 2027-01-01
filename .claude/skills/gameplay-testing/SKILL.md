---
name: gameplay-testing
description: Use before saying anything in BELOW on Roblox works, when adding tests, or when Gus asks what was tested.
---
# What was tested, and how

Three different things. Never call one by another's name:

| Kind | How | What it proves |
|---|---|---|
| **Automatic checks** | `python3 tools/ci.py` | rules add up, maps are walkable, code is sound |
| **Cloud tests** | `tests/cloud/smoke.luau` on a real Roblox server, from GitHub | it loads in Roblox. There are no players in it |
| **Playtest** | a person, or Claude driving Studio on a connected laptop | it looks, feels and plays right |

- Never write "works" or "looks good" from the first two. Write "the automatic checks pass, nobody has played it yet".
- Add rules to `tests/logic/*.luau`: each file returns `{ ["plain sentence"] = function }`. `harness.luau` has `world()`, `join`, `walk`, `press`, `step(seconds)`.
- A new test must fail once: break the code on purpose, see it fail, put it back.
- After a playtest, update "Last seen by a person" in HANDOFF.md with the date, device and what was seen.
- Asking Gus to test: give him 3 to 5 exact things to try on his phone, in plain words.
- On a laptop with Studio connected, read `../roblox-dev/references/studio-mcp.md`. Close the place afterwards, because Roblox refuses updates while it's open.
