"""Build the launcher from scratch, headless: detailed source -> game mesh -> textures -> FBX -> launcher.blend.

    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P make_launcher.py

Output: launcher.blend (game mesh "Launcher", the hidden source, attachment points) and export/ (Launcher.fbx,
the four Launcher_*Map.png textures, manifest.json).
"""
import os
import runpy
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.environ.get("GAME_MODEL_KIT") or os.path.join(os.path.dirname(HERE), "kit"))
import game_mesh  # noqa: E402

TRI_BUDGET = 14000  # the user's ceiling for a sniper or launcher
ns = runpy.run_path(os.path.join(HERE, "build_launcher.py"))
game_mesh.make(ns["k"], tri_budget=TRI_BUDGET, out_dir=os.path.join(HERE, "export"), tex=1024,
               blend_path=os.path.join(HERE, "launcher.blend"))
