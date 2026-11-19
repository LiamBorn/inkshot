#!/usr/bin/env python3
"""Draft R5F (round 4, shared#23, audit-gameplay's hand-over): the server asks ArchetypeRegistry.Exists.

findings/shared.md #23: the server required the client archetype modules (prediction code it never runs) only to ask
whether a weapon type exists, and a module that failed to load once was marked missing for the whole session. audit-
gameplay added ArchetypeRegistry.Exists(archetype) (FindFirstChild only); the two server callers switch to it:
  * WeaponService isImplemented: ArchetypeRegistry.Get(definition.Archetype) ~= nil -> ArchetypeRegistry.Exists(...)
  * GunGameMode defaultAvailable: ArchetypeRegistry.IsImplemented(weaponId) -> Exists(definition.Archetype)
A pure swap for every weapon in the place (all their client modules load); no other server code uses the registry
(AdminService / BotService / MatchService ask WeaponService:IsImplemented). Specs: the existing weapon / Gun Game ones.

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r5f_exists.py
"""

NAME = "R5F"
NOTE = "(audit 2026-11-13, round 4: shared#23)"

JOBS = [
    ("ServerScriptService.Server.Services.WeaponService", "after", [
        ("⇥⇥and ArchetypeRegistry.Get(definition.Archetype) ~= nil\n",
         f"⇥⇥and ArchetypeRegistry.Exists(definition.Archetype) -- {NOTE} the module is there; the server never requires it\n"),
    ]),
    ("ServerScriptService.Server.Modes.GunGameMode", "pull", [
        ("⇥⇥return WeaponData.Get(weaponId) ~= nil and ArchetypeRegistry.IsImplemented(weaponId)\n",
         f"⇥⇥-- {NOTE} Exists: the archetype module is there (the server never requires client code)\n"
         "⇥⇥local definition = WeaponData.Get(weaponId)\n"
         "⇥⇥return definition ~= nil and ArchetypeRegistry.Exists(definition.Archetype)\n"),
    ]),
]

NEW_MODULES: list = []
