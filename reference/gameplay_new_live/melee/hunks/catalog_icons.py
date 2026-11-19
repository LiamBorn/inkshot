"""Quick Melee hunks: UIController.Catalog (CATALOG) and UIController.UI.Icons (ICONS)."""

CATALOG = [
    (
        "\t\tDescription = \"Semi-auto: seven body or four head hits splat. Fastest to move with; finish what your main started.\",\n\t},\n}\n",
        "\t\tDescription = \"Semi-auto: seven body or four head hits splat. Fastest to move with; finish what your main started.\",\n\t},\n"
        "\t-- (2026-10-14, GameplayNew quick melee) the F swing's splats (WeaponId \"Melee\", no model): the kill feed and the\n"
        "\t-- splatted card name it and draw its UI/Icons pictogram\n"
        "\tMelee = { Name = \"Quick Melee\", Archetype = \"Shooter\", Icon = \"Melee\" },\n}\n",
    ),
]

ICONS = [
    (
        "\tSlosher = {\n",
        "\t-- (2026-10-14, GameplayNew quick melee) the gun-butt smack: a gun swung stock-first into an ink burst\n"
        "\tMelee = {\n"
        "\t\trect(0.4, 0.4, 0.62, 0.15, 32, 0.4), -- the gun, swung down to the right\n"
        "\t\trect(0.2, 0.33, 0.12, 0.2, 32, 0.3), -- its grip\n"
        "\t\trect(0.66, 0.6, 0.24, 0.24, 32, 0.25), -- the stock, leading\n"
        "\t\tcircle(0.8, 0.77, 0.26), -- the smack\n"
        "\t\tcircle(0.97, 0.6, 0.1, nil, 0.25), -- ink flying off it\n"
        "\t\tcircle(0.63, 0.96, 0.09, nil, 0.25),\n"
        "\t\tcircle(0.97, 0.92, 0.08, nil, 0.4),\n"
        "\t},\n"
        "\tSlosher = {\n",
    ),
]
