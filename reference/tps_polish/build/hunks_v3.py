#!/usr/bin/env python3
"""Third-person polish, round 3 (2026-11-12, overnight, from the live pass): the squid over speckled ink.

Measured in a bot duel at 51 frames a second, swimming along the edge of enemy ink: the state changed 20 times in 6 s
(11 runs of 4 frames or fewer), the swim mound and the swimmer's ghost switched on / off 22 times, and the mantle
jumped up to 2.16 studs in one frame. Round 1's hold covered only own ink -> bare ground. Now the hold also covers a
speckle of ENEMY ink (EnemyHold), and a squid on the surface dives only after EnterHold seconds of swimming.

    python3 build/hunks_v3.py     # after/ -> after_v3/, specs/ -> specs_v3/, checksums, build/push_v3.lua
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from hunks_v2 import tabs, checksum  # noqa: E402

ANIMATOR = "ReplicatedStorage.Shared.Characters.PuppetAnimator"
VISUAL = "ReplicatedStorage.Shared.Config.CharacterVisualConfig"
SPEC = "ServerStorage.Tests.Characters.ThirdPersonPolish.spec"

HUNKS = [
    (ANIMATOR,
     """        _swimHold: number,
""",
     """        _swimHold: number,
        _swimFor: number, -- (2026-11-12, round 3) seconds of swimming in a row, for the dive's EnterHold
        _visState: number?, -- ... the state last drawn as it is (not held, not waiting to dive)
"""),
    (ANIMATOR,
     """    self._visSubmerged = false
    self._swimHold = 0
""",
     """    self._visSubmerged = false
    self._swimHold = 0
    self._swimFor = 0
    self._visState = nil
"""),
    (ANIMATOR,
     """    if polish ~= nil and polish.ExitHold > 0 then
        if drawn == "Swim" and under then
            self._swimHold = polish.ExitHold
        elseif self._swimHold > 0 then
            self._swimHold -= dt
            if self._stateId == ID.SquidDry and self._swimHold > 0 then
                drawn, under = "Swim", true
            else
                self._swimHold = 0
            end
        end
    end
""",
     """    if polish ~= nil and polish.ExitHold > 0 then
        -- (2026-11-12, round 3: in a bot duel the swim mound and the ghost switched 22 times in 6 s along the edge of
        -- enemy ink) the same hold over a speckle of ENEMY ink (EnemyHold), and a squid that is on the surface dives
        -- only after EnterHold s of swimming (a speckle of its own ink dived it for two or three frames)
        local stateId = self._stateId
        local longest = math.max(polish.ExitHold, polish.EnemyHold or 0)
        if drawn == "Swim" and under then
            self._swimFor += dt
            local enter = polish.EnterHold or 0
            local last = self._visState
            if enter > 0 and self._swimFor < enter and self._swimHold <= 0 and (last == ID.SquidDry or last == ID.SquidEnemyInk) then
                drawn, under = "Ground", false
            else
                self._swimHold = longest
                self._visState = stateId
            end
        else
            self._swimFor = 0
            if self._swimHold > 0 then
                self._swimHold -= dt
                local allowed = if stateId == ID.SquidEnemyInk
                    then (polish.EnemyHold or polish.ExitHold)
                    elseif stateId == ID.SquidDry then polish.ExitHold
                    else 0
                if self._swimHold > 0 and longest - self._swimHold < allowed then
                    drawn, under = "Swim", true
                else
                    self._swimHold = 0
                end
            end
            if self._swimHold <= 0 then
                self._visState = stateId
            end
        end
    end
"""),
    (ANIMATOR,
     """        self._edgeMode = nil -- (2026-11-11, third-person polish) the form change itself gets no ink-edge bounce
""",
     """        self._edgeMode = nil -- (2026-11-11, third-person polish) the form change itself gets no ink-edge bounce
        self._visState = nil -- (2026-11-12) ... and its first dive does not wait (EnterHold is for a squid on the surface)
"""),
    (VISUAL,
     """            ExitHold = 0.06, -- s a swimmer stays under after leaving the ink for bare ground (0 = at once)
""",
     """            ExitHold = 0.06, -- s a swimmer stays under after leaving the ink for bare ground (0 = at once)
            -- (2026-11-12, round 3: the live pass) ... and over a speckle of ENEMY ink; EnterHold: s of swimming before a
            -- squid on the surface dives (a speckle of its own ink no longer dives it). ExitHold = 0 turns all three off.
            EnemyHold = 0.1,
            EnterHold = 0.09,
"""),
    (SPEC,
     """            -- back into the ink: at once (no hold on the way in), with a squash
            local diveLow = run(ID.SquidSwimming, SWIM_SPEED, 1)
