local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.PassController.Missions"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 203999892 or #src ~= 163260 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tAPI (PassController binds it lazily when the gui has a Missions frame; specs too)\n", "\t(audit 2026-11-14, round 7, client_ui_meta#8) the ModuleScript's attribute SafeInsets (unset = the template's None): bind\n\tsets the PassScreen to DeviceSafeInsets, as the other lobby screens are, so its phone layout's DAILY / RESET / BACK\n\tsit 14 units from the safe edge, not under a notch.\n\n\tAPI (PassController binds it lazily when the gui has a Missions frame; specs too)\n" })
table.insert(H, { "function Missions.bind(gui: ScreenGui, actions: any): any\n\tlocal root = gui:FindFirstChild(\"Missions\")\n", "function Missions.bind(gui: ScreenGui, actions: any): any\n\tif script:GetAttribute(\"SafeInsets\") == true then\n\t\tgui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets -- (audit 2026-11-14, round 7, client_ui_meta#8)\n\tend\n\tlocal root = gui:FindFirstChild(\"Missions\")\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 1192103110 or #src ~= 163715 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 203999892 -> 1192103110 live=%d bytes=%d", PATH, sum(now), #now)
