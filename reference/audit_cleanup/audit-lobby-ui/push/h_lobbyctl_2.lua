local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 4112291046 or #src ~= 144562 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "local function startSplatter()\n\tif splatter ~= nil then\n\t\treturn\n\tend", "local function startSplatter()\n\tif splatter ~= nil then\n\t\t-- (2026-11-12, audit client_ui_lobby#40) a splatter whose Done never came (a wipe that could not finish) is\n\t\t-- dropped after the flow's EnterTimeout: every later spawn used to skip its wipe and wait out the timeout\n\t\tif os.clock() - ((LobbyController :: any).SplatterAt or -math.huge) <= LobbyFlow.EnterTimeout then\n\t\t\treturn\n\t\tend\n\t\tlocal stale = splatter\n\t\tsplatter = nil\n\t\tpcall(function()\n\t\t\tstale:Cancel()\n\t\tend)\n\tend" })
table.insert(H, { "\tsplatter = handle\n\thandle.Covered:Connect(function()", "\tsplatter = handle\n\t;(LobbyController :: any).SplatterAt = os.clock() -- (audit client_ui_lobby#40) a module field, not a local\n\thandle.Covered:Connect(function()" })
table.insert(H, { "\telse\n\t\ttask.delay(SELECT_SPACING - (now - lastSelectAt), function()\n\t\t\tlocal selection = pendingSelect\n\t\t\tif selection ~= nil and selection.Index == index then\n\t\t\t\tlastSelectAt = os.clock()\n\t\t\t\tfire(\"RequestSelectLoadout\", { Index = index })\n\t\t\tend\n\t\tend)\n\tend", "\telse\n\t\t-- (2026-11-12, audit client_ui_lobby#39) only the latest click's timer sends (each click inside the spacing used\n\t\t-- to schedule its own, so A, B, A sent A twice)\n\t\tlocal mine = pendingSelect\n\t\ttask.delay(SELECT_SPACING - (now - lastSelectAt), function()\n\t\t\tlocal selection = pendingSelect\n\t\t\tif selection ~= nil and selection == mine and selection.Index == index then\n\t\t\t\tlastSelectAt = os.clock()\n\t\t\t\tfire(\"RequestSelectLoadout\", { Index = index })\n\t\t\tend\n\t\tend)\n\tend" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 4011263004 or #src ~= 145303 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 4112291046 -> 4011263004 live=%d bytes=%d", PATH, sum(now), #now)
