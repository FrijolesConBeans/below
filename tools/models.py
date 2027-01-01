#!/usr/bin/env python3
"""Uploads models/**/*.glb, textures/*.png and sounds/*.mp3 to Gus's Roblox account, once each, then brings the models back as models/kit.rbxm for the build.
Uploads are permanent, so an id goes into assets.json the moment it exists and a file with an id is never sent again. Only models.yml runs this."""
import json, sys, time, urllib.request, uuid
from cloud import KEY, PLACES, Refused, call, done, root, say, skip
OWNER, SAVED = "1087179427", root / "assets.json"
ids = json.loads(SAVED.read_text())
KINDS = {".glb": ("Model", "model/gltf-binary"), ".png": ("Image", "image/png"), ".mp3": ("Audio", "audio/mpeg")}
FIRST = ["report", "blast", "boot_1", "boot_2", "boot_3", "magout", "magin", "hospital-air", "dry", "rack"] # without an ID check Roblox takes 10 sounds a month, so these go first
def key(f): return str(f.relative_to(root / "models" if f.suffix == ".glb" else root).with_suffix(""))
def upload(f):
    b = uuid.uuid4().hex; name = f.stem; kind, mime = KINDS[f.suffix]
    ask = json.dumps({"assetType": kind, "displayName": f"BELOW {name}", "description": "Part of BELOW", "creationContext": {"creator": {"userId": OWNER}}})
    body = (f'--{b}\r\nContent-Disposition: form-data; name="request"\r\n\r\n{ask}\r\n--{b}\r\nContent-Disposition: form-data; name="fileContent"; filename="{f.name}"\r\nContent-Type: {mime}\r\n\r\n').encode() + f.read_bytes() + f"\r\n--{b}--\r\n".encode()
    op = call("POST", "/assets/v1/assets", body, f"multipart/form-data; boundary={b}"); print("sent", name, op.get("path"), flush=True)
    for _ in range(60):
        if op.get("done"): break
        time.sleep(3); op = call("GET", "/assets/v1/operations/" + op["path"].split("/")[-1])
    got = op.get("response") or {}
    if not got.get("assetId"): say(f"**{name} was refused:** `{json.dumps(op)[:400]}`"); return
    ids[key(f)] = int(got["assetId"]); SAVED.write_text(json.dumps(ids, indent=2, sort_keys=True) + "\n")
    say(f"{name}: {got['assetId']} ({(got.get('moderationResult') or {}).get('moderationState', '?')})")
def bring_back():
    where = PLACES["test"] or PLACES["production"]
    script = (root / "tools/kit.luau").read_text().replace("--IDS", "local ids = " + "{" + ",".join(f'["{k}"]={v}' for k, v in ids.items() if not k.startswith(("textures/", "sounds/"))) + "}")
    task = call("POST", f"/cloud/v2/universes/{where['universe']}/places/{where['place']}/luau-execution-session-tasks", json.dumps({"script": script, "timeout": "280s", "enableBinaryOutput": True}).encode())
    limit = time.time() + 360
    while task.get("state") not in ("COMPLETE", "FAILED", "CANCELLED") and time.time() < limit: time.sleep(4); task = call("GET", "/cloud/v2/" + task["path"])
    if task.get("state") != "COMPLETE": say(f"**Couldn't bring the models back:** `{json.dumps(task.get('error') or task.get('state'))[:600]}`"); done(1)
    for line in (task.get("output", {}).get("results") or [[]])[0]: print(line)
    data = urllib.request.urlopen(task["binaryOutputUri"], timeout=120).read(); (root / "models/kit.rbxm").write_bytes(data); say(f"models/kit.rbxm: {len(data)} bytes")
if not KEY: skip("the ROBLOX_KEY secret is missing in GitHub")
try:
    new = [f for f in [*sorted((root / "models").rglob("*.glb")), *sorted((root / "textures").glob("*.png")), *sorted((root / "sounds").glob("*.mp3"), key=lambda f: (FIRST.index(f.stem) if f.stem in FIRST else 99, f.stem))] if key(f) not in ids]
    for f in new:
        try: upload(f)
        except Refused as e:
            if f.suffix != ".mp3": raise
            say(f"**No more sounds for now:** `{e}`"); break # probably this month's limit
    if any(f.suffix == ".glb" for f in new) or not (root / "models/kit.rbxm").exists(): bring_back()
except Refused as e: say(f"**Roblox said no:** `{e}`"); done(1)
done()
