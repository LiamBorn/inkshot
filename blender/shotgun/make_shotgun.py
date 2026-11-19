"""Build the shotgun from scratch, headless: detailed source -> game mesh -> textures -> FBX -> shotgun.blend.

    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P make_shotgun.py

Output: shotgun.blend (game mesh "Shotgun", the hidden source, attachment points) and export/ (Shotgun.fbx, the
four Shotgun_*Map.png textures, manifest.json).
"""
import os
import runpy
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.environ.get("GAME_MODEL_KIT") or os.path.join(os.path.dirname(HERE), "kit"))
import game_mesh  # noqa: E402

TRI_BUDGET = 10000  # the user's budget for an SMG or rifle is 9,000 to 11,000
ns = runpy.run_path(os.path.join(HERE, "build_shotgun.py"))
game_mesh.make(ns["k"], tri_budget=TRI_BUDGET, out_dir=os.path.join(HERE, "export"), tex=1024,
               blend_path=os.path.join(HERE, "shotgun.blend"))
