-- Rollback of the Try-out session's build (2026-10-15). Run in Studio Edit mode with execute_luau WHILE
-- `python3 reference/loadout_inkshot/build/tryout/tools/bridge.py` serves this folder on 127.0.0.1:8867.
-- Each script goes back to its before/ copy only if it is still exactly what this session pushed (checksum);
-- LobbyController is restored by reversing its three hunks, so anything others added elsewhere in it survives.
local Http = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local function ck(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function get(p) return Http:GetAsync("http://127.0.0.1:8867/get/" .. p, true) end
local LC = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController
local out = {}

for _, job in {
	{ LC.Showroom, "before/Showroom.lua", 3105417433, 415164141 },
	{ LC.Screens.GunPreviewScreen, "before/GunPreviewScreen.lua", 2338744158, 2600910169 },
} do
	local script, path, pushed, original = job[1], job[2], job[3], job[4]
	if ck(script.Source) ~= pushed then
		table.insert(out, script.Name .. ": changed since the push (" .. ck(script.Source) .. "), left alone")
		continue
	end
	local src = get(path)
	assert(ck(src) == original, path .. " checksum")
	SES:UpdateSourceAsync(script, function() return src end)
	table.insert(out, script.Name .. " restored " .. ck(script.Source))
end

local function swapOnce(src, old, new)
	local a, b = string.find(src, old, 1, true)
	assert(a ~= nil and string.find(src, old, b + 1, true) == nil, "hunk not found exactly once")
	return string.sub(src, 1, a - 1) .. new .. string.sub(src, b + 1)
end
local reversed = {
	{ get("hunks/hunk1_new.lua"), get("hunks/hunk1_old.lua") },
	{ get("hunks/hunk2_new.lua"), get("hunks/hunk2_old.lua") },
	{ get("hunks/hunk3_new.lua"), get("hunks/hunk3_old.lua") },
}
local ok, problem = pcall(function()
	SES:UpdateSourceAsync(LC, function(old)
		local src = old
		for _, h in reversed do
			src = swapOnce(src, h[1], h[2])
		end
		return src
	end)
end)
table.insert(out, "LobbyController " .. (if ok then "hunks reversed " .. ck(LC.Source) else "NOT restored: " .. tostring(problem)))

local spec = game.ServerStorage.Tests.Lobby:FindFirstChild("ShowroomTryOut.spec")
if spec ~= nil then
	spec:Destroy()
	table.insert(out, "ShowroomTryOut.spec removed")
end
return table.concat(out, "\n")
