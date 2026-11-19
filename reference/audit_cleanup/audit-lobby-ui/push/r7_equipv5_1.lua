local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController.EquipViewV5"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 334877282 or #src ~= 59822 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\t  * phones (under PhoneHeight px tall): per section (PhoneLayout), the slots bigger, the rest shifted right of them.\n", "\t  * phones (under PhoneHeight px tall): per section (PhoneLayout), the slots bigger, the rest shifted right of them.\n\t    (audit 2026-11-14, round 7, client_ui_meta#36) the ModuleScript's attribute PhoneTouchOnly (unset = height only):\n\t    a short screen is a phone only on a touch-first device (EquipViewV5.touchScreen), so a short PC window keeps PC.\n" })
table.insert(H, { "function EquipViewV5._layout(self: any, force: boolean?)\n\tlocal size = self.Gui.AbsoluteSize\n\tlocal phone = size.Y > 1 and size.Y < EquipViewV5.PhoneHeight\n", "-- (audit 2026-11-14, round 7, client_ui_meta#36) a touch-first screen: UserInputService.PreferredInput when\n-- the engine has it, else touch with no mouse\nfunction EquipViewV5.touchScreen(): boolean\n\tlocal UserInputService = game:GetService(\"UserInputService\")\n\tlocal ok, preferred = pcall(function(): any\n\t\treturn (UserInputService :: any).PreferredInput\n\tend)\n\tif ok and typeof(preferred) == \"EnumItem\" then\n\t\treturn (preferred :: EnumItem).Name == \"Touch\"\n\tend\n\treturn UserInputService.TouchEnabled and not UserInputService.MouseEnabled\nend\n\nfunction EquipViewV5._layout(self: any, force: boolean?)\n\tlocal size = self.Gui.AbsoluteSize\n\tlocal phone = size.Y > 1 and size.Y < EquipViewV5.PhoneHeight\n\tif phone and script:GetAttribute(\"PhoneTouchOnly\") == true and not EquipViewV5.touchScreen() then\n\t\tphone = false -- (audit 2026-11-14, round 7, client_ui_meta#36) a short PC window keeps the PC layout\n\tend\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 2056581855 or #src ~= 60813 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 334877282 -> 2056581855 live=%d bytes=%d", PATH, sum(now), #now)
