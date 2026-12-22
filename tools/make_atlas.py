"""Draws art/atlas.png and scripts/art.gd from tools/atlas.html, using headless Edge.
Run from the project folder: python tools/make_atlas.py"""
import json, os, subprocess, sys, tempfile, time

# Atlas pixels per world pixel, so sprites stay sharp when zoomed in.
K = 3
# name: x, y, w, h, anchor x, anchor y (the point that sits on the map position)
S = {
    "hall": (0, 0, 600, 420, 300, 270), "refinery": (600, 0, 600, 420, 300, 270), "stronghold": (1200, 0, 600, 420, 300, 282),
    "well": (0, 420, 410, 340, 205, 230), "barracks": (410, 420, 410, 340, 205, 230), "shrine": (820, 420, 410, 340, 205, 230),
    "hut": (1230, 420, 410, 340, 205, 230), "tower": (1640, 420, 220, 340, 110, 280),
    "warlock": (0, 760, 160, 160, 80, 130), "fighter": (160, 760, 160, 160, 80, 130), "commoner": (320, 760, 160, 160, 80, 130),
    "goblin": (480, 760, 160, 160, 80, 130), "orc": (640, 760, 160, 160, 80, 130), "ogre": (800, 760, 240, 220, 120, 180),
    "wagon": (1040, 760, 220, 160, 110, 130), "wagon_full": (1260, 760, 220, 160, 110, 130),
    "tree0": (0, 980, 200, 260, 100, 226), "tree1": (200, 980, 200, 260, 100, 226),
    "rock0": (400, 980, 240, 200, 120, 142), "rock1": (640, 980, 240, 200, 120, 142),
    "gold0": (880, 980, 200, 130, 100, 80), "gold1": (1080, 980, 200, 130, 100, 80), "gold2": (1280, 980, 200, 130, 100, 80),
    "glow": (1500, 780, 256, 256, 128, 128),
}
W, H = 1864, 1244
here = os.path.dirname(os.path.abspath(__file__))
root = os.path.dirname(here)
out = os.path.join(root, "art", "atlas.png")
edge = r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"
tmp = tempfile.mkdtemp()
page = os.path.join(tmp, "atlas.html")
src = open(os.path.join(here, "atlas.html"), encoding="utf8").read()
open(page, "w", encoding="utf8").write(src.replace("/*SLOTS*/", f"const K={K},SW={W},SH={H},SLOTS={json.dumps(S)};"))
if os.path.exists(out):
    os.remove(out)
subprocess.run([edge, "--headless", "--hide-scrollbars", "--default-background-color=00000000", f"--user-data-dir={tmp}\\p",
                f"--window-size={W},{H}", "--virtual-time-budget=5000", f"--screenshot={out}", "file:///" + page.replace("\\", "/")],
               stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
for i in range(60):
    if os.path.exists(out):
        break
    time.sleep(0.5)
else:
    sys.exit("Edge did not write the atlas")
rows = "".join(f'\t"{n}": [Rect2({x}, {y}, {w}, {h}), Vector2({ax}, {ay})],\n' for n, (x, y, w, h, ax, ay) in S.items())
with open(os.path.join(root, "scripts", "art.gd"), "w", newline="\n") as f:
    f.write("extends RefCounted\n## Made by tools/make_atlas.py. Do not edit by hand.\n\n"
            f"const ATLAS = preload(\"res://art/atlas.png\")\nconst SCALE := {1 / K:.6f}\n\n"
            f"# name: [region in the atlas, point that sits on the map position]\nconst SPRITES := {{\n{rows}}}\n")
print("wrote", out)
