local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom.Range"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1826865586 or #src ~= 53847 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "local RunService = game:GetService(\"RunService\")\n", "local RunService = game:GetService(\"RunService\")\nlocal PerfProbe = require(game:GetService(\"ReplicatedStorage\").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures\n" })
table.insert(H, { "\t\t\tRunService:BindToRenderStep(Range.RenderName, Enum.RenderPriority.Camera.Value + 2, function(dt: number)\n\t\t\t\tstep(dt)\n\t\t\tend)", "\t\t\tRunService:BindToRenderStep(Range.RenderName, Enum.RenderPriority.Camera.Value + 2, PerfProbe.Wrap(\"Showroom.Range\", function(dt: number)\n\t\t\t\tstep(dt)\n\t\t\tend))" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 2722054186 or #src ~= 54038 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1826865586 -> 2722054186 live=%d bytes=%d", PATH, sum(now), #now)
