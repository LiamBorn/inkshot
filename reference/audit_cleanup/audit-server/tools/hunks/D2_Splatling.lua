-- path: ServerScriptService.Server.Services.WeaponService.Archetypes.Splatling
return {
	{ [==[⇥Validate = function(_context: ServerContext, runtime: Runtime, request, _time: number): (boolean, string?, string?)
⇥⇥local definition = runtime.Definition :: WeaponDefinition
⇥⇥local params = SplatlingRules.Params(definition)]==], [==[⇥Validate = function(_context: ServerContext, runtime: Runtime, request, time: number): (boolean, string?, string?)
⇥⇥local definition = runtime.Definition :: WeaponDefinition
⇥⇥local params = SplatlingRules.Params(definition)
⇥⇥-- (audit 2026-11-12, D2 / server_match#4) the spin-up is judged at a time never ahead of the server's clock
⇥⇥local clientTime = math.min(request.ClientTime, time)]==] },
	{ [==[⇥⇥local stream = streamFor(definition, state, request.ClientTime)
⇥⇥if stream ~= nil then]==], [==[⇥⇥local stream = streamFor(definition, state, clientTime)
⇥⇥if stream ~= nil then]==] },
	{ [==[⇥⇥if start == nil or request.ClientTime < start - params.StreamTolerance then
⇥⇥⇥return false, "NotCharging", "Weapon.Charge"
⇥⇥end
⇥⇥local released = state.ReleasedAt
⇥⇥if not state.TriggerHeld and (released == nil or request.ClientTime > released + params.ChargeTolerance) then
⇥⇥⇥return false, "NotCharging", "Weapon.Charge"
⇥⇥end
⇥⇥local allowed = SplatlingRules.ChargeAt(definition, request.ClientTime - start + params.ChargeTolerance)]==], [==[⇥⇥if start == nil or clientTime < start - params.StreamTolerance then
⇥⇥⇥return false, "NotCharging", "Weapon.Charge"
⇥⇥end
⇥⇥local released = state.ReleasedAt
⇥⇥if not state.TriggerHeld and (released == nil or clientTime > released + params.ChargeTolerance) then
⇥⇥⇥return false, "NotCharging", "Weapon.Charge"
⇥⇥end
⇥⇥local allowed = SplatlingRules.ChargeAt(definition, clientTime - start + params.ChargeTolerance)]==] },
}
