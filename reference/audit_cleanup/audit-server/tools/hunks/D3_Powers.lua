-- path: ServerScriptService.Server.Services.AdminService.Powers
-- D3 (server_meta#8, #9): Powers.ClearAll; any player who had a power on in the round earns nothing for it.
return {
	{ [==[⇥⇥(review fix 2026-10-14) only IsAdmin players count: a non-admin an admin gave a power keeps their rewards.
⇥⇥Spectate (watching) is not using a power.]==], [==[⇥⇥(audit 2026-11-12, D3 / server_meta#9) every player counts, admin or not: a non-admin an admin gave a power earns
⇥⇥nothing for that round either (this reverses the review fix of 2026-10-14). Spectate (watching) is not using a power.
⇥(audit 2026-11-12, D3 / server_meta#8 #9) Powers.ClearAll(exceptAdmins?) -> number   turns every power off (every
⇥⇥player's, or only the non-admins' and bots', and every bot's), each through SetForPlayer / SetForCombatant so the effects
⇥⇥undo: AdminService calls it when a ranked match starts and (exceptAdmins) when the last admin leaves.]==] },
	{ [==[function Powers.UsedThisRound(player: Player): boolean
⇥if player:GetAttribute("IsAdmin") ~= true then
⇥⇥return false
⇥end
⇥if usedThisRound[player.UserId] == true then]==], [==[function Powers.UsedThisRound(player: Player): boolean
⇥-- (audit 2026-11-12, D3 / server_meta#9) any player, not only admins
⇥if usedThisRound[player.UserId] == true then]==] },
	{ [==[-- A new round starts: only powers still ON count against the next round.
function Powers.ResetRound()
⇥table.clear(usedThisRound)
end]==], [==[-- A new round starts: only powers still ON count against the next round.
function Powers.ResetRound()
⇥table.clear(usedThisRound)
end

-- (audit 2026-11-12, D3 / server_meta#8 #9) Turns every power off: every player's (only the non-admins' when
-- `exceptAdmins`) and every bot's, one SetForPlayer / SetForCombatant each (Changed fires, so the effects undo).
-- Returns how many powers it turned off.
function Powers.ClearAll(exceptAdmins: boolean?): number
⇥local cleared = 0
⇥local users: { number } = {}
⇥for userId in byUser do
⇥⇥table.insert(users, userId)
⇥end
⇥for _, userId in users do
⇥⇥local player = playerOf[userId]
⇥⇥if player ~= nil and not (exceptAdmins == true and player:GetAttribute("IsAdmin") == true) then
⇥⇥⇥local names: { string } = {}
⇥⇥⇥for name in byUser[userId] or {} do
⇥⇥⇥⇥table.insert(names, name)
⇥⇥⇥end
⇥⇥⇥for _, name in names do
⇥⇥⇥⇥if Powers.SetForPlayer(player, name, nil) then
⇥⇥⇥⇥⇥cleared += 1
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥end
⇥end
⇥local bots: { number } = {}
⇥for combatantId in byCombatant do
⇥⇥table.insert(bots, combatantId)
⇥end
⇥for _, combatantId in bots do
⇥⇥local names: { string } = {}
⇥⇥for name in byCombatant[combatantId] or {} do
⇥⇥⇥table.insert(names, name)
⇥⇥end
⇥⇥for _, name in names do
⇥⇥⇥if Powers.SetForCombatant(combatantId, name, nil) then
⇥⇥⇥⇥cleared += 1
⇥⇥⇥end
⇥⇥end
⇥end
⇥return cleared
end]==] },
}
