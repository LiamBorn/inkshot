"""Quick Melee hunks for StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController."""

HUNKS = [
    (
        "local InspectMotion = require(ReplicatedStorage.Shared.Characters.InspectMotion)\n",
        "local InspectMotion = require(ReplicatedStorage.Shared.Characters.InspectMotion)\n"
        "local MeleeConfig = require(ReplicatedStorage.Shared.Config.MeleeConfig) -- (2026-10-14, GameplayNew quick melee)\n"
        "local MeleeMotion = require(ReplicatedStorage.Shared.Characters.MeleeMotion) -- (2026-10-14, GameplayNew quick melee)\n",
    ),
    (
        "local function onAttribute(entry: Entry, name: string)\n",
        "-- (2026-10-14, GameplayNew quick melee) Another combatant's gun-butt swing (record attribute MeleeAt: the server time it\n"
        "-- started, WeaponService/Melee) plays from now - MeleeAt; one already over is not played. The local character's swing is\n"
        "-- WeaponController's (PlayAction \"Melee\" at the press), never its own record's.\n"
        "local function applyMelee(entry: Entry)\n"
        "\tlocal puppet = entry.Puppet\n"
        "\tif puppet.IsLocal then\n"
        "\t\treturn\n"
        "\tend\n"
        "\tlocal startedAt = recordNumber(entry.Binding.Record, MeleeConfig.Attribute)\n"
        "\tif startedAt == nil then\n"
        "\t\treturn\n"
        "\tend\n"
        "\tlocal elapsed = math.max(Workspace:GetServerTimeNow() - startedAt, 0)\n"
        "\tif elapsed < MeleeMotion.Duration then\n"
        "\t\tpuppet.Animator:PlayAction(\"Melee\", { Elapsed = elapsed })\n"
        "\tend\n"
        "end\n"
        "\n"
        "local function onAttribute(entry: Entry, name: string)\n",
    ),
    (
        "\telseif name == ATTR.InspectEndsAt then\n\t\tapplyInspect(entry) -- (2026-10-10, gun inspect)\n",
        "\telseif name == ATTR.InspectEndsAt then\n\t\tapplyInspect(entry) -- (2026-10-10, gun inspect)\n"
        "\telseif name == MeleeConfig.Attribute then\n\t\tapplyMelee(entry) -- (2026-10-14, GameplayNew quick melee)\n",
    ),
]
