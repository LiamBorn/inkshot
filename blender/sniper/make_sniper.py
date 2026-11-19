"""Build the sniper from scratch, headless: detailed source -> game mesh -> textures -> FBX -> sniper.blend.

    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P make_sniper.py

Output: sniper.blend (game mesh "Sniper", the hidden source, attachment points) and export/ (Sniper.fbx, the four
Sniper_*Map.png textures, manifest.json).
"""
import os
import runpy
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.environ.get("GAME_MODEL_KIT") or os.path.join(os.path.dirname(HERE), "kit"))
import game_mesh  # noqa: E402

TRI_BUDGET = 14000  # the user's ceiling for a sniper or launcher
ns = runpy.run_path(os.path.join(HERE, "build_sniper.py"))
# align_islands: the stock's strut and the bolt pipes sit at an angle. tidy_rims: even rims round the cyan windows.
# edge_px 3.5 (the kit's default is 5): the painted light line along edges is kept narrow, because the barrel, the
# trigger guard and the scope tube are thin parts.
game_mesh.make(ns["k"], tri_budget=TRI_BUDGET, out_dir=os.path.join(HERE, "export"), tex=1024,
               blend_path=os.path.join(HERE, "sniper.blend"), align_islands=True, tidy_rims=True,
               style={"edge_px": 3.5})
