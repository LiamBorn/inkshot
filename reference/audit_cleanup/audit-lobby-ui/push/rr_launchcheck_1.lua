local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "ServerStorage.DevTools.LaunchCheck"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 69714792 or #src ~= 12398 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\t  RankedConfig.Storage.UseDataStores false while a ranked playlist is queueable outside Studio\n", "\t  RankedConfig.Storage.UseDataStores false while a ranked playlist is queueable outside Studio\n\t  RankedConfig.Enabled false (ranked removed) while a ranked playlist is still queueable (Studio-only ones too; the\n\t  storage rule passes then)\n" })
table.insert(H, { "local function ranked(src: any, errors: { string })\n\tlocal storage = if type(src.RankedConfig) == \"table\" then src.RankedConfig.Storage else nil\n", "local function ranked(src: any, errors: { string })\n\t-- (2026-11-13, round 4, Remove Ranked) RankedConfig.Enabled = false removes ranked for players: the storage rule\n\t-- below has nothing to guard, and every ranked playlist must be closed (QueueConfig derives Queueable from the\n\t-- switch; Studio-only ones included). nil / true = today's rule.\n\tif type(src.RankedConfig) == \"table\" and src.RankedConfig.Enabled == false then\n\t\tlocal open = if type(src.QueueConfig) == \"table\" then src.QueueConfig.Playlists else nil\n\t\tfor id, p in (if type(open) == \"table\" then open else {}) do\n\t\t\tif type(p) == \"table\" and p.Ranked == true and p.Queueable ~= false then\n\t\t\t\ttable.insert(errors, string.format(\"RankedConfig.Enabled is false but ranked playlist %s is still queueable\", tostring(id)))\n\t\t\tend\n\t\tend\n\t\treturn\n\tend\n\tlocal storage = if type(src.RankedConfig) == \"table\" then src.RankedConfig.Storage else nil\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 1208143584 or #src ~= 13306 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 69714792 -> 1208143584 live=%d bytes=%d", PATH, sum(now), #now)
