local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 988862406 or #src ~= 66762 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tAttributes on this module: Enabled (false = the frame never opens: rollback), Respawn (false = not on respawn),\n", "\t(audit 2026-11-14, round 7, client_ui_meta#36) attribute TouchBack (unset = as before): in Join mode a tap on the dimmed world\n\tbehind the frame (EquipBackdropDim) is BACK, the touch way back (no new UI).\n\tAttributes on this module: Enabled (false = the frame never opens: rollback), Respawn (false = not on respawn),\n" })
table.insert(H, { "\t\tlocal frame = Instance.new(\"Frame\")\n\t\tframe.Name = \"Dim\"\n", "\t\t-- (audit 2026-11-14, round 7, client_ui_meta#36) TouchBack: under a Join frame the dim is a button and a tap\n\t\t-- on it is BACK (a Respawn / Prematch dim stays a plain frame: taps there keep reaching the world)\n\t\tlocal opening = session\n\t\tlocal touchBack = script:GetAttribute(\"TouchBack\") == true and opening ~= nil and opening.Mode == \"Join\"\n\t\tlocal frame: any = Instance.new(if touchBack then \"TextButton\" else \"Frame\")\n\t\tif touchBack then\n\t\t\tframe.Text = \"\"\n\t\t\tframe.AutoButtonColor = false\n\t\t\tframe.Selectable = false\n\t\t\tframe.Activated:Connect(function()\n\t\t\t\tlocal s = session\n\t\t\t\tif s ~= nil and s.Mode == \"Join\" and not s.Locked and not s.Hidden then\n\t\t\t\t\tEquipController:Close(\"Back\")\n\t\t\t\tend\n\t\t\tend)\n\t\tend\n\t\tframe.Name = \"Dim\"\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 3935595456 or #src ~= 67649 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 988862406 -> 3935595456 live=%d bytes=%d", PATH, sum(now), #now)
