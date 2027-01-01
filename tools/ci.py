#!/usr/bin/env python3
"""Every automatic check, in order, with a readable report. The same command on GitHub and here: python3 tools/ci.py"""
import os, pathlib, re, subprocess, sys, time
root = pathlib.Path(__file__).resolve().parent.parent; os.chdir(root)
B = ".bin/"
STEPS = [ # name, what it means in plain words, command
    ("Formatting", "code is laid out the same way everywhere", [B + "stylua", "--check", "src", "tools", "tests", "build.luau"]),
    ("Maps prepared", "maps/source turns into the maps the game uses", [B + "lune", "run", "build.luau"]),
    ("Place builds", "Rojo can put the whole game together", [B + "rojo", "build", "default.project.json", "-o", "BELOW.rbxl"]),
    ("Syntax", "no typing mistakes", [B + "lune", "run", "tools/check.luau"]),
    ("Types", "code uses things that exist, in the right way", ["bash", "-c", f"{B}rojo sourcemap default.project.json -o sourcemap.json --include-non-scripts >/dev/null && {B}luau-lsp analyze --platform=roblox --definitions=@roblox={B}roblox.d.luau --sourcemap=sourcemap.json src"]),
    ("Lint", "common Roblox mistakes", [B + "selene", "src"]),
    ("Game rules", "sprint, crouch, health, going down and rescue do what they should", [B + "lune", "run", "tests/run.luau"]),
    ("Maps", "spawns are clear and everything can be walked to", [B + "lune", "run", "tools/map.luau", "BELOW.rbxl"]),
    ("References", "no missing files, unknown assets or leaked keys", ["python3", "tools/refs.py"]),
]
NOISE = re.compile(r"^\[(INFO|WARN)\]|^Building project|^Built project|^maps ready")
rows, details, failed = [], [], 0
for name, means, cmd in STEPS:
    t = time.time(); r = subprocess.run(cmd, capture_output=True, text=True)
    out = re.sub(r"\x1b\[[0-9;]*m", "", r.stdout + r.stderr); lines = [l.replace(str(root) + "/", "") for l in out.splitlines() if l.strip() and not NOISE.match(l)]
    warns = [l for l in lines if re.match(r"(WARN|warning)\b", l, re.I)]
    if "Could not collect standard library" in out: state = "skipped"; warns = ["Lint needs Roblox's API list, which can't be downloaded here. GitHub runs it."]; lines = warns
    else: state = "FAILED" if r.returncode else "warnings" if warns else "passed"
    failed += state == "FAILED"; last = lines[-1][:110] if lines else ""
    print(f"{state:9} {name:14} {time.time() - t:5.1f}s  {last}", flush=True); rows.append(f"| {name} | **{state}** | {means} |")
    if state != "passed":
        shown = "\n".join(lines[:60]); details.append(f"### {name}: {state}\n\n```\n{shown}\n```"); print(shown)
        if os.getenv("GITHUB_ACTIONS"): print(f"::{'error' if state == 'FAILED' else 'warning'} title={name}::{(lines or ['no output'])[0]}")
head = f"{failed} checks failed" if failed else "All automatic checks passed"
report = f"# {head}\n\n| Check | Result | What it covers |\n|---|---|---|\n" + "\n".join(rows) + "\n\n" + "\n\n".join(details) + "\n\n**Nobody has looked at the game in this report.** These checks can't see lighting, sizes, animation, sound or whether it's fun. That takes someone playing it.\n"
pathlib.Path("report.md").write_text(report)
if os.getenv("GITHUB_STEP_SUMMARY"): open(os.environ["GITHUB_STEP_SUMMARY"], "a").write(report)
sys.exit(1 if failed else 0)
