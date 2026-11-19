local function ck(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local inst = game.ServerStorage.Tests.Lobby:FindFirstChild("LobbyFlow.spec")
assert(inst, "missing")
local src = inst.Source
if #src == 25298 and ck(src) == 3536972346 then return "ALREADY AFTER" end
assert(#src == 23284 and ck(src) == 2223953146, "before mismatch: " .. #src .. " " .. ck(src))
local H = {
	{ "\t\t\t\tt.expect(InputRouting.allowed(\"Back\", { Screen = screen, SpawnEnabled = false, SettingsOpen = false, Busy = false })).toBe(true)\n\t\t\tend\n\t\tend)\n\tend)\n", "\t\t\t\tt.expect(InputRouting.allowed(\"Back\", { Screen = screen, SpawnEnabled = false, SettingsOpen = false, Busy = false })).toBe(true)\n\t\t\tend\n\t\tend)\n\n\t\t-- (2026-11-11, Update List build D1 / D22; reference/update_list/build/ul-lobby/CHANGES.md) the top bar's Update List\n\t\t-- (News; UpdateListController opens it) sits one level above the lobby like Party; its controller binds its own\n\t\t-- Backspace / B / Q / E / LB / RB while shown (CAS 3102, Party's pattern), so InputRouting stays as it is\n\t\tt.it(\"(2026-11-11) opens the Update List over the lobby like Party, never twice, and Back returns to the lobby\", function()\n\t\t\tt.expect(LobbyFlow.ScreenNames.UpdateList).toBe(\"UpdateListScreen\")\n\t\t\tlocal state = ready()\n\t\t\tt.expect(LobbyFlow.handle(state, { Kind = \"Open\", Screen = \"UpdateList\" })).toBe(true)\n\t\t\tt.expect(LobbyFlow.present(state).Screen).toBe(\"UpdateListScreen\")\n\t\t\tt.expect(LobbyFlow.present(state).ScreenId).toBe(\"UpdateList\")\n\t\t\tt.expect(state.Stack).toEqual({ \"Lobby\", \"UpdateList\" })\n\t\t\tt.expect(LobbyFlow.handle(state, { Kind = \"Open\", Screen = \"UpdateList\" })).toBe(false)\n\t\t\tt.expect(LobbyFlow.present(state).SpawnEnabled).toBe(false) -- SPAWN only from the lobby itself\n\t\t\t-- another menu from it replaces it (one level above the lobby), and it replaces Party\n\t\t\tt.expect(LobbyFlow.handle(state, { Kind = \"Open\", Screen = \"Party\" })).toBe(true)\n\t\t\tt.expect(state.Stack).toEqual({ \"Lobby\", \"Party\" })\n\t\t\tt.expect(LobbyFlow.handle(state, { Kind = \"Open\", Screen = \"UpdateList\" })).toBe(true)\n\t\t\tt.expect(state.Stack).toEqual({ \"Lobby\", \"UpdateList\" })\n\t\t\tLobbyFlow.handle(state, { Kind = \"Back\" })\n\t\t\tt.expect(LobbyFlow.present(state).Screen).toBe(\"LobbyScreen\")\n\t\t\tt.expect(LobbyFlow.present(state).SpawnEnabled).toBe(true)\n\t\t\t-- never while deploying, never in a round\n\t\t\tLobbyFlow.handle(state, { Kind = \"DeployPressed\" })\n\t\t\tt.expect(state.Deploy).toBe(\"Requesting\")\n\t\t\tt.expect(LobbyFlow.handle(state, { Kind = \"Open\", Screen = \"UpdateList\" })).toBe(false)\n\t\t\tlocal round = inRound()\n\t\t\tt.expect(LobbyFlow.handle(round, { Kind = \"Open\", Screen = \"UpdateList\" })).toBe(false)\n\t\t\tt.expect(LobbyFlow.present(round).Screen).toBeNil()\n\t\tend)\n\tend)\n" },
}
for i, hk in ipairs(H) do
	local a, b = string.find(src, hk[1], 1, true)
	assert(a, "hunk " .. i .. " not found")
	assert(not string.find(src, hk[1], b + 1, true), "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. hk[2] .. string.sub(src, b + 1)
end
assert(#src == 25298 and ck(src) == 3536972346, "after mismatch: " .. #src .. " " .. ck(src))
local fn, err = loadstring(src)
assert(fn, "compile: " .. tostring(err))
game:GetService("ScriptEditorService"):UpdateSourceAsync(inst, function(cur)
	assert(#cur == 23284 and ck(cur) == 2223953146, "changed meanwhile")
	return src
end)
local now = inst.Source
return "pushed " .. inst:GetFullName() .. " " .. #now .. " " .. ck(now)
