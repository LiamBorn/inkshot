local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 3403118935 or #src ~= 66560 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "local function onStep(dt: number)\n\tlocal ok, err = pcall(function()\n\t\twatchRespawn()\n\t\tlocal t = now()\n\t\tif view ~= nil and (session ~= nil or (gui ~= nil and (gui :: ScreenGui).Enabled)) then\n\t\t\tview:Step(t, dt)\n\t\tend\n\t\tlocal out = sender\n\t\tif out ~= nil then\n\t\t\tlocal pendingBefore = out:Pending()\n\t\t\tout:Step(t)\n\t\t\tif pendingBefore > out:Pending() and view ~= nil and model ~= nil then\n\t\t\t\tview:Saved((model :: EquipModel.State).Selected, t)\n\t\t\tend\n\t\tend\n\t\tstepBlur(dt)\n\t\tstepDim(dt)\n\tend)\n\tif not ok then\n", "-- (2026-11-13, round 4 perf, audit client_ui_meta#13) the step's body is one function made once (it was a new closure\n-- every Heartbeat); the pcall below still covers all of it\nlocal function stepWork(dt: number)\n\twatchRespawn()\n\tlocal t = now()\n\tif view ~= nil and (session ~= nil or (gui ~= nil and (gui :: ScreenGui).Enabled)) then\n\t\tview:Step(t, dt)\n\tend\n\tlocal out = sender\n\tif out ~= nil then\n\t\tlocal pendingBefore = out:Pending()\n\t\tout:Step(t)\n\t\tif pendingBefore > out:Pending() and view ~= nil and model ~= nil then\n\t\t\tview:Saved((model :: EquipModel.State).Selected, t)\n\t\tend\n\tend\n\tstepBlur(dt)\n\tstepDim(dt)\nend\n\nlocal function onStep(dt: number)\n\tlocal ok, err = pcall(stepWork, dt)\n\tif not ok then\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 988862406 or #src ~= 66762 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 3403118935 -> 988862406 live=%d bytes=%d", PATH, sum(now), #now)
