#!/usr/bin/env python3
"""Talks to Roblox. Only GitHub Actions runs this: the key comes from the ROBLOX_KEY secret and is never printed.
  cloud.py test        save BELOW.rbxl to the test place, test that version on a real server, publish it there if it passes
  cloud.py production  publish BELOW.rbxl to the real game. Only production.yml calls this, after Gus says yes.
"""
import json, os, pathlib, re, sys, time, urllib.error, urllib.request, uuid
root = pathlib.Path(__file__).resolve().parent.parent
API, KEY, PLACES = "https://apis.roblox.com", os.getenv("ROBLOX_KEY", "").strip(), json.loads((root / "places.json").read_text())
lines = []
def say(s): print(s, flush=True); lines.append(s)
def done(code=0):
    if os.getenv("GITHUB_STEP_SUMMARY"): open(os.environ["GITHUB_STEP_SUMMARY"], "a").write("# Roblox\n\n" + "\n\n".join(lines) + "\n")
    sys.exit(code)
def skip(s): print(f"::warning title=Not set up yet::{s}"); lines.append(f"**Skipped:** {s}"); done()
class Refused(Exception):
    def __init__(self, code, text): super().__init__(f"{code}: {text}"); self.code, self.text = code, text
def call(method, path, body=None, kind="application/json"):
    for n in range(4):
        req = urllib.request.Request(API + path, data=body, method=method, headers={"x-api-key": KEY, "Content-Type": kind})
        try:
            with urllib.request.urlopen(req, timeout=120) as r: return json.loads(r.read() or b"{}")
        except urllib.error.HTTPError as e:
            text = e.read().decode(errors="replace")[:600]
            if e.code in (429, 500, 502, 503, 504) and n < 3: time.sleep(5 * 2 ** n); continue
            raise Refused(e.code, text)
def publish(where):
    """Publishes BELOW.rbxl. Waits up to three minutes when the place is open in Studio, because Roblox refuses until it's closed."""
    b, file = uuid.uuid4().hex, (root / "BELOW.rbxl").read_bytes()
    ask = json.dumps({"assetId": where["place"], "assetType": "Place", "published": True})
    body = (f'--{b}\r\nContent-Disposition: form-data; name="request"\r\n\r\n{ask}\r\n--{b}\r\nContent-Disposition: form-data; name="fileContent"; filename="BELOW.rbxl"\r\nContent-Type: application/octet-stream\r\n\r\n').encode() + file + f"\r\n--{b}--\r\n".encode()
    for _ in range(6):
        op = call("PATCH", f"/assets/v1/assets/{where['place']}", body, f"multipart/form-data; boundary={b}")
        for _ in range(40):
            if op.get("done"): break
            time.sleep(3); op = call("GET", "/assets/v1/operations/" + op["path"].split("/")[-1])
        if op.get("done") and not op.get("error"): return say(f"Published to {where['name']}: https://www.roblox.com/games/{where['place']}")
        if "PlaceOngoingTeamCreateSession" not in json.dumps(op): say(f"**Roblox said no:** `{json.dumps(op.get('error') or op)[:500]}`"); done(1)
        print("::warning title=Close Studio::The place is open in Roblox Studio. Trying again in 30 seconds.", flush=True); time.sleep(30)
    say("**Not published:** the place stayed open in Roblox Studio. Close it there and run this again."); done(1)
def run_tests(where, version):
    path = f"/cloud/v2/universes/{where['universe']}/places/{where['place']}/versions/{version}/luau-execution-session-tasks"
    try: task = call("POST", path, json.dumps({"script": (root / "tests/cloud/smoke.luau").read_text(), "timeout": "290s"}).encode())
    except Refused as e:
        if e.code not in (401, 403): raise
        print("::warning title=Cloud tests not set up::Give the key universe.place.luau-execution-session read and write"); return say("**Cloud tests skipped:** the key may not run them yet. Add `luau-execution-sessions` (read and write) for the test game to the key.")
    limit = time.time() + 420
    while task.get("state") not in ("COMPLETE", "FAILED", "CANCELLED") and time.time() < limit: time.sleep(4); task = call("GET", "/cloud/v2/" + task["path"])
    if task.get("state") != "COMPLETE": say(f"**Cloud tests did not finish:** `{json.dumps(task.get('error') or task.get('state'))[:500]}`"); done(1)
    got = (task.get("output", {}).get("results") or [{}])[0]; failed, notes = got.get("failed") or [], got.get("notes") or []
    say(f"Cloud tests on a real Roblox server: {got.get('passed', 0)} passed, {len(failed)} failed" + "".join(f"\n- {f}" for f in failed) + ("\n\nNotes:" + "".join(f"\n- {n}" for n in notes) if notes else ""))
    if failed or not got.get("passed"): done(1)
def allow_sounds(where):
    """Sounds and pictures are private: Roblox only gives them to a game that was given permission, even the owner's own. Never stops anything."""
    ids = [i for n, i in json.loads((root / "assets.json").read_text()).items() if n.startswith(("sounds/", "textures/"))]
    ok, bad = 0, []
    for start in range(0, len(ids), 50):  # Roblox takes 50 at a time
        ask = {"subjectType": "Universe", "subjectId": str(where["universe"]), "action": "Use", "requests": [{"assetId": i} for i in ids[start:start + 50]]}
        try: got = call("PATCH", "/asset-permissions-api/v1/assets/permissions", json.dumps(ask).encode())
        except Refused as e: bad.append(str(e)[:300]); continue
        ok += len(got.get("successAssetIds") or []); bad += got.get("errors") or []
    say(f"Permission for sounds and pictures: {ok} of {len(ids)}" if ok == len(ids) else f"**Sounds and pictures may be missing:** permission for {ok} of {len(ids)}. Roblox said `{json.dumps(bad)[:300]}`")
def moderation():
    """Says which uploads Roblox hasn't approved. Those don't show or play yet. Never stops anything."""
    waiting = []
    for name, i in json.loads((root / "assets.json").read_text()).items():
        try: state = call("GET", f"/assets/v1/assets/{i}").get("moderationResult", {}).get("moderationState", "unknown")
        except Refused as e: state = str(e.code)
        if "APPROVED" not in state.upper(): waiting.append(f"{name}: {state}")
    say("Roblox has approved every upload" if not waiting else "**Uploads not approved yet:**" + "".join(f"\n- {w}" for w in waiting))
if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else ""; where = PLACES.get(what)
    if what not in ("test", "production"): sys.exit(__doc__)
    if not where: skip(f"there is no {what} place in places.json")
    if not KEY: skip("the ROBLOX_KEY secret is missing in GitHub")
    if what == "test" and PLACES.get("production") and where["place"] == PLACES["production"]["place"]: say("**Stopped:** the test place and the real game are the same place"); done(1)
    try:
        if what == "test":
            version = call("POST", f"/universes/v1/{where['universe']}/places/{where['place']}/versions?versionType=Saved", (root / "BELOW.rbxl").read_bytes(), "application/octet-stream")["versionNumber"]
            say(f"Saved version {version} on {where['name']}"); allow_sounds(where); run_tests(where, version)
        else: allow_sounds(where)
        publish(where)
    except Refused as e: say(f"**Roblox said no:** `{re.sub(r'[A-Za-z0-9+/=]{60,}', '(hidden)', str(e))}`"); done(1)
    moderation()
    say("Nobody has looked at this version yet. Someone still has to play it."); done()
