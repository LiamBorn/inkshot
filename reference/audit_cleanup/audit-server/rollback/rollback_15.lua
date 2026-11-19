-- audit-server rollback part 15 of 17 (2026-11-12): stores reverse jobs only, changes no script
local SS = game:GetService("ServerStorage")
local holder = SS.DevTools:FindFirstChild("AuditServerRollback")
if holder == nil then
	holder = Instance.new("Folder")
	holder.Name = "AuditServerRollback"
	holder.Archivable = false
	holder.Parent = SS.DevTools
end
local part = holder:FindFirstChild("Part15") or Instance.new("StringValue")
part.Name = "Part15"
part.Archivable = false
part.Value = [======[
return {
{ "ServerScriptService.Server.Services.AdminService.AdminConfig", 2002461787, 2105177806, {
	{ [==[⇥⇥68666864,
⇥},
⇥-- (audit 2026-11-13, decision 5) both developers are Owner: unrestricted, so nothing changes for them
⇥Members = {
⇥⇥[2353469988] = "Owner",
⇥⇥[68666864] = "Owner",
⇥},
⇥DefaultRole = "Helper",
⇥Roles = {
⇥⇥Owner = { All = true },
⇥⇥Moderator = { Can = { "Movement", "Players", "Match", "Tools", "ViewData", "Kick", "Ban", "Economy" } },
⇥⇥Helper = { Can = { "Tools", "ViewData" } },
⇥},
⇥Capabilities = {
⇥⇥-- Economy: a role that isn't Owner confirms these and has daily totals on them (EconomyDaily)
⇥⇥give = "Economy",
⇥⇥setlevel = "Economy",
⇥⇥crate = "Economy",
⇥⇥item = "Economy",
⇥⇥title = "Economy",
⇥⇥quest = "Economy",
⇥⇥questweek = "Economy",
⇥⇥missions = "Economy",
⇥⇥opencrate = "Economy",
⇥⇥craterig = "Economy",
⇥⇥stats = "ViewData",
⇥⇥quests = "ViewData",
⇥⇥resetdata = "ResetData",
⇥⇥kick = "Kick",
⇥⇥ban = "Ban",
⇥⇥unban = "Ban",
⇥⇥shutdown = "Shutdown",
⇥},
⇥-- the most per admin per UTC day (this server's memory), for a role that isn't Owner
⇥EconomyDaily = {
⇥⇥Coins = 100000,
⇥⇥Xp = 100000, -- give's XP and missions' season-track XP
⇥⇥Crates = 50,
⇥⇥Items = 50,
⇥⇥Levels = 20, -- players whose level is set
⇥⇥Quests = 20, -- quest / questweek / missions changes
⇥},
⇥Limits = {
]==], [==[⇥⇥68666864,
⇥},
⇥Limits = {
]==] },
	{ [==[export type Role = { All: boolean?, Can: { string }? } -- (audit 2026-11-13, decision 5)

export type Config = {
⇥Admins: { number },
⇥Members: { [number]: string }, -- (audit 2026-11-13, decision 5) roles
⇥DefaultRole: string,
⇥Roles: { [string]: Role },
⇥Capabilities: { [string]: string },
⇥EconomyDaily: { [string]: number },
⇥Limits: Limits,
}
]==], [==[export type Config = {
⇥Admins: { number },
⇥Limits: Limits,
}
]==] },
	{ [==[⇥* Admins: the ONLY way to be an admin. The two UserIds were given by the user on 2026-10-08. An
⇥  empty list means nobody (every command refused, Studio included). A change takes effect on
⇥  servers started after the update.
⇥* (audit 2026-11-13, decision 5; server_meta#13) Roles: what each admin may run (AdminService.Roles).
⇥  To add a helper, put the UserId in Admins AND in Members with its role.
⇥    Members       UserId -> role. Both developers are Owner: every command, exactly as before.
⇥    DefaultRole   the role of an admin missing from Members (Helper, the least)
⇥    Roles         Owner = { All = true }; any other role lists its capabilities (Can)
⇥    Capabilities  command -> the capability it needs; a command not listed needs the one named after
⇥                  its Group (Movement, Players, Match, Data, Moderation, Tools), so a new Data or
⇥                  Moderation command is Owner-only until it is listed here
⇥    EconomyDaily  what a role that isn't Owner may hand out per day with its Economy commands (they
⇥                  also ask it to confirm); counted per admin in each server's memory, from UTC midnight
]==], [==[⇥* Admins: the ONLY way to be an admin. One role, every command. The two UserIds were given by the
⇥  user on 2026-10-08. An empty list means nobody (every command refused, Studio included).
⇥  A change takes effect on servers started after the update.
]==] },
} },
{ "ServerScriptService.Server.Services.AdminService.Dispatcher", 3144155916, 4292099644, {
	{ [==[⇥⇥result = refuse(Dispatcher.Broken)
⇥end
⇥if taken ~= nil and not result.Ok then
⇥⇥roles:Refund(taken) -- (audit 2026-11-13, decision 5) a command that failed spends nothing of the daily total
⇥end

⇥-- 9. after-run hooks (audit)
]==], [==[⇥⇥result = refuse(Dispatcher.Broken)
⇥end

⇥-- 9. after-run hooks (audit)
]==] },
	{ [==[⇥-- (audit 2026-11-13, decision 5) a role that isn't Owner: its Economy command's cost comes off today's totals here,
⇥-- after every check and right before Run (nothing yields in between, so two requests can't both slip under the limit)
⇥local taken: any = nil
⇥if roles ~= nil and not ctx.DryRun then
⇥⇥local over: string? = nil
⇥⇥over, taken = roles:Take(caller, def, parsed)
⇥⇥if over ~= nil then
⇥⇥⇥return refuse(over), def, false
⇥⇥end
⇥end

⇥-- 8. run
⇥local ran, value = pcall(def.Run, ctx, table.unpack(parsed, 1, #active))
]==], [==[⇥-- 8. run
⇥local ran, value = pcall(def.Run, ctx, table.unpack(parsed, 1, #active))
]==] },
	{ [==[⇥⇥Catalog = function(): any
⇥⇥⇥return deps.GetCatalog(caller) -- (audit 2026-11-13, decision 5) the caller's role's catalog (an Owner's: the one)
⇥⇥end,
]==], [==[⇥⇥Catalog = deps.GetCatalog,
]==] },
	{ [==[⇥-- 3. the confirm flag; (audit 2026-11-13, decision 5) also an Economy command for a role that isn't Owner
⇥if def.Confirm or (roles ~= nil and roles:NeedsConfirm(caller, def)) then
]==], [==[⇥-- 3. the confirm flag
⇥if def.Confirm then
]==] },
	{ [==[⇥if not deps.Admins:IsPlayer(caller) then
⇥⇥return refuse(Dispatcher.NotAdmin), def, false
⇥end
⇥-- (audit 2026-11-13, decision 5) the caller's role must have the command's capability (an Owner has every one)
⇥local roles = deps.Roles
⇥if roles ~= nil and not roles:Can(caller, def) then
⇥⇥return refuse(string.format("Your role (%s) can't run %s", roles:RoleOf(caller), def.Name)), def, false
⇥end
]==], [==[⇥if not deps.Admins:IsPlayer(caller) then
⇥⇥return refuse(Dispatcher.NotAdmin), def, false
⇥end
]==] },
	{ [==[⇥`deps` (built by AdminService.new): Registry, Admins, Roles, Hooks, Limits, Logger, Warn, Audit,
⇥GetEffects(), GetArgTypes(), GetArgWalk(), GetServices(), GetActions(), GetCatalog(caller?), BuildEnv(caller).
]==], [==[⇥`deps` (built by AdminService.new): Registry, Admins, Hooks, Limits, Logger, Warn, Audit,
⇥GetEffects(), GetArgTypes(), GetArgWalk(), GetServices(), GetActions(), GetCatalog(), BuildEnv(caller).
]==] },
	{ [==[⇥ 8. (audit 2026-11-13, decision 5) A role that isn't Owner: its Economy command's cost comes off today's totals
⇥    (Roles:Take; over the limit refuses) right before Run, nothing yielding in between, and goes back if it fails.
⇥    Run(ctx, ...values) inside pcall. An error answers "Something went wrong" and warns [Admin].
]==], [==[⇥ 8. Run(ctx, ...values) inside pcall. An error answers "Something went wrong" and warns [Admin].
]==] },
	{ [==[⇥ 2. The caller must be on the admin list (a synchronous lookup; nothing else counts, not Studio).
⇥    (audit 2026-11-13, decision 5) Their role must have the command's capability (deps.Roles = AdminService.Roles;
⇥    an Owner has every one).
⇥ 3. Confirm commands: the last wire arg must be `true` (CONTRACT: Args[#active + 1]); it is taken off.
⇥    (audit 2026-11-13, decision 5) A role that isn't Owner confirms its Economy commands too.
]==], [==[⇥ 2. The caller must be on the admin list (a synchronous lookup; nothing else counts, not Studio).
⇥ 3. Confirm commands: the last wire arg must be `true` (CONTRACT: Args[#active + 1]); it is taken off.
]==] },
} },
{ "ServerScriptService.Server.Services.SecurityService.ValidationConfig", 2555863884, 4233862557, {
	{ [==[⇥⇥MinThrowInterval = 0.25, -- ClientTime spacing between accepted throws (s)
⇥⇥-- (audit 2026-11-13, round 4: shared#16) and by the server's clock: a player's throw must ARRIVE at least this long after their last
⇥⇥-- accepted one (s; 0 = off, the ClientTime-only check above). Two ClientTimes stamped at opposite edges of the clock
⇥⇥-- window pass that check while arriving together. 0.15 s under MinThrowInterval for network jitter; BombService checks
⇥⇥-- it after the live-match GrenadeCooldown, so inside a match the cooldown still answers first
⇥⇥MinThrowArrival = 0.1,
]==], [==[⇥⇥MinThrowInterval = 0.25, -- ClientTime spacing between accepted throws (s)
]==] },
	{ [==[⇥⇥SpawnGraceTail = 0.3,
⇥⇥-- (audit 2026-11-13, decision 8) switches, ON (false = before; bots are never pulled back):
⇥⇥-- server_match#19: a move inside a spawn's grace past the budget measured from the spawn point (over the whole time
⇥⇥-- since the spawn) is a teleport, pulled back to the spawn point (it was only distrusted: one free teleport per life)
⇥⇥GracePullBack = true,
⇥⇥-- server_match#22: a second flight report without touching the ground pulls back to the last grounded position
⇥⇥-- (flight was only reported and distrusted)
⇥⇥FlightPullBack = true,
]==], [==[⇥⇥SpawnGraceTail = 0.3,
]==] },
} },
{ "ServerScriptService.Server.Services.RespawnService.RespawnModel", 297805611, 2500724111, {
	{ [==[⇥⇥entry.PutBack = false
⇥⇥if not entry.SawCharacter then
⇥⇥⇥self:_cancelSpawn(entry) -- (audit 2026-11-13, decision 8, server_match#23) a character still loading never attaches
⇥⇥end
⇥⇥self:_publish(entry)
⇥⇥self:_afterFlight(entry)
]==], [==[⇥⇥entry.PutBack = false
⇥⇥self:_publish(entry)
⇥⇥self:_afterFlight(entry)
]==] },
	{ [==[⇥⇥entry.Phase = "Idle" -- the character we were waiting for no longer starts a life
⇥⇥self:_cancelSpawn(entry) -- (audit 2026-11-13, decision 8, server_match#23) nor attaches when it arrives
⇥end
]==], [==[⇥⇥entry.Phase = "Idle" -- the character we were waiting for no longer starts a life
⇥end
]==] },
	{ [==[-- (audit 2026-11-13, decision 8, server_match#23) The abandoned flight's character must not attach when it arrives (a
-- player's loads asynchronously): the environment's optional CancelSpawn. Errors are logged.
function RespawnModel._cancelSpawn(self: RespawnModel, entry: Entry)
⇥local cancel = self._env.CancelSpawn
⇥if cancel == nil or not self._cancelAbandoned then
⇥⇥return
⇥end
⇥local ok, problem = pcall(cancel, entry.Id)
⇥if not ok then
⇥⇥self._log:Warn("cancelling the spawn of combatant %d failed (%s)", entry.Id, tostring(problem))
⇥end
end

function RespawnModel._onEliminated(self: RespawnModel, id: CombatantId)
]==], [==[function RespawnModel._onEliminated(self: RespawnModel, id: CombatantId)
]==] },
	{ [==[⇥⇥_destroyed = false,
⇥⇥_cancelAbandoned = CANCEL_ABANDONED_SPAWNS,
⇥} :: ModelData, RespawnModel)
]==], [==[⇥⇥_destroyed = false,
⇥} :: ModelData, RespawnModel)
]==] },
	{ [==[local ATTRIBUTES = Keys.CombatantAttributes
-- (audit 2026-11-13, decision 8, server_match#23) switch: an abandoned spawn flight cancels its character (false = before:
-- a player's late character still attached and made the dead player alive, without spawn protection)
local CANCEL_ABANDONED_SPAWNS = true
]==], [==[local ATTRIBUTES = Keys.CombatantAttributes
]==] },
	{ [==[⇥_destroyed: boolean,
⇥_cancelAbandoned: boolean, -- (audit 2026-11-13, decision 8, server_match#23) CANCEL_ABANDONED_SPAWNS (a spec turns it off)
}
]==], [==[⇥_destroyed: boolean,
}
]==] },
	{ [==[⇥FastRespawn: ((id: CombatantId) -> number?)?,
⇥-- (audit 2026-11-13, decision 8, server_match#23) Optional: the flight was abandoned (its life ended while the
⇥-- character loaded): a player's late character must not attach (CharacterService:CancelSpawn). nil = no cancel.
⇥CancelSpawn: ((id: CombatantId) -> ())?,

⇥-- DamageService
]==], [==[⇥FastRespawn: ((id: CombatantId) -> number?)?,

⇥-- DamageService
]==] },
	{ [==[⇥  * (audit 2026-11-13, decision 8, server_match#23; switch CANCEL_ABANDONED_SPAWNS) A flight abandoned by a death
⇥    (awaiting its character, or back without one after the life ended) cancels its spawn through the optional
⇥    CancelSpawn: a player's late character never attaches (it stays Dead until the respawn already scheduled).
⇥Owner: Chat 08 (safe spawns: Chat 46).
]==], [==[⇥Owner: Chat 08 (safe spawns: Chat 46).
]==] },
} },
{ "ServerScriptService.Server.Services.RespawnService.Adapter", 796275705, 3782382376, {
	{ [==[⇥DespawnCharacter = true,
⇥CancelSpawn = true, -- (audit 2026-11-13, decision 8, server_match#23)
]==], [==[⇥DespawnCharacter = true,
]==] },
	{ [==[⇥⇥DespawnCharacter = function(id: CombatantId)
⇥⇥⇥characters:DespawnCharacter(id)
⇥⇥end,
⇥⇥-- (audit 2026-11-13, decision 8, server_match#23) an abandoned flight's late character never attaches
⇥⇥CancelSpawn = function(id: CombatantId)
⇥⇥⇥characters:CancelSpawn(id)
⇥⇥end,
]==], [==[⇥⇥DespawnCharacter = function(id: CombatantId)
⇥⇥⇥characters:DespawnCharacter(id)
⇥⇥end,
]==] },
} },
{ "ServerScriptService.Server.Services.CharacterService", 3608892005, 279581594, {
	{ [==[log:Warn("SpawnCharacter(%d): LoadCharacterWithHumanoidDescriptionAsync failed: %s", id, tostring(err))
]==], [==[log:Warn("SpawnCharacter(%d): LoadCharacterWithHumanoidDescription failed: %s", id, tostring(err))
]==] },
	{ [==[⇥HumanoidDescription, LoadCharacterWithHumanoidDescriptionAsync yields),
]==], [==[⇥HumanoidDescription, LoadCharacterWithHumanoidDescription yields),
]==] },
	{ [==[⇥⇥-- (audit 2026-11-13, Lows: server_match#24) the current (Async) name of this yielding call
⇥⇥player:LoadCharacterWithHumanoidDescriptionAsync(Instance.new("HumanoidDescription"))
]==], [==[⇥⇥player:LoadCharacterWithHumanoidDescription(Instance.new("HumanoidDescription"))
]==] },
	{ [==[--[[
⇥(audit 2026-11-13, decision 8, server_match#23) RespawnService only: the spawn flight of `id` was abandoned (the life
⇥it was for ended while its character loaded). A player's character still loading is removed when it arrives instead
⇥of attaching (a newer SpawnCharacter wins); nothing pending (a bot's rig, an attached character): no effect.
]]
function CharacterService:CancelSpawn(id: CombatantId)
⇥if pendingSpawns[id] ~= nil then
⇥⇥pendingSpawns[id] = nil
⇥⇥cancelledSpawns[id] = true
⇥end
end

function CharacterService:DespawnCharacter(id: CombatantId)
]==], [==[function CharacterService:DespawnCharacter(id: CombatantId)
]==] },
	{ [==[⇥⇥pendingSpawns[id] = cframe
⇥⇥cancelledSpawns[id] = nil -- (audit 2026-11-13, decision 8, server_match#23) this newer spawn is wanted
]==], [==[⇥⇥pendingSpawns[id] = cframe
]==] },
	{ [==[⇥if combatant ~= nil then
⇥⇥pendingSpawns[combatant.Id] = nil
⇥⇥cancelledSpawns[combatant.Id] = nil -- (audit 2026-11-13, decision 8, server_match#23)
⇥⇥local character = combatant.Character
]==], [==[⇥if combatant ~= nil then
⇥⇥pendingSpawns[combatant.Id] = nil
⇥⇥local character = combatant.Character
]==] },
	{ [==[local function onCharacterAdded(player: Player, model: Model)
⇥local combatant = store:GetCombatantByPlayer(player)
⇥if combatant == nil then
⇥⇥return
⇥end
⇥if cancelledSpawns[combatant.Id] then
⇥⇥-- (audit 2026-11-13, decision 8, server_match#23) the late character of a cancelled spawn: removed, never attached
⇥⇥-- (the player stays Dead until the respawn RespawnService scheduled)
⇥⇥cancelledSpawns[combatant.Id] = nil
⇥⇥log:Info("combatant %d: the character of a cancelled spawn arrived; removed", combatant.Id)
⇥⇥task.defer(function()
⇥⇥⇥if player.Character == model then
⇥⇥⇥⇥player.Character = nil
⇥⇥⇥end
⇥⇥⇥model:Destroy()
⇥⇥end)
⇥⇥return
⇥end
]==], [==[local function onCharacterAdded(player: Player, model: Model)
⇥local combatant = store:GetCombatantByPlayer(player)
⇥if combatant == nil then
⇥⇥return
⇥end
]==] },
	{ [==[local pendingSpawns: { [CombatantId]: CFrame } = {}
-- (audit 2026-11-13, decision 8, server_match#23) players whose loading character belongs to a spawn RespawnService
-- abandoned (CancelSpawn): it is removed when it arrives instead of attaching; a newer SpawnCharacter clears the mark
local cancelledSpawns: { [CombatantId]: boolean } = {}
]==], [==[local pendingSpawns: { [CombatantId]: CFrame } = {}
]==] },
} },
{ "ServerScriptService.Server.Services.RankedService.RankedStoreNames", 1440599412, 4146766165, {
	{ [==[⇥StudioLadderPrefix = "InkwaveRankedLadder_Studio_S",
⇥-- (audit 2026-11-13, decision 6) RankedConfig.Storage.UseProfile: one key per player in the PROFILE store (DataService's): the
⇥-- ranked results waiting for a player whose profile was not loaded on the server that wrote them (RankedService/RankedProfile)
⇥ProfileInboxPrefix = "RankedInbox_",
]==], [==[⇥StudioLadderPrefix = "InkwaveRankedLadder_Studio_S",
]==] },
} },
{ "ServerScriptService.Server.Services.RankedService.RankedStore", 3058749146, 3303593289, {
	{ [==[export type Kind = "Mock" | "DataStore" | "Profile" -- (audit 2026-11-13, decision 6) "Profile": RankedService/RankedProfile.newBackend
]==], [==[export type Kind = "Mock" | "DataStore"
]==] },
	{ [==[⇥All dependencies are injected so specs run on the mock. Owner: Chat 22.
⇥(audit 2026-11-13, decision 6) Kind "Profile" (RankedConfig.Storage.UseProfile): the backend is RankedService/RankedProfile's
⇥over the loaded profiles (DataService:Update; key = the UserId, KeyPrefix ""); no DataStore of its own.
]==], [==[⇥All dependencies are injected so specs run on the mock. Owner: Chat 22.
]==] },
} },
{ "ServerStorage.Tests.Audit.Server.PurchaseLog.spec", 2852191606, 204537816, {
	{ [==[⇥⇥t.it("is profile schema v14 (now v15): a known field, empty on a new profile, as long as the receipts", function()
⇥⇥⇥t.expect(Migrations.CurrentVersion).toBe(15) -- (audit 2026-11-13, decision 6) v15 adds the ranked record
⇥⇥⇥t.expect(ProfileSchema.CurrentVersion).toBe(15)
]==], [==[⇥⇥t.it("is profile schema v14: a known field, empty on a new profile, as long as the receipts", function()
⇥⇥⇥t.expect(Migrations.CurrentVersion).toBe(14)
⇥⇥⇥t.expect(ProfileSchema.CurrentVersion).toBe(14)
]==] },
} },
{ "ServerScriptService.Server.Services.MissionsService.MissionsCore", 61437808, 2527589990, {
	{ [==[⇥self._stats.Writes += 1
⇥self._cache[player] = snapshot
⇥if #autoPaid > 0 then
⇥⇥-- (audit 2026-11-13, round 4: server_meta#40) paid at the rollover: saved soon, as a claim is
⇥⇥self._deps.Data.RequestSave(player)
⇥⇥self:_log(
⇥⇥⇥false,
⇥⇥⇥"%s (%s): the rollover paid finished, unclaimed dailies (AutoPayAtRollover): %s",
⇥⇥⇥tostring(player and player.Name),
⇥⇥⇥tostring(player and player.UserId),
⇥⇥⇥table.concat(autoPaid, "; ")
⇥⇥)
⇥end
⇥return true, nil
end
]==], [==[⇥self._stats.Writes += 1
⇥self._cache[player] = snapshot
⇥return true, nil
end
]==] },
	{ [==[⇥local userId = if type(player) ~= "nil" and type(player.UserId) == "number" then player.UserId else 0
⇥local autoPaid: { string } = {} -- (audit 2026-11-13, round 4: server_meta#40) what the rollover paid
⇥local ok, why = self._deps.Data.Update(player, function(profile: any)
⇥⇥table.clear(autoPaid)
⇥⇥-- (audit 2026-11-13, round 4: server_meta#40) AutoPayAtRollover: before prepare redraws the day
⇥⇥self:_payAtRollover(player, profile, now, autoPaid)
⇥⇥MissionsRules.prepare(profile, userId, now, context, self._config)
]==], [==[⇥local userId = if type(player) ~= "nil" and type(player.UserId) == "number" then player.UserId else 0
⇥local ok, why = self._deps.Data.Update(player, function(profile: any)
⇥⇥MissionsRules.prepare(profile, userId, now, context, self._config)
]==] },
	{ [==[--[[
⇥(audit 2026-11-13, round 4: server_meta#40) MissionsConfig.AutoPayAtRollover. Off (the default, the
⇥user's D3 pick: a daily pays when CLAIMED, never at completion): nothing, and a finished daily left unclaimed is
⇥lost at the rollover, as before. On: runs inside _write's one Update before MissionsRules.prepare, and only when
⇥that prepare rolls the stored day over (an earlier day; a stored day ahead of this server's clock is today and is
⇥never rolled): each daily the claim's own rule accepts (MissionsRules.check: finished, not claimed) is paid what
⇥that claim pays (its gems through Gems.add, MissionsRules.mark: Claimed + Xp.Daily on the track, its coins up to
⇥CurrencyMax) and listed in `paid`. An unfinished or claimed slot is never paid, and the redraw replaces the paid
⇥ones: nothing is paid twice. Never throws (that would block the rollover): a slot Gems refuses is left unpaid, as
⇥before, and logged.
]]
function MissionsCore._payAtRollover(self: Core, player: any, profile: any, now: number, paid: { string })
⇥local cfg = self._config
⇥local missions = profile.Missions
⇥if cfg.AutoPayAtRollover ~= true or type(missions) ~= "table" or type(missions.Daily) ~= "table" then
⇥⇥return
⇥end
⇥local today = MissionsDay.dayOf(now, cfg)
⇥if type(missions.Track) ~= "table" or type(missions.Day) ~= "number" or missions.Day >= today then
⇥⇥return -- not a rollover
⇥end
⇥for index = 1, #missions.Daily do
⇥⇥local allowed, _, grant = MissionsRules.check(missions, profile.Quests, "Daily", index, now, cfg)
⇥⇥if allowed and grant ~= nil then
⇥⇥⇥local added: boolean, problem: string? = true, nil
⇥⇥⇥if grant.Gems > 0 then
⇥⇥⇥⇥-- the claim's Gems path; a refusal changes nothing (DataService/Gems)
⇥⇥⇥⇥added, problem = self._deps.Gems.add(profile, grant.Gems)
⇥⇥⇥end
⇥⇥⇥if added then
⇥⇥⇥⇥MissionsRules.mark(missions, "Daily", index, now, cfg) -- Claimed + Xp.Daily on the track, as a claim
⇥⇥⇥⇥if grant.Coins > 0 then
⇥⇥⇥⇥⇥local cap = self._deps.CurrencyMax or 1e9
⇥⇥⇥⇥⇥profile.Currency = math.clamp(math.floor(profile.Currency + grant.Coins), 0, cap)
⇥⇥⇥⇥end
⇥⇥⇥⇥local line = "daily %d: +%d coins, +%d gems, +%d track XP"
⇥⇥⇥⇥table.insert(paid, string.format(line, index, grant.Coins, grant.Gems, grant.Xp))
⇥⇥⇥else
⇥⇥⇥⇥self:_log(
⇥⇥⇥⇥⇥true,
⇥⇥⇥⇥⇥"%s: the rollover left daily %d unpaid: Gems refused: %s",
⇥⇥⇥⇥⇥tostring(player and player.Name),
⇥⇥⇥⇥⇥index,
⇥⇥⇥⇥⇥tostring(problem)
⇥⇥⇥⇥)
⇥⇥⇥end
⇥⇥end
⇥end
end

--[[
⇥One write: prepare (the first draw, the rollover, swaps, top-ups), then body(profile, now). After a successful Update
⇥the stored field is cached. Returns (ok, why?).
⇥(audit 2026-11-13, round 4: server_meta#40) With AutoPayAtRollover on, the rollover's pay
⇥(_payAtRollover) comes first in the same Update; once written, what it paid is logged and saved soon.
]]
]==], [==[--[[
⇥One write: prepare (the first draw, the rollover, swaps, top-ups), then body(profile, now). After a successful Update
⇥the stored field is cached. Returns (ok, why?).
]]
]==] },
	{ [==[⇥(a counting batch no open slot needs skips the Update).
⇥(audit 2026-11-13, round 4: server_meta#40) MissionsConfig.AutoPayAtRollover (default false, D3): when on,
⇥that same Update first pays the finished, unclaimed dailies of the day it rolls over (_payAtRollover).
]==], [==[⇥(a counting batch no open slot needs skips the Update).
]==] },
	{ [==[⇥⇥⇥⇥profile.Crates[id] = math.min(have + count, CrateConfig.MaxOwned)
⇥⇥⇥⇥itemId, amount = id, profile.Crates[id] - have -- (audit 2026-11-13, Lows: server_meta#39) what was really added
]==], [==[⇥⇥⇥⇥profile.Crates[id] = math.min(have + count, CrateConfig.MaxOwned)
⇥⇥⇥⇥itemId, amount = id, count
]==] },
	{ [==[⇥⇥⇥⇥profile.Consumables[id] = math.min(have + count, ConsumableConfig.MaxOwned)
⇥⇥⇥⇥itemId, amount = id, profile.Consumables[id] - have -- (audit 2026-11-13, Lows: server_meta#39) what was really added
]==], [==[⇥⇥⇥⇥profile.Consumables[id] = math.min(have + count, ConsumableConfig.MaxOwned)
⇥⇥⇥⇥itemId, amount = id, count
]==] },
	{ [==[⇥⇥-- (audit 2026-11-13, Lows: server_meta#39) a tier's item / crate is checked before anything is marked: an unknown
⇥⇥-- kind or id, no item data or no room (the player already at MaxOwned) refuses with nothing changed (the tier was
⇥⇥-- marked claimed, nothing was added and the answer still said +1); the grant below reports what was really added
⇥⇥if reward ~= nil and reward.Kind ~= "Title" and reward.Kind ~= "Coins" and reward.Kind ~= "Gems" then
⇥⇥⇥local rewardId = reward.ItemId
⇥⇥⇥local itemRoom = 0
⇥⇥⇥if reward.Kind == "Item" and ConsumableConfig.IsItem(rewardId) and type(profile.Consumables) == "table" then
⇥⇥⇥⇥itemRoom = ConsumableConfig.MaxOwned - whole(profile.Consumables[rewardId])
⇥⇥⇥elseif reward.Kind == "Crate" and CrateConfig.IsCrate(rewardId) and type(profile.Crates) == "table" then
⇥⇥⇥⇥itemRoom = CrateConfig.MaxOwned - whole(profile.Crates[rewardId])
⇥⇥⇥end
⇥⇥⇥if itemRoom <= 0 then
⇥⇥⇥⇥self:_log(
⇥⇥⇥⇥⇥true,
⇥⇥⇥⇥⇥"%s: claim %s %s refused: its %s %s can't be added (unknown, or already at the most a player can own)",
⇥⇥⇥⇥⇥tostring(player and player.Name),
⇥⇥⇥⇥⇥tostring(kind),
⇥⇥⇥⇥⇥tostring(slot),
⇥⇥⇥⇥⇥tostring(reward.Kind),
⇥⇥⇥⇥⇥tostring(rewardId)
⇥⇥⇥⇥)
⇥⇥⇥⇥refusal = "Error"
⇥⇥⇥⇥return
⇥⇥⇥end
⇥⇥end
⇥⇥-- everything below changes the profile; nothing below can refuse
]==], [==[⇥⇥-- everything below changes the profile; nothing below can refuse
]==] },
} },
{ "ServerScriptService.Server.Services.ConsumableService.ConsumableCore", 2903801168, 278652095, {
	{ [==[⇥-- (audit 2026-11-13, Lows: server_meta#32) 1..ConsumableConfig.MaxGive per call, as M.GiveCount says (any count was taken)
⇥if not isWhole(count, 1, ConsumableConfig.MaxGive) then
⇥⇥return false, M.GiveCount
]==], [==[⇥if not isWhole(count, 1, math.huge) then
⇥⇥return false, M.GiveCount
]==] },
} },
{ "ServerScriptService.Server.Services.InventoryService.Arsenal", 3712205008, 4145338034, {
	{ [==[⇥elseif item.Kind == "Cosmetic" then
⇥⇥-- (audit 2026-11-13, Lows: server_meta#34) Ownership's rule, the one place: stored, start-owned or a free level
⇥⇥-- unlock, and a title only when granted (this counted a price-0 title as owned by level)
⇥⇥return Ownership.owns(profile, id)
]==], [==[⇥elseif item.Kind == "Cosmetic" then
⇥⇥return table.find(profile.OwnedCosmetics, id) ~= nil
⇥⇥⇥or item.StartOwned
⇥⇥⇥or (item.Price <= 0 and profile.Level >= item.UnlockLevel)
]==] },
	{ [==[local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
local Ownership = require(script.Parent.Ownership) -- (audit 2026-11-13, Lows: server_meta#34) the cosmetic / title ownership rule
]==], [==[local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog)
]==] },
} },
{ "ServerStorage.Tests.Quests.QuestService.spec", 2547463963, 613516744, {
	{ [==[⇥⇥⇥-- (audit 2026-11-13, Lows: server_meta#35) a rewarded source: an unknown (nil) one no longer counts
⇥⇥⇥t.expect(QuestGate.liveRound("FinalPhase", queue, "Queue", true)).toBe(true) -- overtime included
]==], [==[⇥⇥⇥t.expect(QuestGate.liveRound("FinalPhase", queue, nil, true)).toBe(true) -- overtime included
]==] },
} },
{ "ServerStorage.Tests.Data.Integration.DataFlow.spec", 2728905877, 1645118924, {
	{ [==[⇥⇥⇥⇥MatchId = "integration-" .. HttpService:GenerateGUID(false),
⇥⇥⇥⇥Source = "Queue", -- (audit 2026-11-13, Lows: server_meta#35) only a rewarded source pays (none = unknown)
]==], [==[⇥⇥⇥⇥MatchId = "integration-" .. HttpService:GenerateGUID(false),
]==] },
} },
{ "ReplicatedStorage.Shared.Missions.MissionsRules", 3739079822, 2914574301, {
	{ [==[⇥-- (audit 2026-11-13, Lows: server_meta#40) only roll forward: a stored day newer than this server's today (its clock a
⇥-- few seconds behind at 00:00 UTC, the player just came from a server that rolled over) is today: never redrawn as the
⇥-- old day (the swaps and top-ups below use it too)
⇥if type(missions.Day) == "number" and missions.Day > today and missions.Day <= today + 1 then -- at most one day ahead (skew)
⇥⇥today = missions.Day
⇥end
⇥if missions.Day ~= today then
⇥⇥local last = if whole(missions.Day) > 0 then templatesOf(missions.Daily) else {}
]==], [==[⇥if missions.Day ~= today then
⇥⇥local last = if whole(missions.Day) > 0 then templatesOf(missions.Daily) else {}
]==] },
} },
{ "ServerScriptService.Server.Services.QuestService", 2687453065, 3080298527, {
	{ [==[⇥table.clear(connections)
⇥-- (audit 2026-11-13, Lows: server_meta#43) and every player's Deployed watch
⇥for _, watch in deployedWatch do
⇥⇥watch:Disconnect()
⇥end
⇥table.clear(deployedWatch)
end
]==], [==[⇥table.clear(connections)
end
]==] },
	{ [==[⇥if tracker ~= nil then
⇥⇥tracker:FlushDamage()
⇥⇥-- (audit 2026-11-13, Lows: server_meta#15) the running match's leavers are counted here, as on a leave: this unit
⇥⇥-- stops before DataService:Stop fires ProfileReleasing (this handler is disconnected by then) and before MatchService
⇥⇥-- ends the match. countLeaver counts a player once per match, so one already counted is skipped
⇥⇥for _, player in Players:GetPlayers() do
⇥⇥⇥local ok, problem = pcall(onProfileReleasing, player)
⇥⇥⇥if not ok then
⇥⇥⇥⇥log:Warn("%s (%d): leaver count at shutdown failed: %s", player.Name, player.UserId, tostring(problem))
⇥⇥⇥end
⇥⇥end
⇥end
⇥running = false
]==], [==[⇥if tracker ~= nil then
⇥⇥tracker:FlushDamage()
⇥end
⇥running = false
]==] },
	{ [==[⇥⇥⇥task.delay(1, function() -- after ParticipantLeft and the leave hook, whatever order they run in
⇥⇥⇥⇥-- (audit 2026-11-13, Lows: server_meta#43) the player's Deployed watch goes with the rest of their state
⇥⇥⇥⇥local watch = deployedWatch[player]
⇥⇥⇥⇥deployedWatch[player] = nil
⇥⇥⇥⇥if watch ~= nil then
⇥⇥⇥⇥⇥watch:Disconnect()
⇥⇥⇥⇥end
⇥⇥⇥⇥tracker:Forget(player)
]==], [==[⇥⇥⇥task.delay(1, function() -- after ParticipantLeft and the leave hook, whatever order they run in
⇥⇥⇥⇥tracker:Forget(player)
]==] },
	{ [==[⇥update()
⇥-- (audit 2026-11-13, Lows: server_meta#43) per player: the leave below (and Stop) disconnects it
⇥deployedWatch[player] = player:GetAttributeChangedSignal(PLAYER_ATTRIBUTES.Deployed):Connect(update)
end
]==], [==[⇥update()
⇥table.insert(connections, player:GetAttributeChangedSignal(PLAYER_ATTRIBUTES.Deployed):Connect(update))
end
]==] },
	{ [==[local playersById: { [number]: Player } = {}
-- (audit 2026-11-13, Lows: server_meta#43) each player's Deployed watch, kept per player and disconnected when they
-- leave (it was kept in `connections` until Stop: one more per joining player, for the life of the server)
local deployedWatch: { [Player]: RBXScriptConnection } = {}
]==], [==[local playersById: { [number]: Player } = {}
]==] },
} },
}
]======]
part.Parent = holder
assert(loadstring(part.Value) ~= nil, "part does not compile")
return "stored part 15 of 17: " .. #(loadstring(part.Value) :: any)() .. " jobs"
