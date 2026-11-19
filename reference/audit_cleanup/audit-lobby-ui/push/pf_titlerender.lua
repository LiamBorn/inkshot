local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.UI.Titles.TitleRender"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 2382384731 or #src ~= 11639 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "local BOUNDS = {\n\tStandard = { 10, 4.375 }, -- 320 x 140 px at Size 32\n\tShowcase = { 13.75, 6.875 }, -- 440 x 220 px at Size 32\n}\n", "local BOUNDS = {\n\tStandard = { 10, 4.375 }, -- 320 x 140 px at Size 32\n\tShowcase = { 13.75, 6.875 }, -- 440 x 220 px at Size 32\n}\n\n-- (2026-11-13, round 4 perf, audit client_ui_meta#21) two LOOK switches for slow devices, both OFF = today's look:\n--   LiteSimple     at Lite LOD (graphics 1-3; overhead titles past the Full slots / range) the name shows as its\n--                  outline + fill word labels only: no glow / shadow / split / shine copies, no per-letter motion\n--                  (a 20-letter Inferno: ~100 labels + 80 strokes shown -> 2 labels + 1 stroke)\n--   RowWordLabels  TAB-row titles use word labels: no per-letter motion (Inferno / Glitch lose their tracking)\nTitleRender.LiteSimple = false\nTitleRender.RowWordLabels = false\n" })
table.insert(H, { "\tctx.Lite = lod ~= \"Full\"\n\tlocal painter = ctx.P\n", "\tctx.Lite = lod ~= \"Full\"\n\t-- (2026-11-13, round 4 perf, audit client_ui_meta#21) the look switches above (both off: the name flags stay false)\n\tlocal simple = ctx.Lite and TitleRender.LiteSimple == true\n\tname.Plain = simple\n\tname.WordsOnly = simple or (ctx.S.row and TitleRender.RowWordLabels == true)\n\tlocal painter = ctx.P\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 4059064662 or #src ~= 12536 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 2382384731 -> 4059064662 live=%d bytes=%d", PATH, sum(now), #now)
