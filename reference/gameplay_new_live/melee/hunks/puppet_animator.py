"""Quick Melee hunks for ReplicatedStorage.Shared.Characters.PuppetAnimator (exact strings, tabs)."""

HUNKS = [
    (
        "local InspectMotion = require(script.Parent.InspectMotion)\n",
        "local InspectMotion = require(script.Parent.InspectMotion)\n"
        "local MeleeMotion = require(script.Parent.MeleeMotion) -- (2026-10-14, GameplayNew quick melee)\n",
    ),
    (
        "\t| \"InspectEnd\"\n",
        "\t| \"InspectEnd\"\n"
        "\t| \"Melee\" -- (2026-10-14, GameplayNew quick melee) { Elapsed: number? }: the gun-butt swing (MeleeMotion)\n",
    ),
    (
        "\t\t_inspectLast: InspectMotion.Pose, -- the inspect pose of the last Step (where a fade starts)\n",
        "\t\t_inspectLast: InspectMotion.Pose, -- the inspect pose of the last Step (where a fade starts)\n"
        "\t\t_meleeT: number, -- (2026-10-14, quick melee) seconds into the swing (MeleeMotion), < 0 = none\n",
    ),
    (
        "\tself._inspectFadeTime = InspectConfig.CancelBlend\n\tself._inspectLast = INSPECT_REST\n",
        "\tself._inspectFadeTime = InspectConfig.CancelBlend\n\tself._inspectLast = INSPECT_REST\n"
        "\tself._meleeT = -1 -- (2026-10-14, quick melee)\n",
    ),
    (
        "\telseif action == \"Dodge\" then\n",
        "\telseif action == \"Melee\" then\n"
        "\t\t-- (2026-10-14, GameplayNew quick melee) the gun-butt swing from Elapsed s (MeleeMotion; a remote one seen late\n"
        "\t\t-- starts part-way); it takes the gun out of an inspect at once, like a shot\n"
        "\t\tlocal elapsed = if data ~= nil then data.Elapsed else nil\n"
        "\t\tself._meleeT = if type(elapsed) == \"number\" and elapsed == elapsed then math.max(elapsed, 0) else 0\n"
        "\t\tendInspect(self, true)\n"
        "\telseif action == \"Dodge\" then\n",
    ),
    (
        "\tkid.InspectWeight = inspectWeight -- (2026-10-11, walk anim polish) the free hand lets go of the turning gun\n",
        "\tkid.InspectWeight = inspectWeight -- (2026-10-11, walk anim polish) the free hand lets go of the turning gun\n"
        "\t-- (2026-10-14, GameplayNew quick melee) the swing rides the same gun channels (CharacterVisualController turns the\n"
        "\t-- held gun in the hand by Kid.InspectGun and hands Kid.InspectView to the first-person ViewGun), holds the arm up in\n"
        "\t-- the aim pose, twists the aim and lets the free hand go (KidPoser's two-handed hold); it ends with the kid form\n"
        "\tlocal meleeT = self._meleeT\n"
        "\tif meleeT >= 0 then\n"
        "\t\tif meleeT >= MeleeMotion.Duration or info.Form ~= \"Kid\" then\n"
        "\t\t\tself._meleeT = -1\n"
        "\t\telse\n"
        "\t\t\tlocal swing = MeleeMotion.sample(meleeT)\n"
        "\t\t\tself._meleeT = meleeT + dt\n"
        "\t\t\tkid.AimBlend = math.max(kid.AimBlend, swing.Weight)\n"
        "\t\t\tkid.AimPitch += swing.Pitch * swing.Weight\n"
        "\t\t\tkid.AimYaw += swing.Yaw * swing.Weight\n"
        "\t\t\tkid.InspectGun = kid.InspectGun * swing.Gun\n"
        "\t\t\tkid.InspectView = kid.InspectView * swing.View\n"
        "\t\t\tkid.InspectWeight = math.max(kid.InspectWeight, swing.Weight) -- the free hand lets go of the swinging gun\n"
        "\t\tend\n"
        "\tend\n",
    ),
    (
        "\t\"SpecialSlam\", losing the ability to fire (squid, roll, super jump, specials) and death end it.\n]]\n",
        "\t\"SpecialSlam\", losing the ability to fire (squid, roll, super jump, specials) and death end it.\n"
        "\t(2026-10-14, GameplayNew quick melee) \"Melee\" { Elapsed } plays Shared/Characters/MeleeMotion (the gun-butt swing)\n"
        "\tfrom Elapsed s: it snaps an inspect back into the hold, holds the arm up by its weight, adds its twist to the aim\n"
        "\tand multiplies its gun turns into Kid.InspectGun / Kid.InspectView; it ends at MeleeMotion.Duration or with the\n"
        "\tkid form.\n]]\n",
    ),
]
