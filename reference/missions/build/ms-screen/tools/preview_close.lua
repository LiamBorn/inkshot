-- Removes the Missions preview made by preview_open.lua (binder + the non-Archivable StarterGui clone).
if _G.MissionsPreview ~= nil then
	pcall(function()
		_G.MissionsPreview:Destroy()
	end)
	_G.MissionsPreview = nil
end
local gui = game.StarterGui:FindFirstChild("MissionsPreview")
if gui ~= nil then
	gui:Destroy()
end
return "preview removed: " .. tostring(game.StarterGui:FindFirstChild("MissionsPreview") == nil)
