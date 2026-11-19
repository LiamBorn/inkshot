-- preview_close.lua (lm-weapons): removes preview_open.lua's binder and StarterGui copy.
local p = _G.WeaponsMinPreview
if p then
	pcall(function() p.B:Destroy() end)
	_G.WeaponsMinPreview = nil
end
local gui = game.StarterGui:FindFirstChild("WeaponsMinPreview")
if gui then gui:Destroy() end
return "preview removed: " .. tostring(game.StarterGui:FindFirstChild("WeaponsMinPreview") == nil)
