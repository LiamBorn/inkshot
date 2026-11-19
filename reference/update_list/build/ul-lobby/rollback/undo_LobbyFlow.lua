-- undo ul-lobby (Update List build, 2026-11-11) in LobbyFlow: run in Edit (execute_luau / command bar); prints the result
local function ck(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local inst = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController:FindFirstChild("LobbyFlow")
assert(inst, "missing")
local src = inst.Source
local H = {
	{ "or screen == \"Pass\" or screen == \"Party\" or screen == \"UpdateList\" then\n\t\t-- (2026-11-11, Update List build D22) the Update List too, like Party\n", "or screen == \"Pass\" or screen == \"Party\" then\n" },
	{ "\tParty = \"PartyScreen\",\n\t-- (2026-11-11, Update List build D1 / D22; reference/update_list/build/ul-lobby/CHANGES.md) the top bar's Update List\n\t-- (UpdateListController opens it: News, and the join's pop D14)\n\tUpdateList = \"UpdateListScreen\",\n", "\tParty = \"PartyScreen\",\n" },
	{ "| \"Pass\" | \"Party\" | \"UpdateList\"\n", "| \"Pass\" | \"Party\"\n" },
}
for i, hk in ipairs(H) do
	local a, b = string.find(src, hk[1], 1, true)
	assert(a, "undo hunk " .. i .. " not found (already undone, or edited since)")
	assert(not string.find(src, hk[1], b + 1, true), "undo hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. hk[2] .. string.sub(src, b + 1)
end
local fn, err = loadstring(src)
assert(fn, "compile: " .. tostring(err))
local before = inst.Source
game:GetService("ScriptEditorService"):UpdateSourceAsync(inst, function(cur)
	assert(cur == before, "changed meanwhile")
	return src
end)
local now = inst.Source
return "undone " .. inst:GetFullName() .. " " .. #now .. " " .. ck(now) .. " (before this session: 18461 / 1092999667)"
