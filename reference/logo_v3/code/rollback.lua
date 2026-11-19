-- 2026-11-06 logo change ROLLBACK (reference/logo_v3): puts the old INKSHOT logo back exactly as it was, from the
-- Logo frames swap.lua backed up in ServerStorage.LogoBackup_2026_11_06. Run in Edit (execute_luau).
local RF = game:GetService("ReplicatedFirst")
local SS = game:GetService("ServerStorage")
local RS = game:GetService("ReplicatedStorage")
local backup = SS:FindFirstChild("LogoBackup_2026_11_06")
assert(backup ~= nil, "no backup folder")
local function restore(saved, liveParent)
	local live = liveParent:FindFirstChild("Logo")
	local copy = saved:Clone()
	copy.Name = "Logo"
	if live ~= nil then
		live:Destroy()
	end
	copy.Parent = liveParent
end
restore(backup.LoadingGui_Logo, RF.LoadingGui.Fader.Board)
restore(backup.LoadingGuiV2_Logo, RF.LoadingGuiV2.Fader.Board)
restore(backup.Showroom_BackWall_Logo, RS.Showroom.Room.BackWall)
return "rolled back"
