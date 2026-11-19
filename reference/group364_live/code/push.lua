-- Group 364 live: pushes the six edited scripts (served from localhost:8800) into Studio, each only if its
-- current Source is still the one the edit was made against (checksum (h*31+byte) mod 2^32).
local HttpService = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local LC = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController
local T = game.ServerStorage.Tests.Lobby
local JOBS = {
	{ LC.Screens.WeaponShopScreen, "WeaponShopScreen.lua", 3870776429, 1509289126 },
	{ LC.ShopModel, "ShopModel.lua", 2088198578, 2973656652 },
	{ LC, "LobbyController.lua", 1473944239, 2280050180 },
	{ T["LobbyScreens.spec"], "LobbyScreens.spec.lua", 3111405070, 267507484 },
	{ T["LobbyLayout.spec"], "LobbyLayout.spec.lua", 1732205967, 1678073607 },
	{ T["ShopModel.spec"], "ShopModel.spec.lua", 2212699721, 1206135939 },
}
local function checksum(text: string): number
	local h = 0
	for i = 1, #text do
		h = (h * 31 + string.byte(text, i)) % 4294967296
	end
	return h
end
-- fetch and check everything first: nothing is written unless every script is as expected
local sources = {}
for _, job in JOBS do
	local script, file, before, after = job[1], job[2], job[3], job[4]
	local current = checksum(script.Source)
	if current ~= before and current ~= after then
		error(string.format("%s changed in Studio (checksum %d, expected %d): not pushing anything", script:GetFullName(), current, before))
	end
	local source = HttpService:GetAsync("http://localhost:8800/" .. file, true)
	assert(checksum(source) == after, file .. ": the served file is not the expected one")
	local ok, err = loadstring(source)
	assert(ok, file .. " does not compile: " .. tostring(err))
	sources[script] = source
end
local out = {}
for _, job in JOBS do
	local script, after = job[1], job[4]
	if checksum(script.Source) ~= after then
		local source = sources[script]
		SES:UpdateSourceAsync(script, function()
			return source
		end)
	end
	table.insert(out, string.format("%s %d", script:GetFullName(), checksum(script.Source)))
end
return table.concat(out, "\n")
