local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopFinal.ShopInk"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 2790280724 or #src ~= 63572 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\ttable.clear(self._shakes)\n\ttable.clear(self._timers)\n\tself:_finishGems(true)\n\tself._closeAt = now + within\nend", "\ttable.clear(self._shakes)\n\ttable.clear(self._timers)\n\tself:_finishGems(true)\n\tlocal closeAt = now + within\n\tself._closeAt = closeAt\n\t-- (2026-11-12, audit client_ui_lobby#35) the close ends even when nobody steps the ink any more (the screen hid): what\n\t-- is left goes once the close time has passed (a Step that got there first cleared _closeAt)\n\ttask.delay(within + 0.05, function()\n\t\tif not self._destroyed and self._closeAt == closeAt then\n\t\t\tself:_purge()\n\t\tend\n\tend)\nend" })
table.insert(H, { "\ttable.clear(self._shakes)\n\tself:_finishGems(false)\n\ttable.clear(self._timers)\n\tself._closeAt = nil\nend", "\ttable.clear(self._shakes)\n\tself:_finishGems(true) -- (2026-11-12, audit client_ui_lobby#35) with onEach: the counter gets every gem\n\ttable.clear(self._timers)\n\tself._closeAt = nil\nend" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 3274991487 or #src ~= 64020 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 2790280724 -> 3274991487 live=%d bytes=%d", PATH, sum(now), #now)
