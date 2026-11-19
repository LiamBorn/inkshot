--!nocheck
-- Rollback for reference/live_fix_cleanups (2026-10-12). Run in Studio (Edit) with execute_luau or the
-- command bar while this folder is served on http://127.0.0.1:<PORT>/ (python3 -m http.server <PORT>
-- from reference/live_fix_cleanups). Each script is only restored while it still has the "after"
-- checksum, so a later edit is never overwritten (it is reported instead).
local PORT = 8917
local BASE = "http://127.0.0.1:" .. PORT .. "/before/"

local Http = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local function ck(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end

local C = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local Menus = C.UIController.Menus
local scripts = {
	-- file, instance, after checksum, before checksum
	{ "AudioController.lua", C.AudioController, 4268237880, 2850876859 },
	{ "Menus.lua", Menus, 61899855, 3393581508 },
	{ "Menus.Screens.Profile.lua", Menus.Screens.Profile, 2815204930, 2559263721 },
	{ "Menus.Model.ProfileModel.lua", Menus.Model.ProfileModel, 2014978341, 1131514127 },
	{ "Tests.Menus.RecentMatchesView.spec.lua", game.ServerStorage.Tests.Menus["RecentMatchesView.spec"], 528911765, 3505428648 },
}

local out = {}
for _, item in scripts do
	local file, inst, afterCk, beforeCk = item[1], item[2], item[3], item[4]
	local now = ck(inst.Source)
	if now ~= afterCk then
		table.insert(out, file .. ": SKIPPED, checksum " .. now .. " is not the fix's " .. afterCk)
	else
		local src = Http:GetAsync(BASE .. file, true)
		assert(ck(src) == beforeCk, file .. ": downloaded copy has the wrong checksum")
		SES:UpdateSourceAsync(inst, function(old)
			assert(ck(old) == afterCk, "changed under us")
			return src
		end)
		table.insert(out, file .. ": restored " .. ck(inst.Source))
	end
end

-- The new spec.
local spec = game.ServerStorage.Tests.AudioFX:FindFirstChild("SamplePreload.spec")
if spec then
	spec:Destroy()
	table.insert(out, "SamplePreload.spec: removed")
end

-- The VFX pack back to Workspace (same pivot: reparenting doesn't move it).
local folder = game.ServerStorage:FindFirstChild("WorkspaceVfxPack_Moved_2026-10-12")
if folder and folder:FindFirstChild("Model") then
	local model = folder.Model
	model.Parent = workspace
	model:PivotTo(folder:GetAttribute("OldPivot"))
	folder:Destroy()
	table.insert(out, "Workspace.Model: back (" .. #model:GetDescendants() .. " descendants)")
end
return table.concat(out, "\n")
