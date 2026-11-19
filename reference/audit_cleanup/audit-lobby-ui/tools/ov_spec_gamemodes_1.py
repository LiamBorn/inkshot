# Overnight decisions (2026-11-13, via the lead), ServerStorage.Tests.Lobby.GamemodesMinimal.spec: the Ranked lock reads
# RankedConfig.AntiFarm.MinLevel (5 today, was a copied 100), so the lock texts and the level line are pinned to that
# owner instead of 100; the card stays locked (ranked isn't queueable while its storage is off).
PATH = "ServerStorage.Tests.Lobby.GamemodesMinimal.spec"
HUNKS = [
    (
        """            t.expect({ a.Key, a.Primary, a.PrimaryKind }).toEqual({ "Locked", "Locked " .. DOT .. " level 100", "Disabled" })""",
        """            -- (2026-11-13, overnight decision) the level is RankedConfig.AntiFarm.MinLevel's (was 100)
            local rankedLevel = (require(ReplicatedStorage.Shared.Config.RankedConfig) :: any).AntiFarm.MinLevel
            t.expect(Model.Minimal.RankedLevel).toBe(rankedLevel)
            t.expect({ a.Key, a.Primary, a.PrimaryKind }).toEqual({ "Locked", "Locked " .. DOT .. " level " .. rankedLevel, "Disabled" })""",
    ),
    (
        """            local line, frac = Model.levelLine(23)
            t.expect(line).toBe("You're level 23 " .. DOT .. " 77 levels to go")
            t.expect(frac).toBeCloseTo(0.23, 1e-6)
            t.expect((Model.levelLine(99))).toBe("You're level 99 " .. DOT .. " 1 level to go")
            t.expect(select(2, Model.levelLine(150))).toBe(1)""",
        """            -- (2026-11-13, overnight decision) relative to RankedConfig.AntiFarm.MinLevel (was a copied 100)
            local need = Model.Minimal.RankedLevel
            local line, frac = Model.levelLine(need - 2)
            t.expect(line).toBe(("You're level %d " .. DOT .. " 2 levels to go"):format(need - 2))
            t.expect(frac).toBeCloseTo((need - 2) / need, 1e-6)
            t.expect((Model.levelLine(need - 1))).toBe(("You're level %d " .. DOT .. " 1 level to go"):format(need - 1))
            t.expect((Model.levelLine(need + 18))).toBe(("You're level %d " .. DOT .. " Ranked opens soon"):format(need + 18))
            t.expect(select(2, Model.levelLine(need + 50))).toBe(1)""",
    ),
    (
        """            t.expect(v.Body.LockSub).toBe("You're level 23 " .. DOT .. " 77 levels to go")
            t.expect(v.Action.Primary).toBe("Locked " .. DOT .. " level 100")""",
        """            t.expect(v.Body.LockSub).toBe((Model.levelLine(23))) -- (2026-11-13, overnight decision) the level owner's line
            t.expect(v.Action.Primary).toBe("Locked " .. DOT .. " level " .. Model.Minimal.RankedLevel)""",
    ),
]
