-- path: ServerScriptService.Server.Services.AdminService
-- D3 (server_meta#11): refused attempts are audited too, and the audit is written to the profile store in batches
-- (every minute) and at shutdown (Stop), through DataService:AppendAdminAudit. Applied after D3_AdminService.lua.
return {
	{ [==[⇥⇥if not ran then
⇥⇥⇥logger:Info("refused %s from %s: %s", commandName, nameOf(player), result.Text)
⇥⇥end
]==], [==[⇥⇥if not ran then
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
]==] },
	{ [==[local live: any = nil
local connections: { RBXScriptConnection } = {}
]==], [==[local live: any = nil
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
]==] },
	{ [==[⇥table.insert(connections, Players.PlayerAdded:Connect(function(player: Player)
⇥⇥runtime:MarkPlayer(player)
⇥end))
]==], [==[⇥table.insert(connections, Players.PlayerAdded:Connect(function(player: Player)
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
]==] },
	{ [==[function AdminService:Stop()
⇥for _, connection in connections do
⇥⇥connection:Disconnect()
⇥end
⇥table.clear(connections)
end
]==], [==[function AdminService:Stop()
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
]==] },
}
