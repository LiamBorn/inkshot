#!/usr/bin/env python3
"""FinalV5 piece C (crosshair): builds after/CrosshairRig.lua and after/CrosshairConfig.lua from before/ with the exact
hunks pushed to Studio with multi_edit, and writes code/hunks_<module>.json (the same old/new strings, JSON-escaped).
Blocks in code/blocks/ are written with 4-space indents; they become tabs here (as the place's sources use)."""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
BLOCKS = os.path.join(HERE, "blocks")


def csum(data: bytes) -> int:
    h = 0
    for x in data:
        h = (h * 31 + x) % 4294967296
    return h


def tabs(block: str, base: int = 0) -> str:
    """4 leading spaces -> a tab (plus `base` tabs) on every non-empty line; strips the block's outer blank lines."""
    lines = block.strip("\n").split("\n")
    out = []
    for line in lines:
        if line.strip() == "":
            out.append("")
            continue
        stripped = line.lstrip(" ")
        spaces = len(line) - len(stripped)
        out.append("\t" * (base + spaces // 4) + " " * (spaces % 4) + stripped)
    return "\n".join(out)


def prefixed(block: str, prefix: str) -> str:
    """Every non-empty line gets `prefix` (the header comments keep their own inner spaces)."""
    lines = block.strip("\n").split("\n")
    return "\n".join((prefix + line) if line.strip() else "" for line in lines)


def read(name: str) -> str:
    with open(os.path.join(BLOCKS, name), encoding="utf-8") as f:
        return f.read()


def apply(src: str, hunks):
    for i, (old, new) in enumerate(hunks):
        n = src.count(old)
        if n != 1:
            sys.exit(f"hunk {i + 1}: the old string is found {n} times:\n{old[:200]!r}")
        src = src.replace(old, new, 1)
    return src


def config_hunks():
    h = []
    old = "\teach class's bloom and kick (the Sim) and the rocket's ring numbers.\n]]"
    h.append((old, "\teach class's bloom and kick (the Sim) and the rocket's ring numbers.\n\n" + tabs(read("config_header.lua")) + "\n]]"))
    old = "\t-- Reduced motion (UiFx): no tilt, no shake; spread, kicks and colours stay.\n\tReduced = {"
    h.append((old, tabs(read("config_ammobar.lua")) + "\n\n" + old))
    return h


def rig_hunks():
    h = []
    old = '\tGameplayScreen still builds no rig for "Classic".\n]]'
    h.append((old, '\tGameplayScreen still builds no rig for "Classic".\n\n' + prefixed(read("rig_header.lua"), "\t") + "\n]]"))
    old = "local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)\n"
    h.append((old, old + "-- (2026-11-18, FinalV5) the live low rule (AmmoModel.isLow) for the ammo bar's red pulse\n"
              "local AmmoModel = require(script.Parent.Parent.Models.AmmoModel)\n"))
    old = "local NEW: any = CrosshairConfig.New -- (2026-10-27, polish) the Figma NewCrossHair\n"
    h.append((old, old + 'local BAR: any = CrosshairConfig.AmmoBar -- (2026-11-18, FinalV5) the ammo bar (a box with ArcLook "Ticks")\n'))
    old = "\tReloading: boolean?,\n\tAmmo: number?,\n"
    h.append((old, old + tabs("""
    -- (2026-11-18, FinalV5) the ammo bar: the record's MagSize (0: the slot fires from the tank; nil: the gun's Magazine
    -- block), its ReloadEndsAt (server time) and the server's clock this frame (nil: the gun's ReloadTime)
    MagSize: number?,
    ReloadEndsAt: number?,
    ServerNow: number?,
""") + "\n"))
    old = "type RigData = {"
    h.append((old, tabs(read("rig_types.lua")) + "\n\n" + old))
    old = "\t_new: NewParts?, -- made at the bind (2026-10-28: every box, NewCrossHair is the only crosshair)\n}"
    h.append((old, "\t_new: NewParts?, -- made at the bind (2026-10-28: every box, NewCrossHair is the only crosshair)\n" + tabs("""
    -- (2026-11-18, FinalV5) the ammo bar (a box with ArcLook "Ticks")
    _bar: BarState,
    _barParts: BarParts?,
""") + "\n}"))
    old = "function CrosshairRig.new(crosshair: GuiObject, options: Options?): Rig"
    h.append((old, tabs(read("rig_state.lua")) + "\n\n" + old))
    old = "\t\t_new = nil,\n\t}"
    h.append((old, "\t\t_new = nil,\n" + tabs("""
        _bar = newBar(), -- (2026-11-18, FinalV5) the ammo bar
        _barParts = nil,
""") + "\n\t}"))
    old = "\tbuildNew(data)\n\troot.Parent = crosshair"
    h.append((old, "\tbuildNew(data)\n" + tabs("""
    -- (2026-11-18, FinalV5) a "Ticks" box makes the ammo bar's parts now too (a screen fade records them)
    if barOn(crosshair) then
        buildBar(data)
    end
""") + "\n\troot.Parent = crosshair"))
    old = "\tSim.step(self._s, now, math.max(dt, 0), input)\nend"
    h.append((old, "\tSim.step(self._s, now, math.max(dt, 0), input)\n"
              "\tstepBar(self, now, input) -- (2026-11-18, FinalV5) the ammo bar's rounds and reload (nothing without it)\nend"))
    old = "\tself._arcGhostHold = now + ARC.Ghost.Hold -- (2026-10-19, Trythis HUD I1) the arc's ghost holds what was spent\n"
    h.append((old, old + tabs("""
    -- (2026-11-18, FinalV5) the ammo bar dims its top lit tick on the shot's frame (the record's Ammo takes it a moment
    -- later: stepBar); the one that empties the magazine flashes pink (M7)
    local bar = self._bar
    if bar.On and bar.Mag > 0 and not bar.Reloading and bar.Lit > 0 then
        table.insert(bar.Pending, now)
        bar.Lit -= 1
        if bar.Lit == 0 then
            bar.EmptyAt = now
        end
    end
""") + "\n"))
    old = "-- Writes the instances for this frame. `still`: a UiScreens fade owns the transparencies (they aren't written)."
    h.append((old, tabs(read("rig_draw.lua")) + "\n\n" + old))
    old = ("\tdrawArc(self, d, now) -- (2026-10-19, Trythis HUD) the ink gauge; (2026-10-28) the only one, whatever the box's GaugeStyle\n"
           "\tdrawBubbles(self, d, now, switchOn(self._crosshair, \"Bubbles\")) -- (2026-10-16, D24)\n")
    h.append((old, tabs("""
    if barOn(self._crosshair) then
        drawBar(self, d, now) -- (2026-11-18, FinalV5) the ammo bar in place of the ink arc and its bubbles
    else
        self._bar.On = false
        drawArc(self, d, now) -- (2026-10-19, Trythis HUD) the ink gauge; (2026-10-28) the only one, whatever the box's GaugeStyle
        drawBubbles(self, d, now, switchOn(self._crosshair, "Bubbles")) -- (2026-10-16, D24)
    end
""") + "\n"))
    old = "\tself._arcShake = 0\n"
    h.append((old, old + tabs("""
    -- (2026-11-18, FinalV5) the ammo bar starts over: the next Step builds it for the gun in hand
    self._bar = newBar()
""") + "\n"))
    old = "\treturn {\n\t\tStyle = s.Style,"
    h.append((old, tabs("""
    -- (2026-11-18, FinalV5) the ammo bar at the last Step / Render (On false: the box draws the ink arc)
    local bar = self._bar
    local ammoBar = {
        On = bar.On,
        Look = if self._crosshair:GetAttribute("AmmoBarLook") == "Video" then "Video" else "Plan",
        Weapon = bar.Weapon,
        Mag = bar.Mag,
        Lit = bar.Lit,
        Record = bar.Record,
        Pending = #bar.Pending,
        Reloading = bar.Reloading,
        Drawn = bar.Drawn,
        Ticks = bar.Ticks,
        Fill = bar.Fill,
        TickAlpha = bar.TickAlpha,
        Alpha = bar.Alpha,
        Pop = bar.Pop,
        Flash = bar.Flash,
        Low = bar.Low,
    }
""") + "\n" + old))
    old = "\t\tNew = newView, -- (2026-10-27, polish)\n"
    h.append((old, old + "\t\tAmmoBar = ammoBar, -- (2026-11-18, FinalV5)\n"))
    return h


def main():
    out = {}
    for name, hunks in (("CrosshairConfig", config_hunks()), ("CrosshairRig", rig_hunks())):
        with open(os.path.join(ROOT, "before", name + ".lua"), "rb") as f:
            before = f.read().decode("utf-8")
        after = apply(before, hunks)
        data = after.encode("utf-8")
        with open(os.path.join(ROOT, "after", name + ".lua"), "wb") as f:
            f.write(data)
        with open(os.path.join(HERE, "hunks_" + name + ".json"), "w", encoding="utf-8") as f:
            json.dump([{"old_string": o, "new_string": n} for o, n in hunks], f, ensure_ascii=False, indent=1)
        b = before.encode("utf-8")
        out[name] = (len(b), csum(b), len(data), csum(data), len(hunks))
    for name, (bl, bs, al, as_, n) in out.items():
        print(f"{name}: {bl} B {bs} -> {al} B {as_} ({n} hunks)")


if __name__ == "__main__":
    main()
