local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController.GamemodesMinimal"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 3297024529 or #src ~= 48638 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "function GamemodesMinimal.bind(gui: ScreenGui, actions: Actions): any\n\tlocal root = need(gui, GamemodesMinimal.RootName) :: Frame\n\tlocal r = GamemodesMinimal.refs(root)\n", "-- (2026-11-13, round 4, Remove Ranked) a saved frame's parts that M no longer lists (the RANKED section's label, the\n-- Ranked row and the third phone tab while RankedConfig.Enabled = false): nothing binds, places or wires them, so they\n-- are hidden here (gone, not greyed). Ranked was the last section: the rows above keep their places and the phone\n-- tab bar is laid out for the sections M lists.\nfunction GamemodesMinimal.hideUnlisted(r: Refs)\n\tlocal listed: { [string]: boolean } = {}\n\tfor _, s in M.Sections do\n\t\tlisted[\"Sec_\" .. s.Name] = true\n\tend\n\tfor _, mode in M.Modes do\n\t\tlisted[\"Row_\" .. mode.Card] = true\n\tend\n\tfor _, holder in { r.List, r.Rows } do\n\t\tfor _, child in holder:GetChildren() do\n\t\t\tlocal kind = string.sub(child.Name, 1, 4)\n\t\t\tif (kind == \"Sec_\" or kind == \"Row_\") and not listed[child.Name] and child:IsA(\"GuiObject\") then\n\t\t\t\tchild.Visible = false\n\t\t\tend\n\t\tend\n\tend\n\tfor _, child in r.Tabs:GetChildren() do\n\t\tlocal index = tonumber(string.match(child.Name, \"^Tab_(%d+)$\"))\n\t\tif index ~= nil and index > #M.Sections and child:IsA(\"GuiObject\") then\n\t\t\tchild.Visible = false\n\t\tend\n\tend\nend\n\nfunction GamemodesMinimal.bind(gui: ScreenGui, actions: Actions): any\n\tlocal root = need(gui, GamemodesMinimal.RootName) :: Frame\n\tlocal r = GamemodesMinimal.refs(root)\n\tGamemodesMinimal.hideUnlisted(r) -- (2026-11-13, round 4, Remove Ranked)\n" })
table.insert(H, { "\t\tlocal tab = tonumber(string.match(name, \"^Tab_(%d)$\"))\n\t\tif tab ~= nil then\n", "\t\tlocal tab = tonumber(string.match(name, \"^Tab_(%d)$\"))\n\t\tif tab ~= nil and tab <= #M.Sections then -- (2026-11-13, round 4, Remove Ranked) only the tabs M lists\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 2776431802 or #src ~= 49917 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 3297024529 -> 2776431802 live=%d bytes=%d", PATH, sum(now), #now)
