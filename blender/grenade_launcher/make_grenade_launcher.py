"""Build the grenade launcher from scratch, headless: detailed source -> game mesh -> textures -> FBX -> .blend.

    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P make_grenade_launcher.py

Output: grenade_launcher.blend (game mesh "GrenadeLauncher", the hidden source, attachment points) and export/
(GrenadeLauncher.fbx, the four GrenadeLauncher_*Map.png textures, manifest.json).
"""
import os
import runpy
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.environ.get("GAME_MODEL_KIT") or os.path.join(os.path.dirname(HERE), "kit"))
import game_mesh  # noqa: E402

TRI_BUDGET = 14000  # the user's ceiling for a sniper or launcher
ns = runpy.run_path(os.path.join(HERE, "build_grenade_launcher.py"))
# align_islands: the pistol grip leans back 29 degrees, so its texture pieces are turned square to the pixel grid.
# tidy_rims: every piece of each cyan window's fine rim takes the body's colour (no dark marks at the rounded ends).
# edge_px 3.2 (the kit's default is 5): the painted light line along outside edges is kept narrower on this gun,
# because at 5 it covered two thirds of each 14 px muzzle tooth and they came out blotchy.
game_mesh.make(ns["k"], tri_budget=TRI_BUDGET, out_dir=os.path.join(HERE, "export"), tex=1024,
               blend_path=os.path.join(HERE, "grenade_launcher.blend"), align_islands=True, tidy_rims=True,
               style={"edge_px": 3.2})
