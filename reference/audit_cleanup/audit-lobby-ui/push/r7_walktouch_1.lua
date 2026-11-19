local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.LobbyWalk.WalkTouch"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1077325263 or #src ~= 8076 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\twhole screen). Off = the 2026-10-12 behaviour (LobbyWalk claims the thumb from UserInputService).\n", "\twhole screen). Off = the 2026-10-12 behaviour (LobbyWalk claims the thumb from UserInputService).\n\t(audit 2026-11-14, round 7, client_ui_lobby#42) the ModuleScript's attribute SafeInsets (unset = as before): the touch gui\n\tkeeps clear of a phone's notch and home bar (DeviceSafeInsets), so JUMP sits inside the safe area; the stick's base\n\tis placed in that gui's space. JUMP (92 px) and the base (140 px) are over 44 pt already.\n" })
table.insert(H, { "\tgui.IgnoreGuiInset = true\n\tgui.DisplayOrder = T.DisplayOrder\n", "\tgui.IgnoreGuiInset = true\n\tlocal safe = script:GetAttribute(\"SafeInsets\") == true -- (audit 2026-11-14, round 7, client_ui_lobby#42)\n\tif safe then\n\t\tgui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets\n\tend\n\tgui.DisplayOrder = T.DisplayOrder\n" })
table.insert(H, { "\t\tcentre = position\n\t\tbase.Position = UDim2.fromOffset(position.X, position.Y)\n", "\t\tcentre = position\n\t\tlocal at = if safe then position - gui.AbsolutePosition else position -- (audit 2026-11-14, round 7, client_ui_lobby#42) the inset gui's space\n\t\tbase.Position = UDim2.fromOffset(at.X, at.Y)\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 1622325017 or #src ~= 8723 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1077325263 -> 1622325017 live=%d bytes=%d", PATH, sum(now), #now)
