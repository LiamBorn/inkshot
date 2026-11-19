local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.CrateController.CrateOpenScreen"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 426073869 or #src ~= 32254 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\t  binder:Begin(info) -> number      info = { Data = CrateShow Data, CrateId?, Left, Coins, Gems? }; (re)starts the\n", "\t  binder:Begin(info) -> number      info = { Data = CrateShow Data, CrateId?, Left, Coins, Gems?, Balance? }; (re)starts the\n" })
table.insert(H, { "\t\tSessionId = if type(data.SessionId) == \"string\" then data.SessionId else nil,\n\t}\n", "\t\tSessionId = if type(data.SessionId) == \"string\" then data.SessionId else nil,\n\t\t-- (audit 2026-11-14, round 6, client_ui_meta#32) the server's coins after the open (nil = not in its answer)\n\t\tBalance = if type(info.Balance) == \"number\" and info.Balance == info.Balance then math.max(0, math.floor(info.Balance)) else nil,\n\t}\n" })
table.insert(H, { "\tlocal refund = Model.refund(self._items)\n\tif refund > 0 then\n\t\tself._count:To(info.Coins + refund)\n\tend\n", "\tlocal refund = Model.refund(self._items)\n\t-- (audit 2026-11-14, round 6, client_ui_meta#32) the server's balance after the open when its answer had\n\t-- it, else the coins at the open + the refunds (a client-side sum) as before\n\tlocal balance = info.Balance\n\tif balance ~= nil then\n\t\tif balance ~= info.Coins then\n\t\t\tself._count:To(balance)\n\t\tend\n\telseif refund > 0 then\n\t\tself._count:To(info.Coins + refund)\n\tend\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 2124096705 or #src ~= 32817 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 426073869 -> 2124096705 live=%d bytes=%d", PATH, sum(now), #now)
