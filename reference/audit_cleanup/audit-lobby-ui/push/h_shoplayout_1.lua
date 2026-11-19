local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopPage.ShopLayout"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 202144911 or #src ~= 85466 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tlocal pop = self._p.Pop\n\tif pop ~= nil and pop.Visible then\n\t\treturn false\n\tend\n\tlocal ok, focused = pcall(function(): TextBox?", "\tlocal pop = self._p.Pop\n\tif pop ~= nil and pop.Visible then\n\t\treturn false\n\tend\n\t-- (2026-11-12, audit client_ui_lobby#38) not under Roblox's purchase prompt (the binder's WheelBlocked option)\n\tlocal blocked = self._opts.WheelBlocked\n\tif type(blocked) == \"function\" and blocked() == true then\n\t\treturn false\n\tend\n\tlocal ok, focused = pcall(function(): TextBox?" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 40560562 or #src ~= 85699 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 202144911 -> 40560562 live=%d bytes=%d", PATH, sum(now), #now)
