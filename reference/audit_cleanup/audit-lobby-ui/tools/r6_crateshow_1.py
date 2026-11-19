# Round 6 (ROUND6.md "audit-lobby-ui" 2), client_ui_meta#31: the crate show skips its heavy effects at the low-detail tier.
# handle:SetLod exists only when play() gets opts.LiveLod = true (CrateController's LiveLod switch, default false), so
# by default nothing changes: CrateController finds no SetLod on a real show, exactly as before.
# "Lite" on a Full show: everything its Full build added that a Lite build leaves out (marked heavy while it is built:
# the Default loop's Full-only block, a style's whole Full build) is put away once and not drawn again; heavy one-shots
# stop; the guns go; a style hides its own heavy parts (ctx.LiteNow); the ink trails are dropped. One way: nothing is
# created after play, so a Lite show stays Lite ("Full" -> false), and the CrateInk one-shots never pile up on a resume.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Crates.CrateShow"
TAG = "(audit 2026-11-14, round 6, client_ui_meta#31)"
HUNKS = [
    (
        "\t  handle:Shake(now?) -> Vector3              the opener's camera shake at now (studs; session.js shake)\n",
        "\t  handle:Shake(now?) -> Vector3              the opener's camera shake at now (studs; session.js shake)\n"
        "\t  handle:SetLod(lod) -> boolean              " + TAG + " only when opts.LiveLod: \"Lite\" on a\n"
        "\t                                             Full show puts its heavy effects away for the rest of the show\n"
        "\t                                             (true); \"Full\" is true only while it is still Full (Lite stays Lite)\n",
    ),
    (
        "\tEffects: CrateInk.Effects?,\n}\n",
        "\tEffects: CrateInk.Effects?,\n"
        "\t-- " + TAG + " true: the handle gets SetLod (CrateController.LiveLod); nil / false: no SetLod\n"
        "\tLiveLod: boolean?,\n"
        "}\n",
    ),
    (
        "\tShake: (self: Handle, now: number?) -> Vector3,\n\tTimes: CrateMath.Times,\n",
        "\tShake: (self: Handle, now: number?) -> Vector3,\n"
        "\tSetLod: ((self: Handle, lod: string) -> boolean)?, -- " + TAG + " only with opts.LiveLod\n"
        "\tTimes: CrateMath.Times,\n",
    ),
    (
        "type OneShot = { At: number, Name: string, Fire: () -> () }\n",
        "type OneShot = { At: number, Name: string, Fire: () -> (), Heavy: boolean? } -- Heavy: " + TAG + " Full-only\n",
    ),
    (
        "\tlocal ink: CrateInk.Effects? = if opts.Effects ~= nil and not lite then opts.Effects else nil -- (crate VFX v2)\n",
        "\tlocal ink: CrateInk.Effects? = if opts.Effects ~= nil and not lite then opts.Effects else nil -- (crate VFX v2)\n"
        "\t-- " + TAG + " what a Full build adds that a Lite build leaves out is marked\n"
        "\t-- heavy while it is built (Building); handle:SetLod(\"Lite\") turns Skip on and the heavy part is not drawn again\n"
        "\tlocal heavy: { Skip: boolean, Building: boolean, Effects: { [any]: boolean } } = { Skip = false, Building = false, Effects = {} }\n",
    ),
    (
        "\tlocal function addEffect(effect: CrateFx.Effect)\n\t\ttable.insert(effects, effect)\n\tend\n"
        "\tlocal function oneShot(at: number, name: string, fire: () -> ())\n"
        "\t\ttable.insert(oneShots, { At = at, Name = name, Fire = fire })\n\tend\n",
        "\tlocal function addEffect(effect: CrateFx.Effect)\n\t\ttable.insert(effects, effect)\n"
        "\t\tif heavy.Building then\n"
        "\t\t\theavy.Effects[effect] = true -- " + TAG + "\n"
        "\t\tend\n"
        "\tend\n"
        "\tlocal function oneShot(at: number, name: string, fire: () -> ())\n"
        "\t\ttable.insert(oneShots, { At = at, Name = name, Fire = fire, Heavy = heavy.Building })\n\tend\n",
    ),
    (
        "\tif style ~= nil then\n\t\tstyled = style.build({\n",
        "\tif style ~= nil then\n"
        "\t\theavy.Building = not lite -- " + TAG + " a style's Full build is all Full-only\n"
        "\t\tstyled = style.build({\n",
    ),
    (
        "\t\t\tInk = ink, -- (crate VFX v2)\n\t\t\tOpenerPosition = opts.OpenerPosition,\n\t\t})\n\tend\n",
        "\t\t\tInk = ink, -- (crate VFX v2)\n\t\t\tOpenerPosition = opts.OpenerPosition,\n"
        "\t\t\t-- " + TAG + " true once handle:SetLod(\"Lite\") ran: the style stops drawing\n"
        "\t\t\t-- its own heavy parts (Koi: the spirits, the chest light, the gun)\n"
        "\t\t\tLiteNow = function(): boolean\n"
        "\t\t\t\treturn heavy.Skip\n"
        "\t\t\tend,\n"
        "\t\t})\n"
        "\t\theavy.Building = false\n"
        "\tend\n",
    ),
    (
        "\t\tif not lite then\n\t\t\t-- landing (crate-type colour): marker, then the landing ring and the open ring, on one part\n",
        "\t\tif not lite then\n"
        "\t\t\theavy.Building = true -- " + TAG + " this block is Full-only\n"
        "\t\t\t-- landing (crate-type colour): marker, then the landing ring and the open ring, on one part\n",
    ),
    (
        "\t\t\trun.Gun = CrateReveal.gun(item.ItemId, item.SkinId, folder, gunLength)\n\t\telseif beam ~= nil then\n",
        "\t\t\trun.Gun = CrateReveal.gun(item.ItemId, item.SkinId, folder, gunLength)\n"
        "\t\t\theavy.Building = false\n"
        "\t\telseif beam ~= nil then\n",
    ),
    (
        "\t\t\tif gun ~= nil then\n\t\t\t\tgun.Show(pose.Gun, pose.GunScale)\n",
        "\t\t\tif gun ~= nil and not heavy.Skip then -- " + TAG + " set Lite: no gun\n"
        "\t\t\t\tgun.Show(pose.Gun, pose.GunScale)\n",
    ),
    (
        "\t\tfor _, effect in effects do\n\t\t\teffect.Step(t, frame)\n\t\tend\n",
        "\t\tfor _, effect in effects do\n"
        "\t\t\tif not (heavy.Skip and heavy.Effects[effect]) then -- " + TAG + "\n"
        "\t\t\t\teffect.Step(t, frame)\n"
        "\t\t\tend\n"
        "\t\tend\n",
    ),
    (
        "\t\t\tif shot.At > lastT and shot.At <= t then\n",
        "\t\t\tif shot.At > lastT and shot.At <= t and not (heavy.Skip and shot.Heavy) then -- " + TAG + "\n",
    ),
    (
        "\t\treturn CrateShow.shakeAt(times, t, best)\n\tend\n\n",
        "\t\treturn CrateShow.shakeAt(times, t, best)\n\tend\n\n"
        "\t-- " + TAG + " CrateController's Full / Lite switch on a running show\n"
        "\t-- (only with opts.LiveLod). \"Lite\" on a Full build: each heavy effect is stepped once at t = -1 (before all of\n"
        "\t-- them: each hides itself there) and not again, the guns go, a style hides its own heavy parts on its next Step\n"
        "\t-- (LiteNow), the ink trails are dropped (CrateInk.crate's key .. \":Trail\"); the crate and its card play on. One\n"
        "\t-- way: nothing is created after play, so \"Full\" is true only for a show that is still Full.\n"
        "\tif opts.LiveLod == true then\n"
        "\t\thandle.SetLod = function(_self: Handle, level: string): boolean\n"
        "\t\t\tif level ~= \"Lite\" then\n"
        "\t\t\t\treturn level == \"Full\" and not lite and not heavy.Skip\n"
        "\t\t\tend\n"
        "\t\t\tif lite or heavy.Skip or done then\n"
        "\t\t\t\treturn true\n"
        "\t\t\tend\n"
        "\t\t\theavy.Skip = true\n"
        "\t\t\ttable.clear(frame.Parts)\n"
        "\t\t\ttable.clear(frame.CFrames)\n"
        "\t\t\tfor effect in heavy.Effects do\n"
        "\t\t\t\tpcall(effect.Step, -1, frame)\n"
        "\t\t\tend\n"
        "\t\t\tfor _, run in runs do\n"
        "\t\t\t\tif run.Gun ~= nil and run.GunShown then\n"
        "\t\t\t\t\trun.GunShown = false;\n"
        "\t\t\t\t\t(run.Gun :: CrateReveal.Gun).Show(nil, 1)\n"
        "\t\t\t\tend\n"
        "\t\t\tend\n"
        "\t\t\tif ink ~= nil then\n"
        "\t\t\t\tlocal inkApi = ink :: CrateInk.Effects\n"
        "\t\t\t\tfor k = 1, count do\n"
        "\t\t\t\t\tpcall(inkApi.Drop, folder.Name .. \":\" .. k .. \":Trail\")\n"
        "\t\t\t\tend\n"
        "\t\t\tend\n"
        "\t\t\tif #frame.Parts > 0 then\n"
        "\t\t\t\tWorkspace:BulkMoveTo(frame.Parts, frame.CFrames, Enum.BulkMoveMode.FireCFrameChanged)\n"
        "\t\t\tend\n"
        "\t\t\treturn true\n"
        "\t\tend\n"
        "\tend\n\n",
    ),
    (
        "\t\t\tLod = if lite then \"Lite\" else \"Full\",\n",
        "\t\t\tLod = if lite or heavy.Skip then \"Lite\" else \"Full\", -- " + TAG + " a show set Lite says Lite\n",
    ),
]
