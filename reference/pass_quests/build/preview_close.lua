-- preview_close.lua (Pass session, 2026-10-19): removes preview_open.lua's StarterGui clone.
local gui = game:GetService("StarterGui"):FindFirstChild("PassPreview")
if gui ~= nil then
	gui:Destroy()
end
return "preview removed: " .. tostring(game:GetService("StarterGui"):FindFirstChild("PassPreview") == nil)
