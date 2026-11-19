local function cs(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local spec = game.ServerStorage.Tests.Hud:FindFirstChild("HudScreens.spec")
local src = spec.Source
local before = cs(src)
local function swap(old, new)
	local a, b = string.find(src, old, 1, true)
	assert(a ~= nil, "no match: " .. string.sub(old, 1, 60))
	assert(string.find(src, old, b + 1, true) == nil, "not unique: " .. string.sub(old, 1, 60))
	src = string.sub(src, 1, a - 1) .. new .. string.sub(src, b + 1)
end
swap([==[				Inspect = rectOf(hud, "Controls.InspectKey"), -- (2026-10-10, gun inspect) the row under Settings
]==], [==[				Inspect = rectOf(hud, "KeyBar.InspectBtn"), -- (2026-11-10, weapon inspect) the key row's Inspect pill (it was Controls.InspectKey)
]==])
assert(loadstring(src, "=spec") ~= nil, "the edited spec does not compile")
game:GetService("ScriptEditorService"):UpdateSourceAsync(spec, function() return src end)
return "Hud.HudScreens.spec " .. before .. " -> " .. cs(spec.Source) .. " " .. #spec.Source