""",
     """            -- back into the ink: after EnterHold s of swimming (2026-11-12: a speckle of ink does not dive it), with a squash
            local diveLow = run(ID.SquidSwimming, SWIM_SPEED, math.ceil((SQUID.EnterHold or 0) / DT) + 1)
"""),
    (SPEC,
     """            t.expect((anim :: any)._edge).toBe(0)
        end)
""",
     """            t.expect((anim :: any)._edge).toBe(0)
        end)

        -- (2026-11-12, round 3) Measured in a bot duel: along the edge of enemy ink the state changed every 2 to 4 frames
        -- and the swim mound and the ghost switched 22 times in 6 seconds.
        t.it("rides out speckles of enemy ink and of its own ink (no mound flicker), and still follows a real change", function()
            if SQUID == nil or SQUID.ExitHold <= 0 or (SQUID.EnemyHold or 0) <= 0 or (SQUID.EnterHold or 0) <= 0 then
                return
            end
            local anim = PuppetAnimator.new()
            anim:Reset(ID.SquidSwimming)
            local feet = Vector3.zero
            local function run(state: number, frames: number): number
                local flips = 0
                for _ = 1, frames do
                    feet += Vector3.new(0, 0, -SWIM_SPEED) * DT
                    local before = anim.MoundVisible
                    anim:Step(input(state, feet))
                    if anim.MoundVisible ~= before then
                        flips += 1
                    end
                end
                return flips
            end
            run(ID.SquidSwimming, 40)
            t.expect(anim.MoundVisible).toBe(true)
            -- its own ink with speckles of enemy ink, as the states came in the duel
            local flips = 0
            for _, piece in { { 3, 12 }, { 3, 4 }, { 2, 17 }, { 3, 4 }, { 4, 3 }, { 5, 9 } } do
                flips += run(ID.SquidEnemyInk, piece[1])
                flips += run(ID.SquidSwimming, piece[2])
            end
            t.expect(flips).toBe(0)
            t.expect(anim.MoundVisible).toBe(true)
            t.expect(anim.SquidGhost).toBe(true)
            -- enemy ink for real brings it up, once
            t.expect(run(ID.SquidEnemyInk, 40)).toBe(1)
            t.expect(anim.MoundVisible).toBe(false)
            -- enemy ink with speckles of its own ink: it stays up
            flips = 0
            for _, piece in { { 2, 10 }, { 3, 12 }, { 4, 9 } } do
                flips += run(ID.SquidSwimming, piece[1])
                flips += run(ID.SquidEnemyInk, piece[2])
            end
            t.expect(flips).toBe(0)
            t.expect(anim.MoundVisible).toBe(false)
            -- its own ink for real takes it down, once
            t.expect(run(ID.SquidSwimming, 40)).toBe(1)
            t.expect(anim.MoundVisible).toBe(true)
        end)
"""),
]


def main() -> None:
    sources, origin = {}, {}
    for module, find, replace in HUNKS:
        if module not in sources:
            folder = "specs" if module == SPEC else "after"
            origin[module] = folder
            with open(os.path.join(ROOT, folder, module + ".lua"), "rb") as f:
                sources[module] = f.read().decode("utf-8")
        text = sources[module]
        find_t, replace_t = tabs(find), tabs(replace)
        n = text.count(find_t)
        if n != 1:
            raise SystemExit(f"{module}: expected 1 match, found {n}: {find_t[:70]!r}")
        sources[module] = text.replace(find_t, replace_t)
    for module, text in sources.items():
        folder = origin[module]
        before = open(os.path.join(ROOT, folder, module + ".lua"), "rb").read()
        after = text.encode("utf-8")
        out_dir = os.path.join(ROOT, folder + "_v3")
        os.makedirs(out_dir, exist_ok=True)
        with open(os.path.join(out_dir, module + ".lua"), "wb") as f:
            f.write(after)
        print(f"{module}\t{len(before)} / {checksum(before)}\t{len(after)} / {checksum(after)}")
    lines = ["local HUNKS = {"]
    for module, find, replace in HUNKS:
        assert "]==]" not in find and "]==]" not in replace
        assert not find.startswith("\n") and not replace.startswith("\n")  # a long string drops a leading newline
        lines.append("\t{ \"" + module + "\",")
        lines.append("[==[" + find + "]==],")
        lines.append("[==[" + replace + "]==] },")
    lines.append("}")
    with open(os.path.join(HERE, "push_v3.lua"), "w") as f:
        f.write("\n".join(lines) + "\n")
    print("wrote build/push_v3.lua")


if __name__ == "__main__":
    main()
