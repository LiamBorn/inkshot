-- path: ServerScriptService.Server.Services.CrateService
-- D3 (server_meta#10): the server refusal behind craterig: no rig outside Studio.
return {
	{ [==[function CrateService:Rig(player: Player, tier: string, count: number): (boolean, string?)
⇥local current = core]==], [==[function CrateService:Rig(player: Player, tier: string, count: number): (boolean, string?)
⇥if not RunService:IsStudio() then -- (audit 2026-11-12, D3 / server_meta#10) a live server never rigs a roll
⇥⇥return false, "Crate rigging is Studio only"
⇥end
⇥local current = core]==] },
}
