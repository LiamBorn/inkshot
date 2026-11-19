-- rebuild.lua (lm-weapons): rebuilds the draft on the current MinimalKit: the old draft becomes WeaponsScreen_old,
-- template_min.lua builds a fresh WeaponsScreen, and the old one is destroyed only when the new one exists.
local Http = game:GetService("HttpService")
local lm = game.StarterGui.UI.Drafts.LobbyMinimal
local old = lm:FindFirstChild("WeaponsScreen")
if lm:FindFirstChild("WeaponsScreen_old") then
	return "refused: WeaponsScreen_old exists"
end
if old then
	old.Name = "WeaponsScreen_old"
end
local result = loadstring(Http:GetAsync("http://127.0.0.1:8903/template_min.lua?t=" .. os.clock(), true))()
local fresh = lm:FindFirstChild("WeaponsScreen")
if fresh and fresh:FindFirstChild("Minimal") then
	if old then
		old:Destroy()
	end
	return "rebuilt: " .. tostring(result)
end
if old then
	old.Name = "WeaponsScreen"
end
return "rebuild failed, old draft kept: " .. tostring(result)
