---
name: multiplayer-validation
description: Use when adding or changing remotes, prompts, damage, money, loot, rescue, host powers, joining, leaving or anything two players share in BELOW on Roblox.
---
# Will it hold up with other people?

Ask each question about the change:

1. **Who decides?** The server. What's the worst a cheat can send, and what happens?
2. **Prompts and remotes:** does the server check distance, state (down, dead, in the round), who it is, and timing again? Hold times on a device can be faked, so time them on the server (see `rescuable` in `Game.server.luau`).
3. **Leaving:** what if they quit halfway through this? Are tables cleaned in `PlayerRemoving`?
4. **The host leaves:** `joined[1]` is the host. Does the new one get what they need?
5. **Joining late**, dying, or being down when the round ends?
6. **Far away:** parts of the map may not exist on that device. Send ids, not parts.
7. **Two people at once** using the same thing in the same moment?

Then add the rule to `tests/logic` and run `python3 tools/ci.py`.

These tests pretend to be the server and a device. They are **not** two real people. Real checks: Studio's Test > Clients and Servers with 2 players, or two phones in the private test place. Say which one was done.
Details: `references/networking.md` for hit checks and limits, `references/security.md` for cheats and the admin panel.
