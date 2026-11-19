local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController.HudEntry"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 302342564 or #src ~= 11201 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tlocal lobby = playerGui:FindFirstChild(\"LobbyScreen\", true)", "\t-- (2026-11-12, audit client_ui_meta#28) a direct child first: the recursive search walked all of PlayerGui each time\n\tlocal lobby = playerGui:FindFirstChild(\"LobbyScreen\") or playerGui:FindFirstChild(\"LobbyScreen\", true)" })
table.insert(H, { "\tlocal hud = playerGui:FindFirstChild(\"GameplayHUDScreen\", true)", "\tlocal hud = playerGui:FindFirstChild(\"GameplayHUDScreen\") or playerGui:FindFirstChild(\"GameplayHUDScreen\", true) -- (meta#28)" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 4108808300 or #src ~= 11425 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 302342564 -> 4108808300 live=%d bytes=%d", PATH, sum(now), #now)
