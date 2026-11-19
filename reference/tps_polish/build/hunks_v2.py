#!/usr/bin/env python3
"""Third-person polish, round 2 (2026-11-12, after the on-screen check): small hunks on the live sources.

One list of hunks (find -> replace, 4 spaces = one tab) is applied here to the local copies (after/ -> after_v2/) and
is emitted as Lua (build/push_v2.lua) to paste into Studio, where the same text is applied to the live Source. Equal
checksums on both sides prove the typed text.

    python3 build/hunks_v2.py            # build after_v2/, print checksums, write build/push_v2.lua
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)

KIDPOSER = "ReplicatedStorage.Shared.Characters.KidPoser"
PUPPET = "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.Puppet"
VISUAL = "ReplicatedStorage.Shared.Config.CharacterVisualConfig"
ANIMATOR = "ReplicatedStorage.Shared.Characters.PuppetAnimator"

# (module, find, replace); indentation in 4-space steps (turned into tabs on both sides)
HUNKS = [
    (KIDPOSER,
     """    RecoilHead: number?, -- share of the rise the head nods back
}""",
     """    RecoilHead: number?, -- share of the rise the head nods back
    -- (2026-11-12, third-person polish: the on-screen check) true on a body whose torso is one piece (R6; set by Puppet):
    -- there the legs hang from the chest, so whatever leans the chest tips the whole body unless the legs turn back
    Rigid: boolean?,
}"""),
    (KIDPOSER,
     """        crouch(pose, SHOOT.Brace * brace * (0.4 + 0.6 * still))
        P[CHEST] -= (SHOOT.BraceChest + SHOOT.FireLean * clamp01(k.FireHold or 0)) * brace
        P[HEAD] += SHOOT.BraceChest * 0.6 * brace
        R[HIPL] -= SHOOT.BraceStance * brace * still
        R[HIPR] += SHOOT.BraceStance * brace * still""",
     """        crouch(pose, SHOOT.Brace * brace * (0.4 + 0.6 * still))
        local lean = (SHOOT.BraceChest + SHOOT.FireLean * clamp01(k.FireHold or 0)) * brace
        P[CHEST] -= lean
        P[HEAD] += SHOOT.BraceChest * 0.6 * brace
        R[HIPL] -= SHOOT.BraceStance * brace * still
        R[HIPR] += SHOOT.BraceStance * brace * still
        -- (2026-11-12, the on-screen check) on a one-piece torso the lean tipped the legs along: the body stood like a
        -- leaning plank. The legs turn back by the lean there (by LegCounter of it on a jointed body). Standing still,
        -- the left foot goes forward and the right one back (Stagger): a shooter's stance; the ankles keep the feet flat
        local counter = lean * (if k.Rigid == true then 1 else (SHOOT.LegCounter or 0))
        local stagger = (SHOOT.Stagger or 0) * brace * still
        local behind = stagger * (SHOOT.StaggerBack or 1)
        P[HIPL] += counter + stagger
        P[ANL] -= counter + stagger
        P[HIPR] += counter - behind
        P[ANR] -= counter - behind"""),
    (KIDPOSER,
     """        P[CHEST] += (k.RecoilTorso or 0) * rise
        P[HEAD] += (k.RecoilHead or 0) * rise""",
     """        local rock = (k.RecoilTorso or 0) * rise
        P[CHEST] += rock
        P[HEAD] += (k.RecoilHead or 0) * rise
        if k.Rigid == true then
            -- (2026-11-12, the on-screen check) a one-piece torso: the legs stay planted while it rocks back (they swung
            -- forward with it, the feet skating a fifth of a stud on a heavy shot)
            P[HIPL] -= rock
            P[HIPR] -= rock
        end"""),
    (PUPPET,
     """    if (kidMode ~= "Hidden" or eyeHidden) and avatar ~= nil then
        KidPoser.solve(anim.Kid, self._kidPose)""",
     """    if (kidMode ~= "Hidden" or eyeHidden) and avatar ~= nil then
        -- (2026-11-12, third-person polish) a one-piece torso (R6): KidPoser keeps its legs from tipping with the chest
        anim.Kid.Rigid = avatar.Skeleton.Rig == "R6"
        KidPoser.solve(anim.Kid, self._kidPose)"""),
    (VISUAL,
     """            BraceStance = 0.05, -- radians each leg stands out (feet apart), standing still""",
     """            BraceStance = 0.05, -- radians each leg stands out (feet apart), standing still
            -- (2026-11-12, the on-screen check) standing still the left foot goes forward by Stagger radians and the
            -- right one back by StaggerBack of it. LegCounter: how much of the chest's lean the legs turn back on a
            -- jointed (R15) body; a one-piece (R6) torso always gets all of it, or the whole body tips like a plank
            Stagger = 0.16,
            StaggerBack = 0.75,
            LegCounter = 0,"""),
    (ANIMATOR,
     """        _fireHold: number,
