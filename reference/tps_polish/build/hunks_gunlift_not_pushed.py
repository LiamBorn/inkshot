#!/usr/bin/env python3
"""Third-person polish, round 3 (2026-11-12, overnight): the gun rides up in the hand while the firing stance is up.

The user on 2026-11-11: "When the player wants to fire make it so that they can see the weapon of the gun". The camera
move built for that left the gun behind the R6 right arm (only the muzzle tip showed). This is the recommended option
of "Finding 1", taken behind its switch (CharacterVisualConfig.Polish.Shoot.GunLift = 0) for the user to confirm.

    python3 build/hunks_v3.py [lift]     # after/ -> after_v3/, checksums, build/push_v3.lua (default lift 0.45)
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from hunks_v2 import tabs, checksum  # noqa: E402

PUPPET = "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.Puppet"
VISUAL = "ReplicatedStorage.Shared.Config.CharacterVisualConfig"
LIFT = sys.argv[1] if len(sys.argv) > 1 else "0.45"

HUNKS = [
    (PUPPET,
     """    return if recoil ~= nil and recoil.Enabled == true then recoil else nil
end)()
""",
     """    return if recoil ~= nil and recoil.Enabled == true then recoil else nil
end)()
-- (2026-11-12, third-person polish round 3) the firing stance's numbers (Polish.Shoot.GunLift); nil while it is off
local SHOOT = (function(): any
    local polish = (CharacterVisualConfig :: any).Polish
    local shoot = if polish ~= nil then polish.Shoot else nil
    return if shoot ~= nil and shoot.Enabled == true then shoot else nil
end)()
"""),
    (PUPPET,
     """local function gunKick(kid: KidPoser.Params): CFrame?
    local config = RECOIL
    local rise = kid.RecoilRise
    if config == nil or rise == nil or (rise == 0 and (kid.RecoilSide or 0) == 0) then
        return nil
    end
    return CFrame.Angles(rise * config.WristShare, kid.RecoilSide or 0, 0)
end""",
     """local function gunKick(kid: KidPoser.Params): CFrame?
    local config = RECOIL
    local rise = kid.RecoilRise
    local kicked = config ~= nil and rise ~= nil and (rise ~= 0 or (kid.RecoilSide or 0) ~= 0)
    -- (2026-11-12, round 3; the user: "When the player wants to fire make it so that they can see the weapon of the
    -- gun") the firing stance raises the gun in the hand (Polish.Shoot.GunLift, studs along the grip's up): on R6 the
    -- arm hid all but the muzzle tip from the 3RD PERSON camera. The free hand reaches for the raised gun (placeKid).
    local shoot = SHOOT
    local lift = if shoot ~= nil and type(shoot.GunLift) == "number" then shoot.GunLift * (kid.Brace or 0) else 0
    if not kicked and lift == 0 then
        return nil
    end
    local turn = if kicked then CFrame.Angles((rise :: number) * config.WristShare, kid.RecoilSide or 0, 0) else CFrame.identity
    return if lift ~= 0 then CFrame.new(0, lift, 0) * turn else turn
end"""),
    (VISUAL,
     """            LegCounter = 0,
""",
     """            LegCounter = 0,
            -- (2026-11-12, round 3; the user on 2026-11-11: "When the player wants to fire make it so that they can see
            -- the weapon of the gun") studs the gun rides up in the hand while the firing stance is up. On R6 the arm
            -- hid all but the muzzle tip from the 3RD PERSON camera. 0 = level with the fist, as before (the switch).
            GunLift = %s,
""" % LIFT),
]


def main() -> None:
    src_dir = os.path.join(ROOT, "after")
    out_dir = os.path.join(ROOT, "after_v3")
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
    print("wrote build/push_v3.lua, lift", LIFT)


if __name__ == "__main__":
    main()
