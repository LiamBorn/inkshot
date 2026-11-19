local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 2765481810 or #src ~= 44569 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\t\tlocal ok, problem = pcall(stepRoom, dt)\n\t\tif not ok then\n\t\t\tstepFailed = true -- report once; the transition and the close path keep working\n\t\t\twarn(\"[Showroom] render step failed: \" .. tostring(problem))\n\t\tend", "\t\tlocal ok, problem = pcall(stepRoom, dt)\n\t\tif not ok then\n\t\t\tstepFailed = true -- report once; the transition and the close path keep working\n\t\t\twarn(\"[Showroom] render step failed: \" .. tostring(problem))\n\t\t\t-- (2026-11-12, audit client_ui_lobby#3) the room step is the only thing that moves the camera and notices the\n\t\t\t-- lobby view stopping: a room that cannot step closes at once and gives the camera back (it froze for good)\n\t\t\tif phase == \"Open\" or phase == \"Opening\" then\n\t\t\t\temergencyClose()\n\t\t\tend\n\t\tend" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 1206242463 or #src ~= 44872 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 2765481810 -> 1206242463 live=%d bytes=%d", PATH, sum(now), #now)
