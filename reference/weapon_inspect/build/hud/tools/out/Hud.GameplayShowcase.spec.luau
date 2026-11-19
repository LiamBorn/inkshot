local function cs(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local spec = game.ServerStorage.Tests.Hud:FindFirstChild("GameplayShowcase.spec")
local src = spec.Source
local before = cs(src)
local function swap(old, new)
	local a, b = string.find(src, old, 1, true)
	assert(a ~= nil, "no match: " .. string.sub(old, 1, 60))
	assert(string.find(src, old, b + 1, true) == nil, "not unique: " .. string.sub(old, 1, 60))
	src = string.sub(src, 1, a - 1) .. new .. string.sub(src, b + 1)
end
swap([==[			for _, name in { "SettingsBtn", "BoardBtn", "GrenadeBtn", "LobbyBtn" } do
				local splat = find(S, "KeyBar." .. name .. ".Splat")
]==], [==[			for _, name in { "SettingsBtn", "BoardBtn", "GrenadeBtn", "LobbyBtn", "InspectBtn" } do -- (2026-11-10) + the Inspect pill
				local splat = find(S, "KeyBar." .. name .. ".Splat")
]==])
assert(loadstring(src, "=spec") ~= nil, "the edited spec does not compile")
game:GetService("ScriptEditorService"):UpdateSourceAsync(spec, function() return src end)
return "Hud.GameplayShowcase.spec " .. before .. " -> " .. cs(spec.Source) .. " " .. #spec.Source .. " want 2497416874 30340"
