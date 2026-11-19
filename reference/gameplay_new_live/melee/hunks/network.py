"""Quick Melee hunks: Shared.Networking.Remotes (REMOTES), Shared.Types.Net (NET), Tests QA RemoteFuzz.spec (FUZZ)."""

REMOTES = [
    (
        "\tRequestReload          = c2s(\"ReloadRequest\", \"WeaponService\", 4, 4, \"Reload the slot's magazine from the ink tank (R / ButtonX / reload button).\"),\n",
        "\tRequestReload          = c2s(\"ReloadRequest\", \"WeaponService\", 4, 4, \"Reload the slot's magazine from the ink tank (R / ButtonX / reload button).\"),\n"
        "\t-- (2026-10-14, GameplayNew quick melee) WeaponService/Melee; no result words (Damage/NoClientDamage)\n"
        "\tRequestMelee           = c2s(\"MeleeRequest\", \"WeaponService\", 3, 2, \"Quick Melee (F / R3 / MELEE): a gun-butt swing starts at ClientTime; the server lands it MeleeConfig.WindUp later.\"),\n",
    ),
]

NET = [
    (
        "export type ReloadRequest = { Seq: number, Slot: number, ClientTime: ServerTime }\n",
        "export type ReloadRequest = { Seq: number, Slot: number, ClientTime: ServerTime }\n"
        "\n"
        "-- (2026-10-14, GameplayNew quick melee) WeaponService/Melee: a gun-butt swing starts at ClientTime, aimed along\n"
        "-- Direction (a unit vector: the crosshair); the server lands it MeleeConfig.WindUp later.\n"
        "export type MeleeRequest = { Seq: number, ClientTime: ServerTime, Direction: Vector3 }\n",
    ),
]

FUZZ = [
    (
        "\tRequestUseItem = { Fields = { field(\"ItemId\", \"string\", \"QaNoSuchItem\"), field(\"Slot\", \"int\", 99, true) } },\n",
        "\tRequestUseItem = { Fields = { field(\"ItemId\", \"string\", \"QaNoSuchItem\"), field(\"Slot\", \"int\", 99, true) } },\n"
        "\t-- (2026-10-14, GameplayNew quick melee) WeaponService/Melee: ClientTime 0 is refused (ClockSkew, checked before the\n"
        "\t-- Seq, so nothing is committed) and Seq 1000000 is a SequenceJump: no single mutation starts a swing.\n"
        "\tRequestMelee = {\n"
        "\t\tFields = {\n"
        "\t\t\tfield(\"Seq\", \"int\", UNCOMMITTED_SEQ),\n"
        "\t\t\tfield(\"ClientTime\", \"number\", 0),\n"
        "\t\t\tfield(\"Direction\", \"unit\", Vector3.new(0, 0, -1)),\n"
        "\t\t},\n"
        "\t},\n",
    ),
]
