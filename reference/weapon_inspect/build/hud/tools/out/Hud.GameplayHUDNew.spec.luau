local function cs(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local spec = game.ServerStorage.Tests.Hud:FindFirstChild("GameplayHUDNew.spec")
local src = spec.Source
local before = cs(src)
local function swap(old, new)
	local a, b = string.find(src, old, 1, true)
	assert(a ~= nil, "no match: " .. string.sub(old, 1, 60))
	assert(string.find(src, old, b + 1, true) == nil, "not unique: " .. string.sub(old, 1, 60))
	src = string.sub(src, 1, a - 1) .. new .. string.sub(src, b + 1)
end
swap([==[			gui:SetAttribute("Design", "Trythis")
			local root = gui:FindFirstChild("Screen") :: Instance
			-- the Trythis top bar's parts and its badges (a Frame per missing name)
]==], [==[			gui:SetAttribute("Design", "Trythis")
			local root = gui:FindFirstChild("Screen") :: Instance
			-- (2026-11-10, weapon inspect) a Trythis-era template has no Inspect pill and no LastPill switch: its row ends in
			-- L Lobby, shown (a template without the Inspect pill keeps today's row)
			local oldBar = root:FindFirstChild("KeyBar") :: Instance
			oldBar:SetAttribute("LastPill", nil)
			if oldBar:FindFirstChild("InspectBtn") ~= nil then
				(oldBar :: any).InspectBtn:Destroy()
			end
			if oldBar:FindFirstChild("LobbyBtn") ~= nil then
				(oldBar :: any).LobbyBtn.Visible = true
			end
			-- the Trythis top bar's parts and its badges (a Frame per missing name)
]==])
assert(loadstring(src, "=spec") ~= nil, "the edited spec does not compile")
game:GetService("ScriptEditorService"):UpdateSourceAsync(spec, function() return src end)
return "Hud.GameplayHUDNew.spec " .. before .. " -> " .. cs(spec.Source) .. " " .. #spec.Source .. " want 849927472 35486"
