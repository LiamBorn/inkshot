# Round 6, client_ui_meta#31 (with r6_crateshow_1 / r6_koi_1): CrateController.LiveLod (default false = today: a show
# keeps the LOD it started with). On: the shows are played with opts.LiveLod, so CrateShow's handle has SetLod and the
# existing evaluateLod branch reaches a running show; the entry keeps the LOD the show really took (SetLod false = a
# Lite show that can't go Full stays Lite). A stand-in show module with its own SetLod is called as before.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.CrateController"
TAG = "(audit 2026-11-14, round 6, client_ui_meta#31)"
HUNKS = [
    (
        "\t    A Full <-> Lite change reaches a running show only through handle:SetLod when CrateShow has it.\n",
        "\t    A Full <-> Lite change reaches a running show only through handle:SetLod when CrateShow has it.\n"
        "\t    " + TAG + " CrateShow has it only while LiveLod is on: Full -> Lite in place\n"
        "\t    (its heavy effects stop for the rest of the show); a Lite show stays Lite (SetLod false: the entry keeps Lite).\n",
    ),
    (
        "CrateController.CameraShake = true -- the opener's camera shake (handle:Shake, session.js shake); false = off\n",
        "CrateController.CameraShake = true -- the opener's camera shake (handle:Shake, session.js shake); false = off\n"
        "-- " + TAG + " LiveLod: the LOD reaches a running show. On: shows are played\n"
        "-- with opts.LiveLod, so one that drifts past the Full radius or loses its Full slot stops drawing its heavy effects\n"
        "-- (particles, globs, splats, glow, lights, ink, gun, koi spirits) for the rest of the show and the \"3 Full at most\"\n"
        "-- budget holds. Off (default = before the audit): a show keeps the LOD it started with.\n"
        "CrateController.LiveLod = false\n",
    ),
    (
        "\t\tEffects = crateInk(), -- (crate VFX v2)\n",
        "\t\tEffects = crateInk(), -- (crate VFX v2)\n"
        "\t\tLiveLod = CrateController.LiveLod == true, -- " + TAG + " CrateShow's SetLod\n",
    ),
    (
        "\t\t\t\tlocal ok = pcall(handle.SetLod, handle, lod)\n\t\t\t\tif ok then\n",
        "\t\t\t\tlocal ok, took = pcall(handle.SetLod, handle, lod)\n"
        "\t\t\t\tif ok and took ~= false then -- " + TAG + " false: it can't (Lite stays Lite)\n",
    ),
]
