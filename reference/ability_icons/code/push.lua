-- HUD polish (2026-10-07): pushes the edited scripts (sources from localhost:8805/code, checksums.json). Every script
-- must still be at its "before" checksum (or already at "after"): otherwise nothing is written. Every source must
-- compile.
local HttpService = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local MH = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local T = game.ServerStorage.Tests
local BASE = "http://localhost:8805/code/"
local SUMS = HttpService:JSONDecode(HttpService:GetAsync(BASE .. "checksums.json", true))
local TARGETS: { [string]: Instance } = {
	GameplayScreen = MH.Screens.GameplayScreen,
	MatchHud = MH,
	AbilityBar = MH.Screens.AbilityBar,
	["HudScreens.spec"] = T.Hud["HudScreens.spec"],
	["HudPolish.spec"] = T.Hud["HudPolish.spec"],
}

local function checksum(text: string): number
	local h = 0
	for i = 1, #text do
		h = (h * 31 + string.byte(text, i)) % 4294967296
	end
	return h
end

local sources = {}
for name, entry in SUMS do
	local target = TARGETS[name]
	assert(target ~= nil, "unknown " .. name)
	local current = checksum((target :: any).Source)
	if current ~= entry.before and current ~= entry.after then
		error(string.format("%s changed in Studio (%d, expected %d): nothing pushed", target:GetFullName(), current, entry.before))
	end
	local source = HttpService:GetAsync(BASE .. name .. ".lua", true)
	assert(checksum(source) == entry.after, name .. ": the served file is not the expected one")
	local ok, err = loadstring(source)
	assert(ok, name .. " does not compile: " .. tostring(err))
	sources[name] = source
end

local out = {}
for name, source in sources do
	local target = TARGETS[name]
	if checksum((target :: any).Source) ~= SUMS[name].after then
		SES:UpdateSourceAsync(target :: any, function()
			return source
		end)
	end
	table.insert(out, string.format("%s %d", target:GetFullName(), checksum((target :: any).Source)))
end
table.sort(out)
return table.concat(out, "\n")
