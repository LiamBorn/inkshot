"""Build the minigun from scratch, headless: detailed source -> game mesh -> textures -> FBX -> minigun.blend.

    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P make_minigun.py

Output: minigun.blend (game mesh "Minigun", the hidden source, attachment points) and export/ (Minigun.fbx, the
four Minigun_*Map.png textures, manifest.json).
"""
import os
import runpy
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.environ.get("GAME_MODEL_KIT") or os.path.join(os.path.dirname(HERE), "kit"))
import game_mesh  # noqa: E402

TRI_BUDGET = 14000  # the user's ceiling for a sniper or launcher; the minigun is the heaviest gun so far
ns = runpy.run_path(os.path.join(HERE, "build_minigun.py"))
# align_islands: the tank sits at 19 degrees and the grip leans, so their texture pieces are turned square to the
# pixel grid; without it the tank's window edges were stair-stepped.
# tex=2048 (the user's pick, 2026-11-10): this gun has far more surface than the others, and one 1024 map gave it
# only about 0.75 texture pixels per reference pixel. The piece layout depends on the size (the gap between pieces
# is a fixed number of texture pixels), so maps baked at 1024 do NOT fit this mesh. If Roblox will only take 1024,
# use export/roblox_1024/: the same four maps shrunk to 1024, which do fit.
game_mesh.make(ns["k"], tri_budget=TRI_BUDGET, out_dir=os.path.join(HERE, "export"), tex=2048,
               blend_path=os.path.join(HERE, "minigun.blend"), align_islands=True)
