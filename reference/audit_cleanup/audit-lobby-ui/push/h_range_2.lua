local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom.Range"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 3088180305 or #src ~= 52012 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "Range.HudAfter = 0.9 -- s after it: the HUD fades in (the landing + 0.6, R2)\n", "Range.HudAfter = 0.9 -- s after it: the HUD fades in (the landing + 0.6, R2)\n-- (2026-11-12, audit client_ui_lobby#27) s an open waits for its wipe's reveal before it finishes without it\nRange.OpeningTimeout = 8\n" })
table.insert(H, { "\t\t\tif exiting and phase == \"Open\" and t - exitAt > 1 then", "\t\t\tif exiting and (phase == \"Open\" or phase == \"Opening\") and t - exitAt > 1 then -- (audit #27: Opening too)" })
table.insert(H, { "\t\tif not wipe(tierInfo.Face, covered, revealed) then\n\t\t\tcovered()\n\t\t\trevealed()\n\t\tend\n\t\treturn true", "\t\tif not wipe(tierInfo.Face, covered, revealed) then\n\t\t\tcovered()\n\t\t\trevealed()\n\t\telse\n\t\t\t-- (2026-11-12, audit client_ui_lobby#27) a wipe that never reveals can't keep the player in \"Opening\" (Exit\n\t\t\t-- only queued a close there): after OpeningTimeout s the open finishes without it\n\t\t\ttask.delay(Range.OpeningTimeout, function()\n\t\t\t\tif not destroyed and phase == \"Opening\" and openArgs == args then\n\t\t\t\t\tcovered()\n\t\t\t\t\trevealed()\n\t\t\t\tend\n\t\t\tend)\n\t\tend\n\t\treturn true" })
table.insert(H, { "\t\tif phase == \"Opening\" then\n\t\t\tpendingClose = request\n\t\t\treturn\n\t\tend\n\t\ttable.insert(closeCallbacks, request)\n\t\tstartClose()", "\t\tif phase == \"Opening\" then\n\t\t\t-- (2026-11-12, audit client_ui_lobby#27) every caller is answered (a second Close used to replace the first);\n\t\t\t-- the open finishes first, then the close plays\n\t\t\ttable.insert(closeCallbacks, request)\n\t\t\tpendingClose = pendingClose or {}\n\t\t\treturn\n\t\tend\n\t\ttable.insert(closeCallbacks, request)\n\t\tstartClose()" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 1661687263 or #src ~= 52786 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 3088180305 -> 1661687263 live=%d bytes=%d", PATH, sum(now), #now)
