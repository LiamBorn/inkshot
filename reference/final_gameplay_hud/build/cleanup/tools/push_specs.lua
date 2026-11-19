-- HUD cleanup (2026-10-28): push the patched specs (build/cleanup/specs/after, tools/serve.py :8897) and delete
-- ServerStorage.Tests.Hud.HudRedesignTop.spec + ServerStorage.DevTools.HudV1Template. Every script is checked against
-- its pre-cleanup length + (h*31+byte) % 2^32 first (any mismatch aborts before anything is written); the two deleted
-- scripts' Source goes to backup/scripts/predelete right before their Destroy. Generated from specs/before + after.
local Http = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(dotted)
	local segs = string.split(dotted, ".")
	local names = {}
	local last = #segs
	if segs[last] == "spec" then
		for i = 2, last - 2 do table.insert(names, segs[i]) end
		table.insert(names, segs[last - 1] .. ".spec")
	else
		for i = 2, last do table.insert(names, segs[i]) end
	end
	local node = game:GetService(segs[1])
	for _, n in names do node = node and node:FindFirstChild(n) end
	return node
end
local PUSH = {
	{ "ServerStorage.Tests.CrossPlatform.TouchLayout.spec", 56118, 2249742761, 55173, 3507539614 },
	{ "ServerStorage.Tests.Hud.CrosshairNew.spec", 42647, 358391063, 42009, 121796793 },
	{ "ServerStorage.Tests.Hud.CrosshairRig.spec", 76951, 3387523851, 76802, 3104507336 },
	{ "ServerStorage.Tests.Hud.FinalCoins.spec", 50460, 3560883563, 50182, 2169371569 },
	{ "ServerStorage.Tests.Hud.FinalHud.spec", 29866, 1613716566, 28616, 2511184764 },
	{ "ServerStorage.Tests.Hud.GameplayHUDCards.spec", 66352, 2294984709, 89213, 3463873989 },
	{ "ServerStorage.Tests.Hud.GameplayHUDNew.spec", 58652, 1246283268, 24141, 299196756 },
	{ "ServerStorage.Tests.Hud.GameplayNew.spec", 13641, 1230486176, 3440, 3866778287 },
	{ "ServerStorage.Tests.Hud.HudCues.spec", 35226, 2202436858, 32957, 497038177 },
	{ "ServerStorage.Tests.Hud.HudOverlays.spec", 16176, 3682043426, 16031, 188149929 },
	{ "ServerStorage.Tests.Hud.HudPolish.spec", 67455, 1648279615, 36782, 1638871726 },
	{ "ServerStorage.Tests.Hud.HudRedesignAim.spec", 30240, 2507334992, 13801, 2348184429 },
	{ "ServerStorage.Tests.Hud.HudRedesignCallouts.spec", 56599, 3254730662, 22383, 615527023 },
	{ "ServerStorage.Tests.Hud.HudScreens.spec", 120373, 3869195657, 58436, 1925153419 },
	{ "ServerStorage.Tests.Hud.StripFeed.spec", 63147, 332716689, 60187, 765683789 },
	{ "ServerStorage.Tests.Quests.QuestBurst.spec", 26992, 807392281, 26847, 1997687098 },
	{ "ServerStorage.Tests.Quests.QuestToast.spec", 18582, 482613744, 18994, 2718647677 },
	{ "ServerStorage.Tests.SuperJump.Map.MapHint.spec", 17745, 3689093451, 17266, 2947626917 },
}
local DELETE = {
	{ "ServerStorage.Tests.Hud.HudRedesignTop.spec", 23848, 2920723687 },
	{ "ServerStorage.DevTools.HudV1Template", 1203, 4080057848 },
}
local problems, fetched = {}, {}
for _, p in PUSH do
	local inst = resolve(p[1])
	if inst == nil then table.insert(problems, p[1] .. " missing") continue end
	local src = inst.Source
	if #src ~= p[2] or sum(src) ~= p[3] then table.insert(problems, string.format("%s is %d / %d, expected %d / %d", p[1], #src, sum(src), p[2], p[3])) end
	local new = Http:GetAsync("http://127.0.0.1:8897/specs/after/" .. p[1] .. ".lua", true)
	if #new ~= p[4] or sum(new) ~= p[5] then table.insert(problems, p[1] .. " after file does not match") end
	fetched[p[1]] = { inst, new }
end
for _, d in DELETE do
	local inst = resolve(d[1])
	if inst == nil then table.insert(problems, d[1] .. " missing") continue end
	local src = inst.Source
	if #src ~= d[2] or sum(src) ~= d[3] then table.insert(problems, d[1] .. " changed since the backup") end
end
if #problems > 0 then return "ABORTED, nothing written: " .. table.concat(problems, "; ") end
local out = {}
for _, p in PUSH do
	local inst, new = fetched[p[1]][1], fetched[p[1]][2]
	SES:UpdateSourceAsync(inst, function() return new end)
	local now = inst.Source
	table.insert(out, string.format("%s %s %d %d", if #now == p[4] and sum(now) == p[5] then "ok" else "MISMATCH", p[1], #now, sum(now)))
end
for _, d in DELETE do
	local inst = resolve(d[1])
	local src = inst.Source
	local reply = Http:PostAsync("http://127.0.0.1:8897/save?dir=backup/scripts/predelete&name=" .. Http:UrlEncode(inst:GetFullName() .. ".lua"), src, Enum.HttpContentType.TextPlain)
	assert(reply == "ok " .. #src, d[1] .. ": " .. tostring(reply))
	inst:Destroy()
	table.insert(out, string.format("%s %s (saved %d / %d first)", if resolve(d[1]) == nil then "deleted" else "STILL THERE", d[1], #src, sum(src)))
end
return table.concat(out, "\n")
