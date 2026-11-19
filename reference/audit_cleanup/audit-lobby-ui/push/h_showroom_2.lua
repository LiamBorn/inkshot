local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 1206242463 or #src ~= 44872 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\t\tAction = function(action: Input.Action, began: boolean)\n\t\t\tif not isOpenForInput() then\n\t\t\t\treturn\n\t\t\tend", "\t\tAction = function(action: Input.Action, began: boolean)\n\t\t\t-- (2026-11-12, audit client_ui_lobby#27) Exit also without a room (a scene that failed to open): Esc / B could\n\t\t\t-- not leave a dead showroom screen\n\t\t\tif not isOpenForInput() and not (action == \"Exit\" and (phase == \"Open\" or phase == \"Opening\")) then\n\t\t\t\treturn\n\t\t\tend" })
table.insert(H, { "\t\tif phase == \"Opening\" then\n\t\t\tpendingClose = request -- the TV-on finishes first, then the TV-off plays\n\t\t\tstate.Open = false\n\t\t\treturn\n\t\tend", "\t\tif phase == \"Opening\" then\n\t\t\t-- (2026-11-12, audit client_ui_lobby#27) every caller is answered (a second Close used to replace the first)\n\t\t\ttable.insert(closeCallbacks, request)\n\t\t\tpendingClose = pendingClose or {} -- the TV-on finishes first, then the TV-off plays\n\t\t\tstate.Open = false\n\t\t\treturn\n\t\tend" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 4254872187 or #src ~= 45262 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 1206242463 -> 4254872187 live=%d bytes=%d", PATH, sum(now), #now)
