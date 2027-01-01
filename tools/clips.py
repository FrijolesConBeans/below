#!/usr/bin/env python3
"""Turns the men's animations (all eight share them) into src/client/Clips.luau. Run again only if models/men changes: python3 tools/clips.py"""
import json, pathlib, struct
import numpy as np
root = pathlib.Path(__file__).resolve().parent.parent; FPS = 15
b = (root / "models/men/Worker.glb").read_bytes(); n = struct.unpack("<I", b[12:16])[0]; g, data = json.loads(b[20:20 + n]), b[28 + n:]
def read(i):
    a = g["accessors"][i]; v = g["bufferViews"][a["bufferView"]]; k = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
    return np.frombuffer(data, np.float32, a["count"] * k, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k)
def times(p, q): x, y, z, w = p; a, b2, c, d = q; return np.array([w*a + x*d + y*c - z*b2, w*b2 - x*c + y*d + z*a, w*c + x*b2 - y*a + z*d, w*d - x*a - y*b2 - z*c])
bones = [i for i, x in enumerate(g["nodes"]) if "mesh" not in x and x["name"] != "people"]; parent = {c: i for i, x in enumerate(g["nodes"]) for c in x.get("children", [])}
num = lambda v: ("%.3f" % v).rstrip("0").rstrip(".").replace("-0.", "-.").replace("0.", ".", 1) if abs(v) >= .0005 and abs(v) < 1 else ("%.3f" % v).rstrip("0").rstrip(".") if abs(v) >= 1 else "0"
out = ["-- Made by tools/clips.py from the men's own animations. Don't edit by hand.", "-- parent[bone], and clips[name] = { time, frames, bones = { bone = { positions, rotations } } }, flat lists of x,y,z and x,y,z,w. One set means it never moves.", "local parent = {" + ",".join(f'{g["nodes"][i]["name"]}="{g["nodes"][parent[i]]["name"]}"' for i in bones if g["nodes"][parent[i]]["name"] in {g["nodes"][j]["name"] for j in bones}) + "}", "local order = {" + ",".join(f'"{g["nodes"][i]["name"]}"' for i in bones) + "}", "local clips = {"]
for a in g["animations"]:
    tracks = {(c["target"]["node"], c["target"]["path"]): (read(a["samplers"][c["sampler"]]["input"])[:, 0], read(a["samplers"][c["sampler"]]["output"])) for c in a["channels"]}
    long = max(t[-1] for t, _ in tracks.values()); frames = int(round(long * FPS)) + 1; rows = []
    for i in bones:
        node = g["nodes"][i]; P, Q = [], []
        for f in range(frames):
            t = long * f / (frames - 1); tp = tracks.get((i, "translation")); tq = tracks.get((i, "rotation"))
            p = np.array([np.interp(t, tp[0], tp[1][:, k]) for k in range(3)]) if tp else np.array(node.get("translation", [0, 0, 0]))
            if tq:
                k = min(max(int(np.searchsorted(tq[0], t, "right")) - 1, 0), len(tq[0]) - 1); m = min(k + 1, len(tq[0]) - 1); u = 0 if m == k else (t - tq[0][k]) / (tq[0][m] - tq[0][k]); q0, q1 = tq[1][k], tq[1][m]; q = q0 * (1 - u) + q1 * u * (1 if q0 @ q1 >= 0 else -1); q = q / np.linalg.norm(q)
            else: q = np.array(node.get("rotation", [0, 0, 0, 1]))
            if node["name"] == "Root": p = np.array([-p[0], p[1], -p[2]]); q = times(np.array([0, 1, 0, 0]), q) # Roblox turned the men round
            if Q and Q[-1] @ q < 0: q = -q
            P.append(p); Q.append(q)
        if max(np.abs(np.array(P) - P[0]).max(), 0) < .004: P = P[:1]
        if np.abs(np.array(Q) - Q[0]).max() < .003: Q = Q[:1]
        rows.append(f'{node["name"]}={{{{{",".join(num(v) for p in P for v in p)}}},{{{",".join(num(v) for q in Q for v in q)}}}}}')
    out.append(f'{a["name"]}={{time={num(long)},frames={frames},bones={{{",".join(rows)}}}}},')
out += ["}", "return { parent = parent, order = order, clips = clips }", ""]
(root / "src/client/Clips.luau").write_text("\n".join(out)); print(len("\n".join(out)), "characters")