""",
     """        _fireHold: number,
        _brace: number, -- (2026-11-12) the firing stance's own blend (the inspect's arm hold raises Kid.AimBlend, not this)
"""),
    (ANIMATOR,
     """    self._fireHold = 0
""",
     """    self._fireHold = 0
    self._brace = 0
"""),
    (ANIMATOR,
     """        self._fireHold = damp(self._fireHold, if firing then 1 else 0, if firing then shoot.FireHoldIn else shoot.FireHoldOut, dt)
        kid.Brace, kid.FireHold = kid.AimBlend, self._fireHold""",
     """        self._fireHold = damp(self._fireHold, if firing then 1 else 0, if firing then shoot.FireHoldIn else shoot.FireHoldOut, dt)
        -- (2026-11-12, the on-screen check) its own blend: Kid.AimBlend is raised by the inspect's arm hold further down
        -- and kept from frame to frame, so the stance leaked into a weapon inspect (the body leaned while showing the gun)
        self._brace = damp(self._brace, if aiming then 1 else 0, KID.AimLambda, dt)
        kid.Brace, kid.FireHold = self._brace, self._fireHold"""),
]


def tabs(text: str) -> str:
    out = []
    for line in text.split("\n"):
        n = 0
        while line.startswith("    ", n * 4):
            n += 1
        out.append("\t" * n + line[n * 4:])
    return "\n".join(out)


def checksum(data: bytes) -> int:
    h = 0
    for c in data:
        h = (h * 31 + c) % 4294967296
    return h


def main() -> None:
    src_dir = os.path.join(ROOT, sys.argv[1] if len(sys.argv) > 1 else "after")
    out_dir = os.path.join(ROOT, sys.argv[2] if len(sys.argv) > 2 else "after_v2")
    os.makedirs(out_dir, exist_ok=True)
    sources = {}
    for module, find, replace in HUNKS:
        if module not in sources:
            with open(os.path.join(src_dir, module + ".lua"), "rb") as f:
                sources[module] = f.read().decode("utf-8")
        text = sources[module]
        find_t, replace_t = tabs(find), tabs(replace)
        n = text.count(find_t)
        if n != 1:
            raise SystemExit(f"{module}: expected 1 match, found {n}: {find_t[:60]!r}")
        sources[module] = text.replace(find_t, replace_t)
    for module, text in sources.items():
        before = open(os.path.join(src_dir, module + ".lua"), "rb").read()
        after = text.encode("utf-8")
        with open(os.path.join(out_dir, module + ".lua"), "wb") as f:
            f.write(after)
        print(f"{module}\t{len(before)} / {checksum(before)}\t{len(after)} / {checksum(after)}")
    # the same hunks as Lua, for Studio
    lines = ["local HUNKS = {"]
    for module, find, replace in HUNKS:
        assert "]==]" not in find and "]==]" not in replace
        lines.append("\t{ " + repr(module).replace("'", '"') + ",")
        lines.append("[==[" + find + "]==],")
        lines.append("[==[" + replace + "]==] },")
    lines.append("}")
    with open(os.path.join(HERE, "push_v2.lua"), "w") as f:
        f.write("\n".join(lines) + "\n")
    print("wrote build/push_v2.lua", sum(len(h[1]) + len(h[2]) for h in HUNKS), "chars of hunks")


if __name__ == "__main__":
    main()
