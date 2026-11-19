local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopFinal"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1291303652 or #src ~= 110434 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tself._ctlBound = true\n\tlocal ok, result = pcall(controller.Bind, controller, self)\n\tif not ok then\n\t\twarn(\"[ShopFinal] ShopController:Bind failed: \" .. tostring(result))\n\telseif type(result) == \"table\" then\n\t\tself:SetActions(result)\n\tend", "\tlocal ok, result = pcall(controller.Bind, controller, self)\n\tif not ok then\n\t\t-- (2026-11-12, audit client_ui_lobby#23) not bound: the next Open tries again (the flag used to be set first, so\n\t\t-- one Bind error left the shop selling nothing with frozen counters)\n\t\tif not self._failed.Bind then\n\t\t\tself._failed.Bind = true\n\t\t\twarn(\"[ShopFinal] ShopController:Bind failed: \" .. tostring(result))\n\t\tend\n\t\treturn\n\tend\n\tself._ctlBound = true\n\tif type(result) == \"table\" then\n\t\tself:SetActions(result)\n\tend" })
table.insert(H, { "\tlocal state = rec.State\n\tif state == \"Owned\" then\n\t\tself:_ctlCall(\"OnBuy\", rec.Key) -- the controller says it is owned (a notice)\n\t\treturn\n\tend\n\tif state == \"Soon\" then", "\tlocal state = rec.State\n\tif state == \"Owned\" or state == \"Soon\" then\n\t\t-- (2026-11-12, audit client_ui_lobby#15) 0.3 s per price between these answers (no purchase guard covers them)\n\t\tif t - (rec.NoticeAt or -math.huge) < 0.3 then\n\t\t\treturn\n\t\tend\n\t\trec.NoticeAt = t\n\tend\n\tif state == \"Owned\" then\n\t\tself:_ctlCall(\"OnBuy\", rec.Key) -- the controller says it is owned (a notice)\n\t\treturn\n\tend\n\tif state == \"Soon\" then" })
table.insert(H, { "function Binder.SetCounters(self: any, coins: any, gems: any)\n\tself:_setCounter(\"Coins\", coins, true)", "function Binder.SetCounters(self: any, coins: any, gems: any)\n\tif self._destroyed then\n\t\treturn -- (audit client_ui_lobby#23) ShopController keeps the last binder: a dead one ignores it\n\tend\n\tself:_setCounter(\"Coins\", coins, true)" })
table.insert(H, { "function Binder.Notice(self: any, text: any, kind: any)\n\tlocal toast = textOf(self._p.Toast)", "function Binder.Notice(self: any, text: any, kind: any)\n\tif self._destroyed then\n\t\treturn -- (audit client_ui_lobby#23)\n\tend\n\tlocal toast = textOf(self._p.Toast)" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 747218118 or #src ~= 111145 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1291303652 -> 747218118 live=%d bytes=%d", PATH, sum(now), #now)
