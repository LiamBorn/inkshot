local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController.PartyToast"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 4188432848 or #src ~= 25876 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\t(audit 2026-11-14, round 7, client_ui_lobby#42) the ModuleScript's attribute SafeTouch (unset = as before): the toast's\n\tgui keeps clear of a phone's notch and home bar (DeviceSafeInsets) and ACCEPT / DECLINE get invisible 44 pt touch\n\tareas on touch screens (PartyToast.hitBoxes); the no-lobby spot is measured in that gui.\n", "\t(audit 2026-11-14, round 7, client_ui_lobby#42) the ModuleScript's attribute SafeTouch (unset = as before): ACCEPT /\n\tDECLINE get invisible 44 pt touch areas on touch screens (PartyToast.hitBoxes), and the no-lobby spot is measured\n\tin the toast's gui (the whole viewport overshot an inset gui's edge). The gui is notch-safe already: IgnoreGuiInset\n\t= true gives DeviceSafeInsets (SafeTouch sets it explicitly).\n" })
table.insert(H, { "\tlocal need = 44 / math.max(k, 0.05)\n", "\tlocal need = math.ceil(44 / math.max(k, 0.05)) -- whole design px: GUI offsets are integers\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 2406276730 or #src ~= 26019 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 4188432848 -> 2406276730 live=%d bytes=%d", PATH, sum(now), #now)
