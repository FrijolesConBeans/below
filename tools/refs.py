#!/usr/bin/env python3
"""Broken references, missing packages and leaked keys. Prints "ERROR ..." and "WARN ..." lines."""
import json, pathlib, re, subprocess, sys
root = pathlib.Path(__file__).resolve().parent.parent
errors = 0
def bad(s):
    global errors; errors += 1; print("ERROR", s)
known = {str(v) for v in json.loads((root / "assets.json").read_text()).values()}
for f in [*sorted((root / "src").rglob("*.luau")), root / "default.project.json"]:
    for n, line in enumerate(f.read_text().splitlines(), 1):
        where = f"{f.relative_to(root)}:{n}"
        for i in re.findall(r"rbxassetid://(\d+)", line):
            if i not in known: bad(f"{where} uses asset {i}, which isn't in assets.json")
        if "rbxasset://textures" in line: bad(f"{where} uses a picture that only exists inside Studio")
        if re.search(r"\brequire\(\s*\d{5,}", line): bad(f"{where} loads somebody else's module by number")
        if re.search(r"\bloadstring\s*\(", line): bad(f"{where} uses loadstring")
def paths(tree, at="game"):
    for k, v in tree.items():
        if k == "$path":
            p = root / (v if isinstance(v, str) else v.get("optional", ""))
            if not p.exists(): bad(f"default.project.json: {at} points at {v}, which isn't there")
        elif isinstance(v, dict) and not k.startswith("$"): paths(v, f"{at}.{k}")
paths(json.loads((root / "default.project.json").read_text())["tree"])
if (root / "wally.toml").exists() and not (root / "wally.lock").exists(): bad("wally.toml has no wally.lock, so package versions can change by themselves")
files = subprocess.run(["git", "ls-files", "-co", "--exclude-standard"], cwd=root, capture_output=True, text=True).stdout.split("\n")
for name in filter(None, files):
    f = root / name
    if f.suffix in {".rbxm", ".rbxl", ".png", ".jpg", ".glb", ".ogg", ".mp3", ".rbxmx"} or not f.is_file(): continue
    t = f.read_text(errors="ignore")
    if re.search(r"_\|WARNING:-DO-NOT-SHARE|ghp_[A-Za-z0-9]{30}|[A-Za-z0-9+/]{200,}", t): bad(f"{name} looks like it holds a key or password")
print(f"{errors} errors")
sys.exit(1 if errors else 0)
