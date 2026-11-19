local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopPage"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1931930907 or #src ~= 202617 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tself:_note(\"Click:\" .. rec.Key)\n\tlocal state = rec.State\n\tif state == \"Owned\" then\n\t\tself:_ctlCall(\"OnBuy\", rec.Key) -- the controller says it is owned (a notice)\n\t\treturn\n\tend", "\tself:_note(\"Click:\" .. rec.Key)\n\tlocal state = rec.State\n\tif state == \"Owned\" or state == \"Soon\" then\n\t\t-- (2026-11-12, audit client_ui_lobby#15) 0.3 s per price between these answers (no purchase guard covers them)\n\t\tif t - (rec.NoticeAt or -math.huge) < 0.3 then\n\t\t\treturn\n\t\tend\n\t\trec.NoticeAt = t\n\tend\n\tif state == \"Owned\" then\n\t\tself:_ctlCall(\"OnBuy\", rec.Key) -- the controller says it is owned (a notice)\n\t\treturn\n\tend" })
table.insert(H, { "\t\t\tTenFoot = self._ctx.TenFoot,\n\t\t\tOnTouchArea = function(plus: any, which: any)", "\t\t\tTenFoot = self._ctx.TenFoot,\n\t\t\t-- (2026-11-12, audit client_ui_lobby#38) no page scroll while Roblox's purchase prompt is up\n\t\t\tWheelBlocked = function(): boolean\n\t\t\t\tlocal open = self._purchase\n\t\t\t\treturn open ~= nil and open.Phase == \"Prompt\"\n\t\t\tend,\n\t\t\tOnTouchArea = function(plus: any, which: any)" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 1349160100 or #src ~= 203090 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1931930907 -> 1349160100 live=%d bytes=%d", PATH, sum(now), #now)
