-- audit-server rollback part 7 of 17 (2026-11-12): stores reverse jobs only, changes no script
local SS = game:GetService("ServerStorage")
local holder = SS.DevTools:FindFirstChild("AuditServerRollback")
if holder == nil then
	holder = Instance.new("Folder")
	holder.Name = "AuditServerRollback"
	holder.Archivable = false
	holder.Parent = SS.DevTools
end
local part = holder:FindFirstChild("Part7") or Instance.new("StringValue")
part.Name = "Part7"
part.Archivable = false
part.Value = [======[
return {
{ "ServerScriptService.Server.Services.AdminService", 1193790881, 1332876533, {
	{ [==[⇥⇥⇥⇥Args = auditArgs(def, if type(args) == "table" then args else {}), -- (audit 2026-11-13, Lows: server_meta#49)
]==], [==[⇥⇥⇥⇥Args = describeArgs(if type(args) == "table" then args else {}),
]==] },
	{ [==[⇥⇥local args = auditArgs(ctx.Command, ctx.Raw or {}) -- (audit 2026-11-13, Lows: server_meta#49) no free text as typed
]==], [==[⇥⇥local args = describeArgs(ctx.Raw or {})
]==] },
	{ [==[local function describeArgs(raw: { any }): { string }
⇥local out = {}
⇥for _, value in raw do
⇥⇥table.insert(out, if type(value) == "string" then value else tostring(value))
⇥end
⇥return out
end

-- (audit 2026-11-13, Lows: server_meta#49) the args the audit keeps (and so `logs`, which shows them to every admin,
-- the profile-store copy and the server log line): never free text as typed. A command's Span Text arg (an announce /
-- shutdown message, a kick / ban reason: only ever shown filtered) becomes "[<arg name>]": every string from the first
-- slot that arg can fill (an earlier arg with When may be inactive) is replaced, a run of them by one mark. The rest
-- stays as describeArgs gives it (ids, names, numbers, the confirm flag, help's one-word query).
local function auditArgs(def: any, raw: { any }): { string }
⇥local defArgs: { any } = if type(def) == "table" and type(def.Args) == "table" then def.Args else {}
⇥local span: any = nil
⇥local slot = 1
⇥for _, argDef in defArgs do
⇥⇥if type(argDef) == "table" and argDef.Type == "Text" and type(argDef.Options) == "table" and argDef.Options.Span == true then
⇥⇥⇥span = argDef
⇥⇥⇥break
⇥⇥elseif type(argDef) == "table" and argDef.When == nil then
⇥⇥⇥slot += 1
⇥⇥end
⇥end
⇥if span == nil then
⇥⇥return describeArgs(raw)
⇥end
⇥local mark = "[" .. tostring(span.Name) .. "]"
⇥local out: { string } = {}
⇥for index, value in raw do
⇥⇥if type(value) ~= "string" or (type(index) == "number" and index < slot) then
⇥⇥⇥table.insert(out, if type(value) == "string" then value else tostring(value))
⇥⇥elseif out[#out] ~= mark then
⇥⇥⇥table.insert(out, mark)
⇥⇥end
⇥end
⇥return out
end
]==], [==[local function describeArgs(raw: { any }): { string }
⇥local out = {}
⇥for _, value in raw do
⇥⇥table.insert(out, if type(value) == "string" then value else tostring(value))
⇥end
⇥return out
end
]==] },
	{ [==[⇥⇥⇥⇥-- (audit 2026-11-13, Lows: server_meta#49) everyone sees it: filtered in the public text context
⇥⇥⇥⇥return TextService:FilterStringAsync(text, fromUserId, Enum.TextFilterContext.PublicChat):GetNonChatStringForBroadcastAsync()
]==], [==[⇥⇥⇥⇥return TextService:FilterStringAsync(text, fromUserId):GetNonChatStringForBroadcastAsync()
]==] },
	{ [==[⇥⇥return fire(player, { Kind = KIND_CATALOG, Data = getCatalog(player) }) -- (audit 2026-11-13, decision 5) their role's
]==], [==[⇥⇥return fire(player, { Kind = KIND_CATALOG, Data = getCatalog() })
]==] },
	{ [==[⇥-- (audit 2026-11-13, decision 5) the roles: AdminConfig's, or opts.Roles; a runtime given its own Admins and no Roles
⇥-- (the specs) makes every admin an Owner, exactly as before. The daily totals read the effects' clock (UTC days).
⇥local roleConfig: any = if opts.Roles ~= nil then opts.Roles elseif opts.Admins ~= nil then nil else AdminConfig
⇥runtime.Roles = Roles.new(roleConfig, function(): number
⇥⇥return effects.Now()
⇥end)

⇥local deps = {
⇥⇥Admins = runtime.Admins,
⇥⇥Roles = runtime.Roles, -- (audit 2026-11-13, decision 5)
]==], [==[⇥local deps = {
⇥⇥Admins = runtime.Admins,
]==] },
	{ [==[⇥-- (audit 2026-11-13, decision 5) an Owner (or no caller) gets the one cached catalog; another role a copy with only its
⇥-- commands, Confirm on its Economy ones
⇥local function getCatalog(caller: any?): any
⇥⇥local catalog = getRegistry():Catalog()
⇥⇥if caller == nil or runtime.Roles == nil then
⇥⇥⇥return catalog
⇥⇥end
⇥⇥return runtime.Roles:CatalogFor(caller, catalog)
⇥end
]==], [==[⇥local function getCatalog(): any
⇥⇥return getRegistry():Catalog()
⇥end
]==] },
	{ [==[⇥Admins: { number }?, -- default AdminConfig.Admins
⇥Roles: any?, -- (audit 2026-11-13, decision 5) role config in AdminConfig's shape; default AdminConfig, or none (every
⇥-- admin an Owner, as before) when Admins is given (the specs)
]==], [==[⇥Admins: { number }?, -- default AdminConfig.Admins
]==] },
	{ [==[local Registry = require(script.Registry)
local Roles = require(script.Roles) -- (audit 2026-11-13, decision 5)
]==], [==[local Registry = require(script.Registry)
]==] },
	{ [==[⇥Admins get the Player attribute IsAdmin = true on join (never set for anyone else), and their
⇥catalog is pushed right after.
⇥(audit 2026-11-13, decision 5) Roles (AdminService.Roles; AdminConfig Members, Roles, Capabilities, EconomyDaily): an
⇥Owner (both developers) runs every command exactly as before and gets the one cached catalog; any other role gets only
⇥its capabilities' commands (a copy of the catalog, Confirm on its Economy ones) and daily totals on its Economy commands
⇥(this server's memory). The Dispatcher checks the capability, the confirm and the totals.
]==], [==[⇥Admins get the Player attribute IsAdmin = true on join (never set for anyone else), and their
⇥catalog is pushed right after.
]==] },
	{ [==[⇥⇥⇥⇥(Players :: any):BanAsync(config)
⇥⇥⇥⇥RobloxEvents.kick(nil, "AdminBan") -- (audit 2026-11-13, rules + scale) counted only (no Player to log with)
]==], [==[⇥⇥⇥⇥(Players :: any):BanAsync(config)
]==] },
	{ [==[⇥⇥⇥RobloxEvents.kick(player, "Admin") -- (audit 2026-11-13, rules + scale)
⇥⇥⇥player:Kick(message)
⇥⇥end,
⇥⇥Ban = function(]==], [==[⇥⇥⇥player:Kick(message)
⇥⇥end,
⇥⇥Ban = function(]==] },
	{ [==[local Registry = require(script.Registry)
local RobloxEvents = require(game:GetService("ServerScriptService").Server.Services.AnalyticsService.RobloxEvents) -- (audit 2026-11-13, rules + scale) analytics
]==], [==[local Registry = require(script.Registry)
]==] },
	{ [==[function AdminService:Stop()
⇥for _, connection in connections do
⇥⇥connection:Disconnect()
⇥end
⇥table.clear(connections)
⇥-- (audit 2026-11-12, D3 / server_meta#11) server shutdown: the last audit entries go to the store (yields)
⇥auditFlushing = false
⇥if auditRuntime ~= nil then
⇥⇥flushAudit(auditRuntime)
⇥end
end
]==], [==[function AdminService:Stop()
⇥for _, connection in connections do
⇥⇥connection:Disconnect()
⇥end
⇥table.clear(connections)
end
]==] },
	{ [==[⇥table.insert(connections, Players.PlayerAdded:Connect(function(player: Player)
⇥⇥runtime:MarkPlayer(player)
⇥end))
⇥-- (audit 2026-11-12, D3 / server_meta#11) the audit goes to the profile store every AUDIT_FLUSH_EVERY seconds
⇥auditRuntime = runtime
⇥auditFlushing = true
⇥task.spawn(function()
⇥⇥while auditFlushing do
⇥⇥⇥task.wait(AUDIT_FLUSH_EVERY)
⇥⇥⇥if auditFlushing then
⇥⇥⇥⇥flushAudit(runtime)
⇥⇥⇥end
⇥⇥end
⇥end)
]==], [==[⇥table.insert(connections, Players.PlayerAdded:Connect(function(player: Player)
⇥⇥runtime:MarkPlayer(player)
⇥end))
]==] },
	{ [==[local live: any = nil
local connections: { RBXScriptConnection } = {}

-- (audit 2026-11-12, D3 / server_meta#11) The audit goes to the profile store: every AUDIT_FLUSH_EVERY seconds the
-- entries not yet written (oldest first, AUDIT_BATCH per write) go to DataService:AppendAdminAudit, and once more on Stop
-- (server shutdown). A failed write puts them back for the next try (a warning at most every 5 minutes).
local AUDIT_FLUSH_EVERY = 60
local AUDIT_BATCH = 100
local auditRuntime: any = nil
local auditFlushing = false
local auditWarnedAt = -math.huge

-- One stored audit record (plain, size-capped): who (Source admin:<UserId>), what, the answer, which server.
local function auditRecord(entry: any): any
⇥local args = {}
⇥for index, arg in (entry.Args or {}) :: { any } do
⇥⇥if index > 12 then
⇥⇥⇥break
⇥⇥end
⇥⇥table.insert(args, string.sub(tostring(arg), 1, 60))
⇥end
⇥return {
⇥⇥At = entry.At,
⇥⇥UserId = entry.UserId,
⇥⇥Source = "admin:" .. tostring(entry.UserId),
⇥⇥Name = entry.Name,
⇥⇥Command = entry.Command,
⇥⇥Args = args,
⇥⇥Ok = entry.Ok,
⇥⇥Text = string.sub(tostring(entry.Text), 1, 200),
⇥⇥DryRun = entry.DryRun,
⇥⇥Refused = entry.Refused == true,
⇥⇥JobId = game.JobId,
⇥}
end

-- Writes the pending audit entries in batches. Yields. Stops at the first failed write (those entries go back).
local function flushAudit(runtime: any)
⇥local audit = runtime.Audit
⇥local dataModule = script.Parent:FindFirstChild("DataService")
⇥if audit == nil or type(audit.TakePending) ~= "function" or dataModule == nil or not dataModule:IsA("ModuleScript") then
⇥⇥return
⇥end
⇥while true do
⇥⇥local batch = audit:TakePending(AUDIT_BATCH)
⇥⇥if #batch == 0 then
⇥⇥⇥return
⇥⇥end
⇥⇥local records = {}
⇥⇥for _, entry in batch do
⇥⇥⇥table.insert(records, auditRecord(entry))
⇥⇥end
⇥⇥local ok, saved, problem = pcall(function(): (boolean, string?)
⇥⇥⇥return (require :: any)(dataModule):AppendAdminAudit(records)
⇥⇥end)
⇥⇥if not (ok and saved == true) then
⇥⇥⇥audit:Requeue(batch)
⇥⇥⇥local now = os.clock()
⇥⇥⇥if now - auditWarnedAt >= 300 then
⇥⇥⇥⇥auditWarnedAt = now
⇥⇥⇥⇥warn("[Admin] the audit could not be saved yet (" .. tostring(if ok then problem else saved) .. "); retrying later")
⇥⇥⇥end
⇥⇥⇥return
⇥⇥end
⇥end
end
]==], [==[local live: any = nil
local connections: { RBXScriptConnection } = {}
]==] },
	{ [==[⇥⇥if not ran then
⇥⇥⇥logger:Info("refused %s from %s: %s", commandName, nameOf(player), result.Text)
⇥⇥⇥-- (audit 2026-11-12, D3 / server_meta#11) a refused attempt is audited too
⇥⇥⇥local now = 0
⇥⇥⇥pcall(function()
⇥⇥⇥⇥now = effects.Now()
⇥⇥⇥end)
⇥⇥⇥runtime.Audit:Add({
⇥⇥⇥⇥At = now,
⇥⇥⇥⇥UserId = Admins.userIdOf(player) or 0,
⇥⇥⇥⇥Name = nameOf(player),
⇥⇥⇥⇥Command = string.sub(commandName, 1, 40),
⇥⇥⇥⇥Args = describeArgs(if type(args) == "table" then args else {}),
⇥⇥⇥⇥Ok = false,
⇥⇥⇥⇥Text = tostring(result.Text),
⇥⇥⇥⇥DryRun = false,
⇥⇥⇥⇥Refused = true,
⇥⇥⇥})
⇥⇥end
]==], [==[⇥⇥if not ran then
⇥⇥⇥logger:Info("refused %s from %s: %s", commandName, nameOf(player), result.Text)
⇥⇥end
]==] },
	{ [==[-- (audit 2026-11-12, D3 / server_meta#8 #9) Turns powers off and ends freezes / flights: every one when a ranked match
-- starts, the non-admins' and bots' (exceptAdmins) when the last admin leaves. One [Admin] line when anything ended.
local function clearPowers(runtime: any, exceptAdmins: boolean, why: string)
⇥local cleared, ended = 0, 0
⇥local powersModule = script:FindFirstChild("Powers")
⇥if powersModule ~= nil and powersModule:IsA("ModuleScript") then
⇥⇥local ok, count = pcall(function(): number
⇥⇥⇥return (require :: any)(powersModule).ClearAll(exceptAdmins)
⇥⇥end)
⇥⇥if ok and type(count) == "number" then
⇥⇥⇥cleared = count
⇥⇥elseif not ok then
⇥⇥⇥warn("[Admin] clearing the powers failed: " .. tostring(count))
⇥⇥end
⇥end
⇥local actions = runtime.GetActions()
⇥if type(actions) == "table" and type(actions.ReleaseAll) == "function" then
⇥⇥local ok, count = pcall(actions.ReleaseAll, exceptAdmins)
⇥⇥if ok and type(count) == "number" then
⇥⇥⇥ended = count
⇥⇥elseif not ok then
⇥⇥⇥warn("[Admin] ending freezes / flights failed: " .. tostring(count))
⇥⇥end
⇥end
⇥if cleared + ended > 0 then
⇥⇥log:Info("%s: %d power(s) off, %d freeze(s) / flight(s) ended", why, cleared, ended)
⇥end
end

function AdminService:Start()
⇥local runtime = liveRuntime()
⇥runtime.GetActions() -- load AdminService.Actions now (its listeners), if it exists
⇥startPowers()
⇥-- (audit 2026-11-12, D3 / server_meta#8) a ranked match starts: every admin power, freeze and flight ends
⇥local matchModule = script.Parent:FindFirstChild("MatchService")
⇥if matchModule ~= nil and matchModule:IsA("ModuleScript") then
⇥⇥local ok, problem = pcall(function()
⇥⇥⇥local MatchService = (require :: any)(matchModule)
⇥⇥⇥table.insert(connections, MatchService.MatchStarted:Connect(function(_matchId: any, settings: any)
⇥⇥⇥⇥if type(settings) == "table" and settings.Ranked == true then
⇥⇥⇥⇥⇥clearPowers(runtime, false, "a ranked match started")
⇥⇥⇥⇥end
⇥⇥⇥end))
⇥⇥end)
⇥⇥if not ok then
⇥⇥⇥warn("[Admin] no ranked-start clear: " .. tostring(problem))
⇥⇥end
⇥end
⇥-- (audit 2026-11-12, D3 / server_meta#9) the last admin leaves: the non-admins' (and bots') powers, freezes and flights end
⇥table.insert(connections, Players.PlayerRemoving:Connect(function(player: Player)
⇥⇥if player:GetAttribute(IS_ADMIN) ~= true then
⇥⇥⇥return
⇥⇥end
⇥⇥for _, other in Players:GetPlayers() do
⇥⇥⇥if other ~= player and other:GetAttribute(IS_ADMIN) == true then
⇥⇥⇥⇥return
⇥⇥⇥end
⇥⇥end
⇥⇥clearPowers(runtime, true, "the last admin (" .. player.Name .. ") left")
⇥end))]==], [==[function AdminService:Start()
⇥local runtime = liveRuntime()
⇥runtime.GetActions() -- load AdminService.Actions now (its listeners), if it exists
⇥startPowers()]==] },
	{ [==[⇥⇥return nil
⇥end, -90)
⇥-- (audit 2026-11-12, D3 / server_meta#8) nothing that changes a round while a ranked match runs (-80)
⇥runtime.Hooks:Register("BeforeRun", function(ctx: any): string?
⇥⇥local command = ctx.Command
⇥⇥if type(command) ~= "table" or not RANKED_LOCKED_GROUPS[command.Group] or RANKED_ALLOWED[command.Name] then
⇥⇥⇥return nil
⇥⇥end
⇥⇥if rankedMatchRunning(ctx.Services) then
⇥⇥⇥return "A ranked match is running: admin tools can't change it"
⇥⇥end
⇥⇥return nil
⇥end, -80)
⇥runtime.Hooks:Register("AfterRun", function(ctx: any): string?]==], [==[⇥⇥return nil
⇥end, -90)
⇥runtime.Hooks:Register("AfterRun", function(ctx: any): string?]==] },
	{ [==[local PROTECTED_COMMANDS: { [string]: boolean } = { kick = true, ban = true }
-- (audit 2026-11-12, D3 / server_meta#8) the command groups that change a round, refused while a ranked match runs
-- (an announcement excepted): RankedService rates the match whatever an admin did to it
local RANKED_LOCKED_GROUPS: { [string]: boolean } = { Movement = true, Players = true, Match = true }
local RANKED_ALLOWED: { [string]: boolean } = { announce = true }

-- (audit 2026-11-12, D3 / server_meta#8) Whether the running match is ranked (its settings say so). A MatchService that
-- can't answer (not started: Edit-mode specs, early boot) has no match, so no ranked one: this fails open (ranked can't
-- be queued on a live server while its results aren't saved), with a warning at most once a minute so it is visible.
local rankedWarnedAt = -math.huge
local function rankedMatchRunning(services: any): boolean
⇥local ok, settings = pcall(function(): any
⇥⇥local match = if services then services.MatchService else nil
⇥⇥if type(match) ~= "table" or type(match.GetMatchSettings) ~= "function" then
⇥⇥⇥return nil
⇥⇥end
⇥⇥return match:GetMatchSettings()
⇥end)
⇥if not ok then
⇥⇥local now = os.clock()
⇥⇥if now - rankedWarnedAt >= 60 then
⇥⇥⇥rankedWarnedAt = now
⇥⇥⇥warn("[Admin] couldn't ask MatchService whether a ranked match is running, so admin tools stay allowed: " .. tostring(settings))
⇥⇥end
⇥⇥return false
⇥end
⇥return type(settings) == "table" and settings.Ranked == true
end
]==], [==[local PROTECTED_COMMANDS: { [string]: boolean } = { kick = true, ban = true }
]==] },
} },
{ "ServerScriptService.Server.Services.AdminService.Audit", 2526072154, 2697525693, {
	{ [==[⇥function buffer.Clear(_self: Buffer)
⇥⇥table.clear(items)
⇥⇥head = 0
⇥⇥count = 0
⇥end

⇥function buffer.TakePending(_self: Buffer, max: number?): { Entry }
⇥⇥local n = #pending
⇥⇥if type(max) == "number" and max == max then
⇥⇥⇥n = math.clamp(math.floor(max), 0, n)
⇥⇥end
⇥⇥local out = table.move(pending, 1, n, 1, table.create(n))
⇥⇥pending = table.move(pending, n + 1, #pending, 1, {})
⇥⇥return out
⇥end

⇥function buffer.Requeue(_self: Buffer, entries: { Entry })
⇥⇥local merged = table.move(entries, 1, #entries, 1, table.create(#entries + #pending))
⇥⇥table.move(pending, 1, #pending, #merged + 1, merged)
⇥⇥local extra = #merged - PENDING_MAX
⇥⇥if extra > 0 then
⇥⇥⇥merged = table.move(merged, extra + 1, #merged, 1, table.create(PENDING_MAX))
⇥⇥end
⇥⇥pending = merged
⇥end
]==], [==[⇥function buffer.Clear(_self: Buffer)
⇥⇥table.clear(items)
⇥⇥head = 0
⇥⇥count = 0
⇥end
]==] },
	{ [==[⇥⇥items[head] = table.freeze(copy)
⇥⇥count = math.min(count + 1, capacity)
⇥⇥table.insert(pending, items[head])
⇥⇥if #pending > PENDING_MAX then
⇥⇥⇥table.remove(pending, 1)
⇥⇥end
⇥end
]==], [==[⇥⇥items[head] = table.freeze(copy)
⇥⇥count = math.min(count + 1, capacity)
⇥end
]==] },
	{ [==[⇥local count = 0
⇥local pending: { Entry } = {} -- (audit 2026-11-12, server_meta#11) not yet written to the store, oldest first

⇥local buffer = {} :: Buffer
]==], [==[⇥local count = 0

⇥local buffer = {} :: Buffer
]==] },
	{ [==[⇥Clear: (self: Buffer) -> (),
⇥TakePending: (self: Buffer, max: number?) -> { Entry }, -- (audit 2026-11-12, server_meta#11)
⇥Requeue: (self: Buffer, entries: { Entry }) -> (),
}

-- (audit 2026-11-12, server_meta#11) the most entries kept waiting for the store (oldest dropped first)
local PENDING_MAX = 1000
]==], [==[⇥Clear: (self: Buffer) -> (),
}
]==] },
	{ [==[⇥DryRun: boolean,
⇥Refused: boolean?, -- (audit 2026-11-12, server_meta#11) refused before it ran (not an admin, bad args, a guard, a hook)
}
]==], [==[⇥DryRun: boolean,
}
]==] },
	{ [==[⇥⇥:Count() -> number
⇥⇥:Clear()
⇥⇥(audit 2026-11-12, D3 / server_meta#11) every added entry also waits in a pending list (newest PENDING_MAX) until
⇥⇥AdminService writes it to the profile store (DataService:AppendAdminAudit):
⇥⇥:TakePending(max?) -> { Entry }   the oldest pending entries, removed from the list
⇥⇥:Requeue(entries)                 puts entries a write failed on back in front, for the next try
⇥⇥Clear() leaves the pending list alone (cleared entries are still written).
]==], [==[⇥⇥:Count() -> number
⇥⇥:Clear()
]==] },
} },
{ "ServerScriptService.Server.Services.AdminService.Commands.craterig", 609828982, 2523677951, {
	{ [==[⇥Description = "Force the rarity of your own next crate rolls (Studio only)",]==], [==[⇥Description = "Force the rarity of your own next crate rolls (this server only)",]==] },
	{ [==[local function run(ctx: any, tier: any, count: any): any
⇥if ctx.IsStudio ~= true then -- (audit 2026-11-12, D3 / server_meta#10)
⇥⇥return ctx.Fail("Crate rigging is a Studio test tool: never on a live server")
⇥end
⇥local service = crateService(ctx)]==], [==[local function run(ctx: any, tier: any, count: any): any
⇥local service = crateService(ctx)]==] },
	{ [==[⇥  own crates only, never saved; the next rig replaces it. Logged (ctx.Log) besides the admin audit line.
⇥(audit 2026-11-12, D3 / server_meta#10) Studio only: crates are paid random items (gems), so a live server never rigs
⇥a roll (CrateService:Rig refuses there too).]==], [==[⇥  own crates only, never saved; the next rig replaces it. Logged (ctx.Log) besides the admin audit line.]==] },
} },
{ "ServerScriptService.Server.Services.AdminService.Commands.quest", 780851194, 3373022537, {
	{ [==[⇥  reroll    QuestService:Reroll(player, slot): a fresh quest of the same tier, progress 0. (audit 2026-11-12,
⇥            server_meta#13) Never a paid quest: complete-then-reroll paid the same slot again and again.]==], [==[⇥  reroll    QuestService:Reroll(player, slot): a fresh quest of the same tier, progress 0 (it can be completed
⇥            and paid again: an admin tool)]==] },
} },
{ "ServerScriptService.Server.Services.QuestService.QuestTracker", 2922133254, 3204099614, {
	{ [==[⇥⇥table.clear(done)
⇥⇥-- (audit 2026-11-13, Lows: server_meta#40) only roll forward: a stored week newer than this server's (its clock a few
⇥⇥-- seconds behind at the weekly reset, the player just came from a server that rolled over) is the current week: never
⇥⇥-- redrawn as the old one, and the body works in it too
⇥⇥local stored = if type(profile.Quests) == "table" then profile.Quests.Week else nil
⇥⇥local current = if type(stored) == "number" and stored > week and stored <= week + 1 then stored else week -- at most one week ahead (skew)
⇥⇥self:_prepare(player, profile, current, done)
⇥⇥if body ~= nil then
⇥⇥⇥body(profile, done, current)
⇥⇥end
]==], [==[⇥⇥table.clear(done)
⇥⇥self:_prepare(player, profile, week, done)
⇥⇥if body ~= nil then
⇥⇥⇥body(profile, done, week)
⇥⇥end
]==] },
	{ [==[⇥Every write is ONE deps.Data.Update that first "prepares" the quests: a new week (Quests.Week < this week; a newer
⇥stored week is kept: audit 2026-11-13, Lows: server_meta#40) draws
]==], [==[⇥Every write is ONE deps.Data.Update that first "prepares" the quests: a new week (Quests.Week ~= this week) draws
]==] },
	{ [==[⇥⇥⇥-- (audit 2026-11-12, shared#17) a server-side random salt (was the unix second, which a client could time)
⇥⇥⇥config.Salt = (tonumber(config.Salt) or 0) + rerollRandom:NextInteger(1, 1000000)]==], [==[⇥⇥⇥config.Salt = (tonumber(config.Salt) or 0) + math.floor(self._now()) % 1000000]==] },
	{ [==[local QuestTracker = {}

-- (audit 2026-11-12, shared#17) unseeded: the paid reroll's salt, which no client can predict
local rerollRandom = Random.new()
]==], [==[local QuestTracker = {}
]==] },
	{ [==[⇥⇥-- (audit 2026-11-12, server_meta#13) a paid quest is never rerolled, by an admin either (complete then reroll paid
⇥⇥-- the slot again and again); the Quest Reroll consumable also skips a finished one
⇥⇥if current.Paid == true or (pay ~= nil and current.Progress >= current.Target) then
⇥⇥⇥result = "AlreadyDone"
⇥⇥⇥return
⇥⇥end]==], [==[⇥⇥if pay ~= nil and (current.Paid == true or current.Progress >= current.Target) then
⇥⇥⇥result = "AlreadyDone"
⇥⇥⇥return
⇥⇥end]==] },
} },
{ "ServerScriptService.Server.Services.CrateService", 2091525502, 3122023772, {
	{ [==[⇥⇥Report = function(player: any, category: string, severity: any, detail: string?)
⇥⇥⇥SecurityService:ReportViolation(player, category, severity, detail)
⇥⇥end,
⇥⇥-- (audit 2026-11-12, D5 / server_meta#6) a crate type sold for gems opens only where paid random items are allowed
⇥⇥PaidRandomRestricted = function(player: any, crateId: string): boolean
⇥⇥⇥if not PAID_CRATES[crateId] then
⇥⇥⇥⇥return false
⇥⇥⇥end
⇥⇥⇥return paidRandomRestricted[player] ~= false
⇥⇥end,
⇥})]==], [==[⇥⇥Report = function(player: any, category: string, severity: any, detail: string?)
⇥⇥⇥SecurityService:ReportViolation(player, category, severity, detail)
⇥⇥end,
⇥})]==] },
	{ [==[local function unwatch(player: Player)
⇥paidRandomRestricted[player] = nil -- (audit 2026-11-12, D5)
⇥local connection = playerConnections[player]]==], [==[local function unwatch(player: Player)
⇥local connection = playerConnections[player]]==] },
	{ [==[-- (audit 2026-11-12, D5 / server_meta#6) the crate types sold for gems (paid random items) and, per player, whether
-- PolicyService restricts paid random items (fetched once per session; absent = not known = restricted, fail closed)
local PAID_CRATES: { [string]: boolean } = {}
for _, offerId in ShopCatalog.OfferOrder do
⇥local offer = ShopCatalog.offer(offerId)
⇥if offer ~= nil and offer.Random == true and type(offer.CrateId) == "string" then
⇥⇥PAID_CRATES[offer.CrateId] = true
⇥end
end
local paidRandomRestricted: { [Player]: boolean } = {}

local function fetchPolicy(player: Player)
⇥task.spawn(function()
⇥⇥local ok, info = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
⇥⇥if ok and type(info) == "table" and player.Parent ~= nil then
⇥⇥⇥paidRandomRestricted[player] = info.ArePaidRandomItemsRestricted ~= false
⇥⇥elseif not ok then
⇥⇥⇥log:Warn("PolicyService failed for %s: paid crates stay closed this session (%s)", player.Name, tostring(info))
⇥⇥end
⇥end)
end

local function watch(player: Player)
⇥if paidRandomRestricted[player] == nil then
⇥⇥fetchPolicy(player) -- (audit 2026-11-12, D5)
⇥end
⇥local current = core]==], [==[local function watch(player: Player)
⇥local current = core]==] },
	{ [==[local RequestSchemas = require(ReplicatedStorage.Shared.Networking.RequestSchemas)
local Schema = require(ReplicatedStorage.Shared.Networking.Schema)
local ShopCatalog = require(ReplicatedStorage.Shared.Config.ShopCatalog) -- (audit 2026-11-12, D5) the crates sold for gems]==], [==[local RequestSchemas = require(ReplicatedStorage.Shared.Networking.RequestSchemas)
local Schema = require(ReplicatedStorage.Shared.Networking.Schema)]==] },
	{ [==[local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService") -- (audit 2026-11-12, D5)]==], [==[local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")]==] },
	{ [==[function CrateService:Rig(player: Player, tier: string, count: number): (boolean, string?)
⇥if not RunService:IsStudio() then -- (audit 2026-11-12, D3 / server_meta#10) a live server never rigs a roll
⇥⇥return false, "Crate rigging is Studio only"
⇥end
⇥local current = core]==], [==[function CrateService:Rig(player: Player, tier: string, count: number): (boolean, string?)
⇥local current = core]==] },
} },
{ "ReplicatedStorage.Shared.Config.CrateConfig", 633672226, 464130085, {
	{ [==[⇥⇥Style = def.Style or "Default",
⇥⇥Icon = def.Icon, -- (audit 2026-11-12, modular)
⇥⇥Rarity = def.Rarity,
]==], [==[⇥⇥Style = def.Style or "Default",
]==] },
	{ [==[⇥⇥Accent = "#FF3B3B", Accent2 = "#FFF3E2", Value = 5000,
⇥⇥Icon = "rbxassetid://84947905280829", Rarity = "Legendary", -- (audit 2026-11-12, modular) (the user's art)
]==], [==[⇥⇥Accent = "#FF3B3B", Accent2 = "#FFF3E2", Value = 5000,
]==] },
	{ [==[⇥⇥Accent = "#FFD166", Accent2 = "#8A5CFF", Value = 6000,
⇥⇥Icon = "rbxassetid://78237156454492", Rarity = "Epic", -- (audit 2026-11-12, modular)
]==], [==[⇥⇥Accent = "#FFD166", Accent2 = "#8A5CFF", Value = 6000,
]==] },
	{ [==[⇥⇥Accent = "#2EF2FF", Accent2 = "#FF38D1", Value = 3000,
⇥⇥Icon = "rbxassetid://103735045190258", Rarity = "Uncommon", -- (audit 2026-11-12, modular)
]==], [==[⇥⇥Accent = "#2EF2FF", Accent2 = "#FF38D1", Value = 3000,
]==] },
	{ [==[⇥⇥Accent = "#C6FF3D", Accent2 = "#FF4FA3", Value = 1500,
⇥⇥Icon = "rbxassetid://103799298909626", Rarity = "Common", -- (audit 2026-11-12, modular)
]==], [==[⇥⇥Accent = "#C6FF3D", Accent2 = "#FF4FA3", Value = 1500,
]==] },
	{ [==[⇥Style: string, -- the opening animation: "Default" (Part-built placeholder crates) or "Koi" (the user's chest model)
⇥Icon: string, -- (audit 2026-11-12, modular / client_ui_meta#34) the crate's picture: the one copy (Inventory, crate opening)
⇥Rarity: Tier, -- (audit 2026-11-12, modular) the tier colour of the crate's card
]==], [==[⇥Style: string, -- the opening animation: "Default" (Part-built placeholder crates) or "Koi" (the user's chest model)
]==] },
	{ [==[function CrateConfig.refundOf(crateId: string): number
⇥local crate = byId[crateId]
⇥return if crate ~= nil then math.floor(crate.Value * CrateConfig.RefundFraction) else 0
end

-- (audit 2026-11-12, D5 / server_meta#6 / shared#6) The chance of every final outcome of one crate (see the header):
-- one row per skin, roll order, Percent = the tier's percent / that crate's skins in the tier. Unknown crate: {}.
function CrateConfig.finalOdds(crateId: string): { FinalOdd }
⇥local out: { FinalOdd } = {}
⇥for _, entry in CrateConfig.oddsOf(crateId) do
⇥⇥local skins = CrateConfig.skinsOf(crateId, entry.Tier)
⇥⇥for _, skin in skins do
⇥⇥⇥table.insert(out, {
⇥⇥⇥⇥SkinId = skin.SkinId,
⇥⇥⇥⇥ItemId = skin.ItemId,
⇥⇥⇥⇥Name = skin.Name,
⇥⇥⇥⇥Tier = entry.Tier,
⇥⇥⇥⇥Percent = entry.Percent / #skins,
⇥⇥⇥})
⇥⇥end
⇥end
⇥return out
end]==], [==[function CrateConfig.refundOf(crateId: string): number
⇥local crate = byId[crateId]
⇥return if crate ~= nil then math.floor(crate.Value * CrateConfig.RefundFraction) else 0
end]==] },
	{ [==[-- (audit 2026-11-12, D5) one final outcome of a crate and its chance (percent of 100)
export type FinalOdd = { SkinId: string, ItemId: string, Name: string, Tier: Tier, Percent: number }

export type Crate = {]==], [==[export type Crate = {]==] },
	{ [==[⇥  CrateConfig.refundOf(crateId) -> number               coins for a duplicate
⇥  CrateConfig.finalOdds(crateId) -> { FinalOdd }         (audit 2026-11-12, D5) every final outcome's chance: one row per
⇥                                                         skin { SkinId, ItemId, Name, Tier, Percent } in roll order
⇥                                                         (tiers Common first, then the crate's skin order); Percent =
⇥                                                         tier percent / that tier's skins in the crate (0..100,
⇥                                                         unrounded; the rows sum to 100). CrateService.CrateRoll draws
⇥                                                         from exactly these rows; a duplicate pays refundOf instead.]==], [==[⇥  CrateConfig.refundOf(crateId) -> number               coins for a duplicate]==] },
} },
}
]======]
part.Parent = holder
assert(loadstring(part.Value) ~= nil, "part does not compile")
return "stored part 7 of 17: " .. #(loadstring(part.Value) :: any)() .. " jobs"
