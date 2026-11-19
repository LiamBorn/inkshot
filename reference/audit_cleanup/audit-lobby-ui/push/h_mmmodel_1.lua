local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchmakingController.MatchmakingModel"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 960258555 or #src ~= 28839 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\t| \"Done\"\n\t| \"Gone\"\n", "\t| \"Done\"\n\t| \"Gone\"\n\t| \"TimedOut\" -- (2026-11-12, audit client_ui_lobby#7) TELEPORTING... with no word from the server: back to Idle\n\t| \"LeaveAgain\" -- (2026-11-12, audit client_ui_lobby#10) the leave was not confirmed: the controller sends it again\n" })
table.insert(H, { "Model.DryTime = 0.32 -- s the banner takes to dry (InkSplat dry at x2)\n", "Model.DryTime = 0.32 -- s the banner takes to dry (InkSplat dry at x2)\n-- (2026-11-12, audit client_ui_lobby#7) s in TELEPORTING... without a word from the server (a lost QueueStatus) before\n-- the client gives up: the player sat behind the teleport screen and every Join was refused as \"InMatch\"\nModel.TeleportWatchdog = 30\n" })
table.insert(H, { "\telseif state == \"Found\" or state == \"Joining\" then\n\t\tif queueId ~= nil then\n\t\t\tm.QueueId = queueId\n\t\tend\n", "\telseif state == \"Found\" or state == \"Joining\" then\n\t\tif queueId ~= nil then\n\t\t\tm.QueueId = queueId\n\t\tend\n\t\tif m.State == \"Teleporting\" then\n\t\t\tm.Since = now -- (audit client_ui_lobby#7) the server still has the match: the watchdog starts again\n\t\tend\n" })
table.insert(H, { "\tif m.LeaveAt ~= nil and now - (m.LeaveAt :: number) >= Model.RequestTimeout then\n\t\tm.LeaveAt = nil\n\tend", "\tif m.LeaveAt ~= nil and now - (m.LeaveAt :: number) >= Model.RequestTimeout then\n\t\tm.LeaveAt = nil\n\t\t-- (2026-11-12, audit client_ui_lobby#10) no Idle came back for the leave (dropped?): the controller sends it once\n\t\t-- more, so a match formed for a search the player cancelled can't take them (the cancel was only on screen)\n\t\tif m.State == \"Idle\" or m.State == \"Cancelled\" then\n\t\t\treturn { Kind = \"LeaveAgain\", QueueId = m.QueueId }\n\t\tend\n\tend" })
table.insert(H, { "\telseif state == \"Cancelled\" then\n\t\tlocal hold = if m.Note ~= nil then Model.NoteHold else Model.CancelHold", "\telseif state == \"Teleporting\" then\n\t\t-- (2026-11-12, audit client_ui_lobby#7) no word from the server for TeleportWatchdog s: back to Idle (the\n\t\t-- controller takes the teleport screen down)\n\t\tif now - m.Since >= Model.TeleportWatchdog then\n\t\t\tlocal queueId = m.QueueId\n\t\t\tModel.reset(m, now)\n\t\t\treturn { Kind = \"TimedOut\", QueueId = queueId }\n\t\tend\n\telseif state == \"Cancelled\" then\n\t\tlocal hold = if m.Note ~= nil then Model.NoteHold else Model.CancelHold" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 1815290092 or #src ~= 30163 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 960258555 -> 1815290092 live=%d bytes=%d", PATH, sum(now), #now)
