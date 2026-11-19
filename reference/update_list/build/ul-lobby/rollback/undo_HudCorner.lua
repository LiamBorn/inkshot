-- undo ul-lobby (Update List build, 2026-11-11) in HudCorner: run in Edit (execute_luau / command bar); prints the result
local function ck(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local inst = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.LobbyScreen:FindFirstChild("HudCorner")
assert(inst, "missing")
local src = inst.Source
local H = {
	{ "\t\t\tresult = \"settings\"\n\t\telseif key == \"News\" and HudCorner.openRoute(actions, HudCorner.NewsRoute) then\n\t\t\t-- (2026-11-11, Update List D1 / D2) the Update List opens (its SPAWN wipe); without the route: Soon! below\n\t\t\tresult = \"route\"\n\t\telse\n", "\t\t\tresult = \"settings\"\n\t\telse\n" },
	{ "HudCorner.SoonShow = 1.35 -- s the pill reads \"Soon!\"\n-- (2026-11-11, Update List build D1 / D2 / D23; reference/update_list/build/ul-lobby/CHANGES.md) News opens the lobby's\n-- route \"UpdateList\" (LobbyFlow.ScreenNames; LobbyController opens it through UpdateListController, a Menu screen like\n-- Party, with the SPAWN wipe)\nHudCorner.NewsRoute = \"UpdateList\"\n\n-- A top bar button opening a lobby screen (HudPolished.openScreen's rule, stricter): the lobby's actions.Has(route)\n-- must say yes (for \"UpdateList\": its screen is bound, UpdateListController is there with Enabled on, and the log has an\n-- update: D23) and actions.Open(route) must not answer false (the controller wasn't ready). Anything else, an error\n-- included, is false: today's shake + \"Soon!\".\nfunction HudCorner.openRoute(actions: any, route: string): boolean\n\tif type(actions) ~= \"table\" or type(actions.Has) ~= \"function\" or type(actions.Open) ~= \"function\" then\n\t\treturn false\n\tend\n\tlocal okHas, has = pcall(actions.Has, route)\n\tif not okHas or has ~= true then\n\t\treturn false\n\tend\n\tlocal okOpen, opened = pcall(actions.Open, route)\n\treturn okOpen and opened ~= false\nend\n", "HudCorner.SoonShow = 1.35 -- s the pill reads \"Soon!\"\n" },
	{ "\tNews = \"Update List\", -- (2026-11-11, Update List D1) the key, the NewsBtn part and its icon stay News\n", "\tNews = \"News\",\n" },
	{ "Settings -> actions.Settings() (today's open wipe); News reads \"Update\n\t                  List\" and opens it (2026-11-11, D1 / D23: HudCorner.openRoute); the other three, and News without\n\t                  that route, aren't built: the button shakes and its pill reads \"Soon!\" for 1.35 s. X / pad B closes\n\t                  it; nothing", "Settings -> actions.Settings() (today's open wipe); the other four\n\t                  aren't built: the button shakes and its pill reads \"Soon!\" for 1.35 s. X / pad B closes it; nothing" },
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
return "undone " .. inst:GetFullName() .. " " .. #now .. " " .. ck(now) .. " (before this session: 94079 / 54016359)"
