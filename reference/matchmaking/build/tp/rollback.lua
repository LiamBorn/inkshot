-- mm-tp rollback (2026-10-20): puts the teleport session's scripts back as they were before the matchmaking build and
-- removes what it added. Run in Edit mode (paste inline) with this folder served: from reference/matchmaking/build/tp,
--   python3 ~/.claude/skills/roblox-ui-go-live/scripts/serve.py <port> .
-- and set PORT below. Each script is restored only while it still holds this build's code (its checksum below);
-- anything changed since is reported, not touched. Lighter switches first (no code change): the MatchTripController
-- module attribute Enabled = false, the EquipController attribute Prematch = false, or deleting the template parts
-- (TeleportScreen then answers nil / false and MatchmakingController keeps Roblox's default teleport screen).
local PORT = 8963
local DRY = true -- set false to write
local Http = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local C = game.StarterPlayer.StarterPlayerScripts.Client
local RF = game:GetService("ReplicatedFirst")
local T = game.ServerStorage.Tests
local RESTORE = {
	{ Inst = RF.LoadingScreen, File = "before/LoadingScreen.lua", Now = 300674042, Was = 4595204 },
	{ Inst = RF.LoadingScreen:FindFirstChild("V2"), File = "before/LoadingScreenV2.lua", Now = 1810968039, Was = 3123250078 },
	{ Inst = RF.LoadingBoot, File = "before/LoadingBoot.lua", Now = 4085122341, Was = 3090781581 },
	{ Inst = C.Controllers.LoadingController, File = "before/LoadingController.lua", Now = 2512398985, Was = 1298382510 },
	{ Inst = C.Controllers.EquipController, File = "before/EquipController.lua", Now = 1326630994, Was = 3698175285 },
}
local REMOVE = {
	{ Inst = C.UI:FindFirstChild("TeleportScreen"), Now = 3543787660 },
	{ Inst = C.Controllers:FindFirstChild("MatchTripController"), Now = 1539397120 },
	{ Inst = T.Loading:FindFirstChild("LoadingArrival.spec"), Now = 4228738973 },
	{ Inst = T.Loading:FindFirstChild("TeleportScreen.spec"), Now = 1965308286 },
	{ Inst = T.Equip:FindFirstChild("EquipPrematch.spec"), Now = 2334550175 },
}
local out = {}
for _, r in RESTORE do
	if r.Inst == nil then
		table.insert(out, r.File .. ": the script is gone, skipped")
		continue
	end
	local live = sum(r.Inst.Source)
	if live == r.Was then
		table.insert(out, r.File .. ": already restored")
	elseif live ~= r.Now then
		table.insert(out, r.File .. ": changed since this build (" .. live .. "), NOT restored")
	else
		local src = Http:GetAsync(string.format("http://127.0.0.1:%d/%s?x=%f", PORT, r.File, os.clock()))
		assert(sum(src) == r.Was, r.File .. " fetched " .. sum(src))
		if not DRY then
			SES:UpdateSourceAsync(r.Inst, function() return src end)
		end
		table.insert(out, r.File .. (if DRY then ": would restore" else ": restored"))
	end
end
for _, r in REMOVE do
	if r.Inst == nil then
		continue
	end
	if sum(r.Inst.Source) ~= r.Now then
		table.insert(out, r.Inst:GetFullName() .. ": changed since this build, NOT removed")
	else
		if not DRY then
			r.Inst:Destroy()
		end
		table.insert(out, r.Inst:GetFullName() .. (if DRY then ": would remove" else ": removed"))
	end
end
local gui = RF:FindFirstChild("LoadingGuiV2")
if gui ~= nil then
	for _, path in { { "Fader", "Tint" }, { "Fader", "Board", "Dots" }, { "Fader", "Board", "Loading", "Segments" } } do
		local node: Instance? = gui
		for _, name in path do
			node = if node ~= nil then node:FindFirstChild(name) else nil
		end
		if node ~= nil then
			if not DRY then
				node:Destroy()
			end
			table.insert(out, "LoadingGuiV2." .. table.concat(path, ".") .. (if DRY then ": would remove" else ": removed"))
		end
	end
	if not DRY then
		gui:SetAttribute("TeleportParts", nil)
	end
end
return table.concat(out, "\n")
