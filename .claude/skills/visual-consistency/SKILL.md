---
name: visual-consistency
description: Use when changing lighting, colours, materials, models, signs, fonts or any screen in BELOW on Roblox, or when Gus says something looks off.
---
# What BELOW looks like

- **Light:** you can barely see without a flashlight, but enough to move. You can't make out a face across a room. Clinic tubes are cold blue-white and harsh. The lobby is an abandoned hospital: pale greenish tubes, dark corners. It's in `default.project.json` (Lighting), `tools/dress.luau` (surfaces, tubes, stains) and `src/client/Mood.client.luau` (air light, flicker).
- **Colours:** dirty cream over faded green in the lobby, white tiles in the gun room, bare brick in the range, teal walls in the clinic. Red means danger or locked. They come from the browser game: don't invent new ones.
- **Screen:** almost empty. Thin bars that show only when they matter, one line of white text, no boxes. White `244,245,242`, red `255,115,102`, Gotham, sentence case. No hit marker and no ding.
- **Loot glows at its outline** (Gus). Cream for small things, gold for good ones, pale blue for rare, the card's own colour for cards, green for healing. Only the nearest 24, so phones keep up.
- **Models:** Gus's own guns, his eight men and his monsters. Nothing from the store, and nothing copied from another game.
- **Monsters:** broken and twitchy. Never smooth, never friendly.
- **Signs and boards:** plain hospital signs, readable from across a room.

You can't judge a look from code. Get a picture (Studio on a connected laptop, or ask Gus for a phone screenshot), compare it with the browser game at below.stavotests.com, change one thing, and look again. If nobody has looked, say so.
Details on lighting and materials: `references/building.md`.
