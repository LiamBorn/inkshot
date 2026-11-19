# Round 6, client_ui_meta#31 (with tools/r6_crateshow_1.py): a Koi show set Lite mid-show (CrateShow's handle:SetLod,
# only with CrateController.LiveLod on) stops drawing the heavy parts Koi poses itself: the koi spirits, the chest's
# GlowLight and the gun. CrateShow stops the effects Koi added through ctx.AddEffect / ctx.OneShot. ctx.LiteNow is
# false until then (and nil from older callers), so by default every line runs as before.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Crates.Styles.Koi"
TAG = "(audit 2026-11-14, round 6, client_ui_meta#31)"
HUNKS = [
    (
        "\tsplats, globs, glow sprite or lights.\n",
        "\tsplats, globs, glow sprite or lights.\n"
        "\t" + TAG + " ctx.LiteNow() true (CrateShow's handle:SetLod(\"Lite\") on a Full show):\n"
        "\tfrom the next Step the spirits, the chest light and the gun stop (CrateShow stops the effects added here).\n",
    ),
    (
        "\tOneShot: (at: number, name: string, fire: () -> ()) -> (),\n}\n",
        "\tOneShot: (at: number, name: string, fire: () -> ()) -> (),\n"
        "\tLiteNow: (() -> boolean)?, -- " + TAG + " true once CrateShow's handle:SetLod(\"Lite\") ran\n"
        "}\n",
    ),
    (
        "\t\tlocal s = run.Scale\n\t\t-- body: fall (no tumble, a quarter-turn yaw into place), heavy land, charge hops, slam, sink\n",
        "\t\tlocal s = run.Scale\n"
        "\t\tlocal skip = ctx.LiteNow ~= nil and (ctx.LiteNow :: () -> boolean)() -- " + TAG + " set Lite\n"
        "\t\t-- body: fall (no tumble, a quarter-turn yaw into place), heavy land, charge hops, slam, sink\n",
    ),
    (
        "\t\t\tlocal on = glowLevel > 0.02\n",
        "\t\t\tlocal on = glowLevel > 0.02 and not skip -- " + TAG + " off once set Lite\n",
    ),
    (
        "\t\t\tif gun ~= nil then\n\t\t\t\tlocal cf = CFrame.new(at)\n",
        "\t\t\tif gun ~= nil and not skip then -- " + TAG + " set Lite: no gun\n"
        "\t\t\t\tlocal cf = CFrame.new(at)\n",
    ),
    (
        "\t\t\t\tgun.Show(if visible then cf else nil, size)\n\t\t\t\trun.GunShown = visible\n\t\t\tend\n",
        "\t\t\t\tgun.Show(if visible then cf else nil, size)\n\t\t\t\trun.GunShown = visible\n"
        "\t\t\telseif gun ~= nil and run.GunShown then\n"
        "\t\t\t\trun.GunShown = false\n"
        "\t\t\t\tgun.Show(nil, 1)\n"
        "\t\t\tend\n",
    ),
    (
        "\t\t\tstepFish(run, fish, t, moves)\n",
        "\t\t\tstepFish(run, fish, if skip then -1 else t, moves) -- " + TAG + " set Lite: the spirits go\n",
    ),
]
