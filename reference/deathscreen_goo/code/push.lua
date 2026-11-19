-- Death screen goo (2026-10-07): pushes SplattedScreen and its spec from localhost:8806/code (checksums.json). Each
-- script must still be at its "before" checksum (or already at "after"): otherwise nothing is written. Both must compile.
local HttpService = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local BASE = "http://localhost:8806/code/"
local SUMS = HttpService:JSONDecode(HttpService:GetAsync(BASE .. "checksums.json", true))
local TARGETS: { [string]: Instance } = {
	SplattedScreen = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.SplattedScreen,
	["SplattedScreen.spec"] = game.ServerStorage.Tests.Hud["SplattedScreen.spec"],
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
