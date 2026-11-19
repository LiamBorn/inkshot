"""Build the SMG from scratch, headless: detailed source -> game mesh -> textures -> FBX -> smg.blend.

    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P make_smg.py

Output: smg.blend (game mesh "SMG", the hidden source, attachment points) and export/ (SMG.fbx, the four
SMG_*Map.png textures, manifest.json).
"""
import os
import runpy
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "kit"))
import game_mesh  # noqa: E402

TRI_BUDGET = 10000  # PLAN.md D2: 9,000 to 11,000 for an SMG
ns = runpy.run_path(os.path.join(HERE, "build_smg.py"))
game_mesh.make(ns["k"], tri_budget=TRI_BUDGET, out_dir=os.path.join(HERE, "export"), tex=1024,
               blend_path=os.path.join(HERE, "smg.blend"))
