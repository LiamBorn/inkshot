-- path: ServerScriptService.Server.Services.WeaponService.Archetypes.Roller
return {
	{ [==[⇥Validate = function(context: ServerContext, runtime: Runtime, request, _time: number): (boolean, string?, string?)]==], [==[⇥Validate = function(context: ServerContext, runtime: Runtime, request, time: number): (boolean, string?, string?)]==] },
	{ [==[⇥⇥local press = pressFor(definition, state, request.ClientTime)
⇥⇥if press == nil then
⇥⇥⇥return false, "NoPress", "Weapon.Timing"
⇥⇥end
⇥⇥local windup = request.ClientTime - press]==], [==[⇥⇥-- (audit 2026-11-12, D2 / server_match#4) the wind-up is judged at a time never ahead of the server's clock
⇥⇥local clientTime = math.min(request.ClientTime, time)
⇥⇥local press = pressFor(definition, state, clientTime)
⇥⇥if press == nil then
⇥⇥⇥return false, "NoPress", "Weapon.Timing"
⇥⇥end
⇥⇥local windup = clientTime - press]==] },
}
