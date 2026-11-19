local function cs(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local spec = game.ServerStorage.Tests.MatchEnd:FindFirstChild("MatchServerLobbyKey.spec")
local src = spec.Source
local before = cs(src)
local function swap(old, new)
	local a, b = string.find(src, old, 1, true)
	assert(a ~= nil, "no match: " .. string.sub(old, 1, 60))
	assert(string.find(src, old, b + 1, true) == nil, "not unique: " .. string.sub(old, 1, 60))
	src = string.sub(src, 1, a - 1) .. new .. string.sub(src, b + 1)
end
swap([==[	    the live match's rules are unchanged (QuitModel: Results is not quittable, Playing is)
]]
]==], [==[	    the live match's rules are unchanged (QuitModel: Results is not quittable, Playing is)
	(2026-11-10, weapon inspect D2; reference/weapon_inspect/build/hud/CHANGES.md) L goes through MatchHud:PressLobbyKey:
	on any row but the Inspect pill's it presses exactly as before (the death screen's LOBBY, else PressLobby); beside the
	Inspect pill it no longer leaves a running match and only asks leaveAfterMatch (Hud/InspectPill has the presses).
]]
]==])
swap([==[			t.expect(string.find(hud, "if self._sourceKind == \"Live\" and not self:PressDeathLobby() then\n\t\t\t\tself:PressLobby()", 1, true)).never.toBeNil()
]==], [==[			-- (2026-11-10, weapon inspect D2) L goes through :PressLobbyKey: any row but the Inspect pill's presses exactly as
			-- before (the death screen's LOBBY first, else :PressLobby); beside the Inspect pill only the leave after the match
			t.expect(string.find(hud, "if self._sourceKind == \"Live\" then\n\t\t\t\tself:PressLobbyKey()", 1, true)).never.toBeNil()
			t.expect(string.find(hud, "function MatchHud.PressLobbyKey(self: MatchHud): boolean\n\tif self:LastPill() ~= \"Inspect\" then\n\t\tif not self:PressDeathLobby() then\n\t\t\treturn self:PressLobby()\n\t\tend\n\t\treturn true\n\tend\n\tif self:PressDeathLobby() then\n\t\treturn true\n\tend\n\tif MatchHud.leaveAfterMatch(self._sourceKind, self._options.LeaveAfterMatch) then\n\t\tremember(self, \"lobby:afterMatch\")\n\t\treturn true\n\tend\n\treturn false\nend", 1, true)).never.toBeNil()
]==])
assert(loadstring(src, "=spec") ~= nil, "the edited spec does not compile")
game:GetService("ScriptEditorService"):UpdateSourceAsync(spec, function() return src end)
return "MatchEnd.MatchServerLobbyKey.spec " .. before .. " -> " .. cs(spec.Source) .. " " .. #spec.Source .. " want 2593810245 10028"
