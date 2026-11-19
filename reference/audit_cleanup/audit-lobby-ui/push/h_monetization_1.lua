local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.MonetizationPackScreen"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 3225446610 or #src ~= 31486 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tfunction self.PlayClose(_self: Binder)\n\t\tif pop ~= nil and not UiFx.IsReducedMotion() then\n\t\t\tTweenService:Create(pop, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.92 }):Play()\n\t\tend", "\t-- (2026-11-12, audit client_ui_lobby#19) the idle loops stop when the gui goes off (PlayClose's 0.2 s check missed a\n\t-- longer hide fade: eight or more RepeatCount -1 tweens kept running on the hidden card until the next open)\n\ttable.insert(connections, gui:GetPropertyChangedSignal(\"Enabled\"):Connect(function()\n\t\tif not gui.Enabled then\n\t\t\tstopLoops()\n\t\tend\n\tend))\n\n\tfunction self.PlayClose(_self: Binder)\n\t\tif pop ~= nil and not UiFx.IsReducedMotion() then\n\t\t\tTweenService:Create(pop, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.92 }):Play()\n\t\tend\n\t\t-- (audit client_ui_lobby#19) the countdown's pulse stops with the close (the step starts it again on the next show)\n\t\tif pulsing ~= nil then\n\t\t\t(pulsing :: Tween):Cancel()\n\t\t\tpulsing = nil\n\t\t\tif timer ~= nil and timer:IsA(\"TextLabel\") then\n\t\t\t\ttimer.TextTransparency = timerRest\n\t\t\tend\n\t\tend" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 2991415602 or #src ~= 32152 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 3225446610 -> 2991415602 live=%d bytes=%d", PATH, sum(now), #now)
