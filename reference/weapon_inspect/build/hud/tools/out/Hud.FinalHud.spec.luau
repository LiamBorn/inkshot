local function cs(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local spec = game.ServerStorage.Tests.Hud:FindFirstChild("FinalHud.spec")
local src = spec.Source
local before = cs(src)
local function swap(old, new)
	local a, b = string.find(src, old, 1, true)
	assert(a ~= nil, "no match: " .. string.sub(old, 1, 60))
	assert(string.find(src, old, b + 1, true) == nil, "not unique: " .. string.sub(old, 1, 60))
	src = string.sub(src, 1, a - 1) .. new .. string.sub(src, b + 1)
end
swap([==[	"Abilities.AbilityZ", "KeyBar.SettingsBtn.Keycap", "KeyBar.BoardBtn.Keycap", "KeyBar.GrenadeBtn.Keycap", "KeyBar.LobbyBtn.Keycap",
]==], [==[	"Abilities.AbilityZ", "KeyBar.SettingsBtn.Keycap", "KeyBar.BoardBtn.Keycap", "KeyBar.GrenadeBtn.Keycap", "KeyBar.LobbyBtn.Keycap",
	"KeyBar.InspectBtn.Keycap", -- (2026-11-10, weapon inspect) the row's last pill; LobbyBtn stays for LastPill = "Lobby"
]==])
swap([==[			for _, name in { "SettingsBtn", "BoardBtn", "GrenadeBtn", "LobbyBtn" } do
				Ui.Fx.Activate(Ui.find(r.Root, "KeyBar." .. name) :: GuiButton)
			end
			task.wait()
			t.expect(table.concat(r.Calls, " ")).toBe("Settings Board Grenade Lobby")
]==], [==[			-- (2026-11-10, weapon inspect) the row's last pill is V Inspect (KeyBar LastPill = "Inspect"); the hidden Lobby pill
			-- is not bound, so its click does nothing (Hud/InspectPill has the "Lobby" row)
			t.expect(tr.LastPill).toBe("Inspect")
			for _, name in { "SettingsBtn", "BoardBtn", "GrenadeBtn", "InspectBtn", "LobbyBtn" } do
				Ui.Fx.Activate(Ui.find(r.Root, "KeyBar." .. name) :: GuiButton)
			end
			task.wait()
			t.expect(table.concat(r.Calls, " ")).toBe("Settings Board Grenade Inspect")
]==])
assert(loadstring(src, "=spec") ~= nil, "the edited spec does not compile")
game:GetService("ScriptEditorService"):UpdateSourceAsync(spec, function() return src end)
return "Hud.FinalHud.spec " .. before .. " -> " .. cs(spec.Source) .. " " .. #spec.Source .. " want 2473840241 29467"
