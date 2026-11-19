-- path: ServerScriptService.Server.Services.WeaponService
return {
	{ [==[⇥-- Chat 24B (W2 / W7): the archetype judges the shot at its latency-bounded time.
⇥local timed = anchored(player, fire, time)]==], [==[⇥-- Chat 24B (W2 / W7): the archetype judges the shot at its latency-bounded time. (audit 2026-11-12, D2 /
⇥-- server_match#4 #5) never a time ahead of the server's: CheckClock lets a ClientTime run MaxFutureSkew ahead, which
⇥-- would cut a switch, a reload, a cooldown or a wind-up short by that much (Arsenal.CheckFire / Fire, Validate, Resolve)
⇥local timed = anchored(player, fire, time)
⇥if timed.ClientTime > time then
⇥⇥timed = table.clone(timed)
⇥⇥timed.ClientTime = time
⇥end]==] },
}
