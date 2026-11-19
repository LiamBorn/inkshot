-- rollback.lua (2026-11-06, keycaps_spec_fix): reverses push.lua to Tests.InputCamera["KeyBindsRuntime.spec"]
local BEFORE_LEN, BEFORE_SUM = 12175, 4219645385
local AFTER_LEN, AFTER_SUM = 11718, 1017624024
local EDITS = {
	{ [==[			t.expect(liveKeys[Enum.KeyCode.T]).toEqual({ "SubWeapon" })
			t.expect(liveKeys[Enum.KeyCode.G]).toBeNil()
			t.expect(liveKeys[Enum.KeyCode.ButtonB]).toEqual({ "SubWeapon" }) -- pads keep their buttons
			t.expect(liveKeys[Enum.UserInputType.MouseButton3]).toEqual({ "Scoreboard" })
			t.expect(manualKeys[Enum.KeyCode.G]).toEqual({ "SubWeapon" })
			manual:RebindKeys()
			t.expect(manualKeys[Enum.KeyCode.G]).toBeNil()
]==], [==[			t.expect(liveKeys[Enum.KeyCode.T]).toEqual({ "Reload" })
			t.expect(liveKeys[Enum.KeyCode.R]).toBeNil()
			t.expect(liveKeys[Enum.UserInputType.MouseButton3]).toEqual({ "Scoreboard" })
			t.expect(manualKeys[Enum.KeyCode.R]).toEqual({ "Reload" })
			manual:RebindKeys()
			t.expect(manualKeys[Enum.KeyCode.R]).toBeNil()
]==] },
	{ [==[			t.expect(manualKeys[Enum.KeyCode.G]).toEqual({ "SubWeapon" })
			t.expect(liveKeys[Enum.KeyCode.Tab]).toEqual({ "Scoreboard" })
			rebind({ SubWeapon = { "T" }, Leaderboard = { "MouseButton3" }, Lobby = { "J" } })
			t.expect(HudKeycaps.keysFor("SubWeapon")).toEqual({ Enum.KeyCode.T, Enum.KeyCode.ButtonB })
]==], [==[			t.expect(manualKeys[Enum.KeyCode.R]).toEqual({ "Reload" })
			t.expect(liveKeys[Enum.KeyCode.Tab]).toEqual({ "Scoreboard" })
			rebind({ Reload = { "T" }, Leaderboard = { "MouseButton3" }, Lobby = { "J" } })
			t.expect(HudKeycaps.keysFor("Reload")).toEqual({ Enum.KeyCode.T, Enum.KeyCode.ButtonX })
]==] },
	{ [==[			-- (2026-11-06) an action InputConfig binds (G, pad B) whose cap the live HUD has: KeyBar.GrenadeBtn.Keycap
			t.expect(HudKeycaps.keysFor("SubWeapon")).toEqual({ Enum.KeyCode.G, Enum.KeyCode.ButtonB })
]==], [==[			t.expect(HudKeycaps.keysFor("Reload")).toEqual({ Enum.KeyCode.R, Enum.KeyCode.ButtonX })
]==] },
	{ [==[-- Glyphs, MatchHud.KeyHints (Scoreboard / Board / Lobby too) and HudKeycaps. Every test puts the shipped keys back.
-- (2026-11-06, reference/keycaps_spec_fix) The HudKeycaps case follows the Grenade cap (SubWeapon): the HUD's only Reload
-- cap (GameplayNew's KeyBar.ReloadBtn) went with that template in the 2026-10-28 old-HUD cleanup (stage 1).
]==], [==[-- Glyphs, MatchHud.KeyHints (Scoreboard / Board / Lobby too) and HudKeycaps. Every test puts the shipped keys back.
]==] },
}
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local spec = game.ServerStorage.Tests.InputCamera:FindFirstChild("KeyBindsRuntime.spec")
assert(spec, "spec missing")
local src = spec.Source
if #src == AFTER_LEN and sum(src) == AFTER_SUM then
	return "already rolled back: " .. AFTER_LEN .. " / " .. AFTER_SUM
end
assert(#src == BEFORE_LEN and sum(src) == BEFORE_SUM, "live spec changed: " .. #src .. " / " .. sum(src))
for i, e in EDITS do
	local a = string.find(src, e[1], 1, true)
	assert(a, "edit " .. i .. ": old string not found")
	assert(string.find(src, e[1], a + 1, true) == nil, "edit " .. i .. ": old string found twice")
	src = string.sub(src, 1, a - 1) .. e[2] .. string.sub(src, a + #e[1])
end
assert(#src == AFTER_LEN and sum(src) == AFTER_SUM, "built text mismatch: " .. #src .. " / " .. sum(src))
game:GetService("ScriptEditorService"):UpdateSourceAsync(spec, function()
	return src
end)
local now = spec.Source
return "rolled back: " .. #now .. " / " .. sum(now) .. (if sum(now) == AFTER_SUM then " OK" else " MISMATCH")
