local function cs(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local spec = game.ServerStorage.Tests.Hud:FindFirstChild("HudCues.spec")
local src = spec.Source
local before = cs(src)
local function swap(old, new)
	local a, b = string.find(src, old, 1, true)
	assert(a ~= nil, "no match: " .. string.sub(old, 1, 60))
	assert(string.find(src, old, b + 1, true) == nil, "not unique: " .. string.sub(old, 1, 60))
	src = string.sub(src, 1, a - 1) .. new .. string.sub(src, b + 1)
end
swap([==[			local TRYTHIS = { ["KeyBar.SettingsBtn.Keycap"] = true, ["KeyBar.BoardBtn.Keycap"] = true, ["KeyBar.GrenadeBtn.Keycap"] = true, ["KeyBar.LobbyBtn.Keycap"] = true }
]==], [==[			local TRYTHIS = { ["KeyBar.SettingsBtn.Keycap"] = true, ["KeyBar.BoardBtn.Keycap"] = true, ["KeyBar.GrenadeBtn.Keycap"] = true, ["KeyBar.LobbyBtn.Keycap"] = true }
			TRYTHIS["KeyBar.InspectBtn.Keycap"] = true -- (2026-11-10, weapon inspect) the row's Inspect pill: the Inspect cap's path now
]==])
assert(loadstring(src, "=spec") ~= nil, "the edited spec does not compile")
game:GetService("ScriptEditorService"):UpdateSourceAsync(spec, function() return src end)
return "Hud.HudCues.spec " .. before .. " -> " .. cs(spec.Source) .. " " .. #spec.Source .. " want 1799372597 32901"
