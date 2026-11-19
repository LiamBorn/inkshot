# Example extra bank (loaded by tools/sfx.py). Copy this pattern into tools/sfx_<video>.py.
from sfx import *  # noqa: F401,F403  (sound, VOICE, primitives)

@sound("example_blip", "Example extra sound: a short blip")
def _():
    return tone(0.08, 1000) * env(int(SR * 0.08), 0.002, 0.04)

VOICE.setdefault("vo_example", "This is an example line.")
