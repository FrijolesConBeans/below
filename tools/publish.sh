#!/usr/bin/env bash
# Sends BELOW.rbxl to Roblox and waits for the answer. Needs ROBLOX_KEY (a GitHub secret) and the number in place.txt.
set -euo pipefail
PLACE=$(tr -dc 0-9 < place.txt)
[ -n "$PLACE" ] && [ -n "${ROBLOX_KEY:-}" ] || { echo "::warning::Not published yet: the place number or ROBLOX_KEY is missing"; exit 0; }
api() { curl -sS --fail-with-body -H "x-api-key: $ROBLOX_KEY" "$@"; }
for try in $(seq 6); do
  OP=$(api -X PATCH "https://apis.roblox.com/assets/v1/assets/$PLACE" -F "request={\"assetId\": $PLACE, \"assetType\": \"Place\", \"published\": true}" -F "fileContent=@BELOW.rbxl;type=application/octet-stream")
  ID=$(jq -r '.path // empty' <<<"$OP" | sed 's|^operations/||'); [ -n "$ID" ] || { echo "Roblox said: $OP"; exit 1; }
  for _ in $(seq 40); do
    R=$(api "https://apis.roblox.com/assets/v1/operations/$ID")
    [ "$(jq -r '.done // false' <<<"$R")" = true ] && break
    sleep 3
  done
  if jq -e '.done and (.error | not)' <<<"$R" >/dev/null; then echo "Published to https://www.roblox.com/games/$PLACE"; exit 0; fi
  echo "Roblox said: $R"
  grep -q PlaceOngoingTeamCreateSession <<<"$R" || exit 1
  echo "::warning::BELOW is open in Roblox Studio. Close it there. Trying again in 30 seconds."; sleep 30 # Roblox refuses updates while someone is editing
done
exit 1
