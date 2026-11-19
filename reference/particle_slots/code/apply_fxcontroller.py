# Re-applies the particle-slot edits to a fresh FXController source (every anchor must match once).
# usage: python3 -I apply_fxcontroller.py <in.lua> <out.lua>
import sys
src = open(sys.argv[1], encoding="utf-8").read()
EDITS = [
    (
        "\t\tParticles = if particles then (particles :: Particles.Particles):GetStats() else {\n"
        "\t\t\tBanks = 0,\n"
        "\t\t\tEmitters = 0,\n"
        "\t\t\tEmitted = 0,\n"
        "\t\t\tCalls = 0,\n"
        "\t\t\tEvicted = 0,\n"
        "\t\t},\n",
        "\t\tParticles = if particles then (particles :: Particles.Particles):GetStats() else {\n"
        "\t\t\tBanks = 0,\n"
        "\t\t\tSlots = 0,\n"
        "\t\t\tEmitters = 0,\n"
        "\t\t\tEmitted = 0,\n"
        "\t\t\tCalls = 0,\n"
        "\t\t\tEvicted = 0,\n"
        "\t\t\tOverflow = 0,\n"
        "\t\t},\n",
    ),
    (
        "\tmaid:Add(RunService.Heartbeat:Connect(PerfProbe.Wrap(\"FXController\", onHeartbeat)))\n",
        "\tmaid:Add(RunService.Heartbeat:Connect(PerfProbe.Wrap(\"FXController\", onHeartbeat)))\n"
        "\t-- (2026-10-08) a particle bank slot is free again once the frame it emitted in has drawn\n"
        "\t-- (Particles; reference/particle_slots). PreRender runs after every BindToRenderStep callback\n"
        "\t-- (CharacterVisualController / WeaponController emit at Camera + 1..2) and every RenderStepped\n"
        "\t-- connection, right before the draw, so every emission between two draws is one frame.\n"
        "\tmaid:Add(RunService.PreRender:Connect(function()\n"
        "\t\tif particles then\n"
        "\t\t\t(particles :: Particles.Particles):Step()\n"
        "\t\tend\n"
        "\tend))\n",
    ),
]
for old, new in EDITS:
    n = src.count(old)
    if n != 1:
        sys.exit("anchor matched %d times: %r" % (n, old[:80]))
    src = src.replace(old, new)
open(sys.argv[2], "w", encoding="utf-8", newline="").write(src)
print("ok")
