local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.PassController.Missions"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 993737534 or #src ~= 160208 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\t-- claims the server never answered let go\n\tfor _, card in self._cards do", "\t-- (2026-11-12, audit client_ui_meta#22) a RESET the server never answered lets go after the Claim timeout too (its\n\t-- Sending flag was cleared only by the answer: one lost answer disabled RESET for the session)\n\tif rs.Sending and t - rs.At > (T.Claim.Timeout or 4) then\n\t\tself:ResetResult({ Ok = false, Reason = \"Timeout\" })\n\tend\n\t-- claims the server never answered let go\n\tfor _, card in self._cards do" })
table.insert(H, { "\ttable.insert(self._conns, (root :: GuiObject):GetPropertyChangedSignal(\"AbsoluteSize\"):Connect(function()\n\t\tif self._sizeOverride == nil then\n\t\t\tself:_relayout(false)\n\t\tend\n\tend))\n\ttable.insert(self._conns, UserInputService.LastInputTypeChanged:Connect(function()\n\t\tif self._override == nil then", "\t-- (2026-11-12, audit client_ui_meta#22) not while hidden: Shown re-lays it out (a gamepad / keyboard switch in a\n\t-- match re-laid out all 27 cards of a hidden screen)\n\ttable.insert(self._conns, (root :: GuiObject):GetPropertyChangedSignal(\"AbsoluteSize\"):Connect(function()\n\t\tif self._sizeOverride == nil and self._shown then\n\t\t\tself:_relayout(false)\n\t\tend\n\tend))\n\ttable.insert(self._conns, UserInputService.LastInputTypeChanged:Connect(function()\n\t\tif self._override == nil and self._shown then" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 2104072318 or #src ~= 160743 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 993737534 -> 2104072318 live=%d bytes=%d", PATH, sum(now), #now)
