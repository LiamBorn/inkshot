local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController.GamemodesModel"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 2415938887 or #src ~= 28059 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "GamemodesModel.Minimal = table.freeze({\n\tSections = table.freeze({\n", "-- (2026-11-13, round 4, Remove Ranked: ROUND4.md \"Added 13:5xZ\", the user: \"Remove Ranked\") RankedConfig.Enabled =\n-- false (audit-server's switch; nil = today's screen) takes the RANKED section and the Ranked card off the minimal\n-- Gamemodes screen: gone, not locked or greyed (the hide-until-available rule). Ranked is the last section, so the\n-- other sections keep their numbers. Read once, when this module loads (the config is static).\nfunction GamemodesModel.rankedShown(): boolean\n\treturn RankedConfig.Enabled ~= false\nend\nlocal function withoutRanked(list: { any }, field: string, value: string): { any }\n\tif GamemodesModel.rankedShown() then\n\t\treturn list\n\tend\n\tlocal kept = {}\n\tfor _, item in list do\n\t\tif item[field] ~= value then\n\t\t\ttable.insert(kept, item)\n\t\tend\n\tend\n\treturn table.freeze(kept)\nend\n\nGamemodesModel.Minimal = table.freeze({\n\tSections = withoutRanked(table.freeze({\n" })
table.insert(H, { "\t\ttable.freeze({ Name = \"Ranked\", Label = \"RANKED\", Sub = \"Season 1\", Steps = nil }),\n\t}),\n\tModes = table.freeze({\n", "\t\ttable.freeze({ Name = \"Ranked\", Label = \"RANKED\", Sub = \"Season 1\", Steps = nil }),\n\t}), \"Name\", \"Ranked\"), -- (2026-11-13, round 4, Remove Ranked) without it while RankedConfig.Enabled = false\n\tModes = withoutRanked(table.freeze({\n" })
table.insert(H, { "\t\t\tRule = \"Season 1. Locked until you reach level \" .. RANKED_LEVEL .. \".\", Locked = not rankedOpen() }),\n\t}),\n", "\t\t\tRule = \"Season 1. Locked until you reach level \" .. RANKED_LEVEL .. \".\", Locked = not rankedOpen() }),\n\t}), \"Card\", \"RankedCard\"), -- (2026-11-13, round 4, Remove Ranked) without it while RankedConfig.Enabled = false\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 3595922709 or #src ~= 29117 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 2415938887 -> 3595922709 live=%d bytes=%d", PATH, sum(now), #now)
