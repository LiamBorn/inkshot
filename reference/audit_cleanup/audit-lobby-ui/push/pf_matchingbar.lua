local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchmakingController.Banner.MatchingBar"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 2533874687 or #src ~= 54831 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tif on then\n\t\tlocal node: Instance? = self.Gui.Parent\n\t\tfor _, name in MatchingBar.GearPath do\n\t\t\tnode = if node ~= nil then node:FindFirstChild(name) else nil\n\t\tend\n\t\tlocal lobby = if self.Gui.Parent ~= nil then self.Gui.Parent:FindFirstChild(MatchingBar.GearPath[1]) else nil\n\t\tif node ~= nil and node:IsA(\"GuiObject\") and node.Visible and lobby ~= nil and (lobby :: any).Enabled then\n\t\t\tgear = node\n\t\tend\n\tend\n", "\tif on then\n\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#31) the gear and the lobby gui found once per PlayerGui (again\n\t\t-- when the gear is gone or the lobby gui left): the path was five FindFirstChild every frame of a search\n\t\tlocal holder = self.Gui.Parent\n\t\tlocal found = self.GearFound\n\t\tif found == nil or found.Holder ~= holder or found.Gear.Parent == nil or found.Lobby.Parent ~= holder then\n\t\t\tlocal node: Instance? = holder\n\t\t\tfor _, name in MatchingBar.GearPath do\n\t\t\t\tnode = if node ~= nil then node:FindFirstChild(name) else nil\n\t\t\tend\n\t\t\tlocal lobby = if holder ~= nil then holder:FindFirstChild(MatchingBar.GearPath[1]) else nil\n\t\t\tfound = if node ~= nil and lobby ~= nil then { Holder = holder, Gear = node, Lobby = lobby } else nil\n\t\t\tself.GearFound = found\n\t\tend\n\t\tlocal node = if found ~= nil then found.Gear else nil\n\t\tlocal lobby = if found ~= nil then found.Lobby else nil\n\t\tif node ~= nil and node:IsA(\"GuiObject\") and node.Visible and lobby ~= nil and (lobby :: any).Enabled then\n\t\t\tgear = node\n\t\tend\n\tend\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 3993987339 or #src ~= 55458 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 2533874687 -> 3993987339 live=%d bytes=%d", PATH, sum(now), #now)
