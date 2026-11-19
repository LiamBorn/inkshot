-- own-textures playtest: Client. MODE = "on": the GAME's own effects (Workspace.InkwaveProjectiles, every ShotVfx
-- emitter there and any made later) draw the game's own images, as the switch ON would; "off" puts the old ones
-- back. Session only; nothing else changes. Fill the ids.
local MODE = "on"
local NEW_IDS = {
	["rbxassetid://125371106485273"] = "rbxassetid://95788227612519",
	["rbxassetid://13332328212"] = "rbxassetid://137879478941844",
	["rbxassetid://8271975883"] = "rbxassetid://105343743930105",
}
local back = {}
for old, new in NEW_IDS do back[new] = old end
local map = if MODE == "on" then NEW_IDS else back
local folder = workspace:FindFirstChild("InkwaveProjectiles")
if _G.OwnTexLive then
	for _, c in _G.OwnTexLive do c:Disconnect() end
	_G.OwnTexLive = nil
end
local conns = {}
local swapped = 0
local function fix(d)
	if d:IsA("ParticleEmitter") then
		local m = map[d.Texture]
		if m then d.Texture = m swapped += 1 end
	end
end
if folder then
	for _, d in folder:GetDescendants() do fix(d) end
	if MODE == "on" then
		table.insert(conns, folder.DescendantAdded:Connect(fix))
		_G.OwnTexLive = conns
	end
end
return string.format("live swap %s: folder %s, %d emitters swapped", MODE, tostring(folder ~= nil), swapped)
