-- path: ServerScriptService.Server.Services.WeaponService.Archetypes.Charger
return {
	{ [==[⇥Validate = function(_context: ServerContext, runtime: Runtime, request, _time: number): (boolean, string?, string?)
⇥⇥local definition = runtime.Definition :: WeaponDefinition
⇥⇥local params = ChargerRules.Params(definition)]==], [==[⇥Validate = function(_context: ServerContext, runtime: Runtime, request, time: number): (boolean, string?, string?)
⇥⇥local definition = runtime.Definition :: WeaponDefinition
⇥⇥local params = ChargerRules.Params(definition)
⇥⇥-- (audit 2026-11-12, D2 / server_match#4) the charge is judged at a time never ahead of the server's clock
⇥⇥local clientTime = math.min(request.ClientTime, time)]==] },
	{ [==[⇥⇥if not state.TriggerHeld and (released == nil or request.ClientTime > released + params.ChargeTolerance) then
⇥⇥⇥return false, "NotCharging", "Weapon.Charge"
⇥⇥end
⇥⇥local held = math.max(0, request.ClientTime - start + params.ChargeTolerance)]==], [==[⇥⇥if not state.TriggerHeld and (released == nil or clientTime > released + params.ChargeTolerance) then
⇥⇥⇥return false, "NotCharging", "Weapon.Charge"
⇥⇥end
⇥⇥local held = math.max(0, clientTime - start + params.ChargeTolerance)]==] },
}
