local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom.Range"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 4055669496 or #src ~= 51295 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\t\tif not ok then\n\t\t\twarn(\"[TestRange] step failed: \" .. tostring(problem))\n\t\tend", "\t\tif not ok then\n\t\t\twarn(\"[TestRange] step failed: \" .. tostring(problem))\n\t\t\t-- (2026-11-12, audit client_ui_lobby#3) a frame that throws closes the range and gives the camera back (it\n\t\t\t-- warned every frame with the camera, the mouse lock and the input still taken)\n\t\t\tif phase == \"Open\" or phase == \"Opening\" then\n\t\t\t\temergencyClose()\n\t\t\tend\n\t\tend" })
table.insert(H, { "\t\t\tcoveredDone = true\n\t\t\tsafe(args.OnCovered, \"Open OnCovered\")\n\t\t\tlocal okBuild, problem = pcall(build)\n\t\t\tif not okBuild then\n\t\t\t\twarn(\"[TestRange] building the range failed: \" .. tostring(problem))\n\t\t\tend\n\t\t\tchanged()", "\t\t\tcoveredDone = true\n\t\t\t-- (2026-11-12, audit client_ui_lobby#4) the wipe waited: build nothing for a session destroyed or closed\n\t\t\t-- meanwhile (the hall, render step, input, camera and mouse lock were made after a Destroy)\n\t\t\tif destroyed or phase ~= \"Opening\" then\n\t\t\t\treturn\n\t\t\tend\n\t\t\tsafe(args.OnCovered, \"Open OnCovered\")\n\t\t\tlocal okBuild, problem = pcall(build)\n\t\t\tif not okBuild or frames == nil then\n\t\t\t\t-- (audit client_ui_lobby#3) no hall: the camera, the mouse and the lobby view go back at once\n\t\t\t\twarn(\"[TestRange] building the range failed: \" .. tostring(if okBuild then \"no hall\" else problem))\n\t\t\t\temergencyClose()\n\t\t\t\treturn\n\t\t\tend\n\t\t\tchanged()" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 3088180305 or #src ~= 52012 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 4055669496 -> 3088180305 live=%d bytes=%d", PATH, sum(now), #now)
