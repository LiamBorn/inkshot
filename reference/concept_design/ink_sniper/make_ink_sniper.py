"""Build the Ink Sniper from scratch, headless: low-poly source -> one game mesh -> flat-colour textures -> FBX.

    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P make_ink_sniper.py

Output: ink_sniper.blend (game mesh "InkSniper", the hidden source parts, attachment points) and export/
(InkSniper.fbx, four InkSniper_*Map.png textures, manifest.json).

The texture is FLAT COLOUR, like the low-poly style picture: the kit's painted edge highlight is switched off and
its corner shading and top light are turned down to a whisper.
"""
import os
import runpy
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
_KITS = [os.environ.get("GAME_MODEL_KIT"), os.path.expanduser("~/.claude/skills/blender-game-model/scripts"),
         os.path.join(HERE, "..", "..", "..", "blender", "kit")]
sys.path.insert(0, next(p for p in _KITS if p and os.path.isfile(os.path.join(p, "game_mesh.py"))))
import game_mesh  # noqa: E402

TRI_BUDGET = 4000   # a low-poly ceiling chosen for this style; the game's sniper ceiling is 14,000
FLAT = {"edge_strength": 0.0, "top_light": 0.03, "ao_min": 0.93, "ao_px": 10, "glow_from": -1.0, "glow_to": 1.0}
ns = runpy.run_path(os.path.join(HERE, "build_ink_sniper.py"))
game_mesh.make(ns["k"], tri_budget=TRI_BUDGET, out_dir=os.path.join(HERE, "export"), tex=1024, style=FLAT,
               align_islands=True, blend_path=os.path.join(HERE, "ink_sniper.blend"))
