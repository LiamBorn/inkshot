-- path: ServerScriptService.Server.Services.CrateService.CrateCore
-- D5 (server_meta#6): a crate type sold for gems doesn't open where paid random items are restricted (fail closed).
return {
	{ [==[⇥QueueMax: number?,
}]==], [==[⇥QueueMax: number?,
⇥-- (audit 2026-11-12, D5 / server_meta#6) whether this player may not open this crate: a crate type sold for gems where
⇥-- paid random items are restricted (CrateService: PolicyService, fail closed). nil = never restricted (specs)
⇥PaidRandomRestricted: ((player: any, crateId: string) -> boolean)?,
}]==] },
	{ [==[⇥Busy = "Busy",
⇥Error = "Error",
})]==], [==[⇥Busy = "Busy",
⇥Error = "Error",
⇥Restricted = "Restricted", -- (audit 2026-11-12, D5)
})]==] },
	{ [==[⇥RigCount = string.format("Rig 0 to %d crates", CrateConfig.MaxOpen),
})]==], [==[⇥RigCount = string.format("Rig 0 to %d crates", CrateConfig.MaxOpen),
⇥Restricted = "This crate can't be opened on your account (paid random items aren't available)", -- (audit 2026-11-12, D5)
})]==] },
	{ [==[⇥local crate = if CrateConfig.IsCrate(crateId) then CrateConfig.ById[crateId] else nil
⇥if crate == nil then
⇥⇥return false, M.UnknownCrate, R.Unknown
⇥end
⇥if self._deps.IsDeployed(player) then
⇥⇥return false, M.Lobby, R.NotInLobby
⇥end]==], [==[⇥local crate = if CrateConfig.IsCrate(crateId) then CrateConfig.ById[crateId] else nil
⇥if crate == nil then
⇥⇥return false, M.UnknownCrate, R.Unknown
⇥end
⇥-- (audit 2026-11-12, D5 / server_meta#6) a crate type sold for gems is a paid random item: never opened where they are
⇥-- restricted (a check that fails counts as restricted)
⇥local restricted = self._deps.PaidRandomRestricted
⇥if restricted ~= nil then
⇥⇥local checked, answer = pcall(restricted, player, crate.Id)
⇥⇥if not checked or answer ~= false then
⇥⇥⇥return false, M.Restricted, R.Restricted
⇥⇥end
⇥end
⇥if self._deps.IsDeployed(player) then
⇥⇥return false, M.Lobby, R.NotInLobby
⇥end]==] },
}
