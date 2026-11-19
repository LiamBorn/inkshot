-- Gameplay Polishing (538:2173) live: pushes the edited scripts and creates the two new modules (sources from
-- localhost:8803, checksums.json). Every existing script must still be at its "before" checksum (or already at
-- "after"): otherwise nothing is written. Every source must compile.
local HttpService = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local RS = game.ReplicatedStorage
local SSS = game.ServerScriptService.Server.Services
local MH = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local T = game.ServerStorage.Tests
local SUMS = HttpService:JSONDecode(HttpService:GetAsync("http://localhost:8803/checksums.json", true))
local TARGETS: { [string]: Instance } = {
	Keys = RS.Shared.Types.Keys,
	SpecialConfig = RS.Shared.Config.SpecialConfig,
	ProgressionConfig = RS.Shared.Config.ProgressionConfig,
	["Types.Match"] = RS.Shared.Types.Match,
	Rewards = SSS.ProgressionService.Rewards,
	MatchMachine = SSS.MatchService.MatchMachine,
	SpecialService = SSS.SpecialService,
	Store = MH.Store,
	MatchHud = MH,
	CombatTextScreen = MH.Screens.CombatTextScreen,
	["HudScreens.spec"] = T.Hud["HudScreens.spec"],
	["Rewards.spec"] = T.Data["Rewards.spec"],
	["MatchMachine.spec"] = T.Match["MatchMachine.spec"],
	["SpecialLive.spec"] = T.Specials.Integration["SpecialLive.spec"],
}
local NEW: { [string]: Instance } = { KillRewards = RS.Shared.Modes, AbilityBar = MH.Screens }

local function checksum(text: string): number
	local h = 0
	for i = 1, #text do
		h = (h * 31 + string.byte(text, i)) % 4294967296
	end
	return h
end

local sources = {}
for name, entry in SUMS do
	if name == "KillRewards.spec" then
		continue -- created with multi_edit (execute_luau can't add scripts under ServerStorage.Tests)
	end
	local target = TARGETS[name]
	if target ~= nil then
		local current = checksum((target :: any).Source)
		if current ~= entry.before and current ~= entry.after then
			error(string.format("%s changed in Studio (%d, expected %d): nothing pushed", target:GetFullName(), current, entry.before))
		end
	else
		assert(NEW[name] ~= nil, "unknown " .. name)
		assert(NEW[name]:FindFirstChild(name) == nil, NEW[name]:GetFullName() .. "." .. name .. " exists already")
	end
	local source = HttpService:GetAsync("http://localhost:8803/" .. name .. ".lua", true)
	assert(checksum(source) == entry.after, name .. ": the served file is not the expected one")
	local ok, err = loadstring(source)
	assert(ok, name .. " does not compile: " .. tostring(err))
	sources[name] = source
end

local out = {}
for name, source in sources do
	local target = TARGETS[name]
	if target == nil then
		local module = Instance.new("ModuleScript")
		module.Name = name
		module.Parent = NEW[name]
		target = module
	end
	if checksum((target :: any).Source) ~= SUMS[name].after then
		SES:UpdateSourceAsync(target :: any, function()
			return source
		end)
	end
	table.insert(out, string.format("%s %d", target:GetFullName(), checksum((target :: any).Source)))
end
table.sort(out)
return table.concat(out, "\n")
