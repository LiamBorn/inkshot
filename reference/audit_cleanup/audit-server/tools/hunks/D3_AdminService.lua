-- path: ServerScriptService.Server.Services.AdminService
-- D3 (server_meta#8, #9): no round-changing command during a ranked match; every power, freeze and fly ends when a
-- ranked match starts; the non-admins' (and frozen players') end when the last admin leaves.
return {
	{ [==[local PROTECTED_COMMANDS: { [string]: boolean } = { kick = true, ban = true }
]==], [==[local PROTECTED_COMMANDS: { [string]: boolean } = { kick = true, ban = true }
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
]==] },
	{ [==[⇥⇥return nil
⇥end, -90)
⇥runtime.Hooks:Register("AfterRun", function(ctx: any): string?]==], [==[⇥⇥return nil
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
⇥runtime.Hooks:Register("AfterRun", function(ctx: any): string?]==] },
	{ [==[function AdminService:Start()
⇥local runtime = liveRuntime()
⇥runtime.GetActions() -- load AdminService.Actions now (its listeners), if it exists
⇥startPowers()]==], [==[-- (audit 2026-11-12, D3 / server_meta#8 #9) Turns powers off and ends freezes / flights: every one when a ranked match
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
⇥end))]==] },
}
