local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom.Range.Dummies"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 2819624083 or #src ~= 32556 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tBarTween: Tween?,\n\tMarkCount: number,\n}\n", "\tBarTween: Tween?,\n\tMarkCount: number,\n\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) what place() last put down\n\tPlacedFeet: Vector3?,\n\tPlacedSink: number?,\n\tPlacedScale: number?,\n\tPlacedMarks: number?,\n}\n" })
table.insert(H, { "\tlocal function place(dummy: Dummy)\n\t\tlocal figure = dummy.Figure\n\t\tlocal stand = standAt(dummy.Feet)\n\t\tfigure.Anchor.CFrame = stand\n\t\tfigure.Base.CFrame = stand * CFrame.new(0, 0.125, 0) * CFrame.Angles(0, 0, math.rad(90))\n\t\tfigure.Puddle.CFrame = stand * CFrame.new(0, 0.04, 0) * CFrame.Angles(0, 0, math.rad(90))\n\t\t-- the body: its parts at their figure offsets, sunk / scaled while splatted or rising\n", "\tlocal function place(dummy: Dummy)\n\t\tlocal figure = dummy.Figure\n\t\t-- the body: its parts at their figure offsets, sunk / scaled while splatted or rising\n" })
table.insert(H, { "\t\t\tif u >= 1 then\n\t\t\t\tdummy.RiseAt = nil\n\t\t\tend\n\t\tend\n\t\tfor _, p in figure.Parts do\n", "\t\t\tif u >= 1 then\n\t\t\t\tdummy.RiseAt = nil\n\t\t\tend\n\t\tend\n\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) placed again only when it moved: the same feet, sink,\n\t\t-- scale and marks as last time give the same CFrames, sizes and transparencies, and nothing else writes them.\n\t\t-- The strafer, a sinking or rising dummy and one with a new mark still go every frame (all 4 went every frame\n\t\t-- before).\n\t\tlocal still = dummy.PlacedFeet == dummy.Feet and dummy.PlacedSink == sink and dummy.PlacedScale == scale\n\t\tif still and dummy.PlacedMarks == dummy.MarkCount then\n\t\t\treturn\n\t\tend\n\t\tdummy.PlacedFeet, dummy.PlacedSink, dummy.PlacedScale, dummy.PlacedMarks = dummy.Feet, sink, scale, dummy.MarkCount\n\t\tlocal stand = standAt(dummy.Feet)\n\t\tfigure.Anchor.CFrame = stand\n\t\tfigure.Base.CFrame = stand * CFrame.new(0, 0.125, 0) * CFrame.Angles(0, 0, math.rad(90))\n\t\tfigure.Puddle.CFrame = stand * CFrame.new(0, 0.04, 0) * CFrame.Angles(0, 0, math.rad(90))\n\t\tfor _, p in figure.Parts do\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 3709552512 or #src ~= 33381 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 2819624083 -> 3709552512 live=%d bytes=%d", PATH, sum(now), #now)
