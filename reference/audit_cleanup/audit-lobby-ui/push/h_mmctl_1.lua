local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchmakingController"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 478856090 or #src ~= 42392 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "-- under the wipe's cover: the banner leaves, then the teleport screen goes up (TeleportScreen.Show hides every screen", "-- (2026-11-12, audit client_ui_lobby#9) a wipe record dropped before its time still opens (its cover never stays up)\nlocal function releaseWipe()\n\tlocal current = wipe\n\twipe = nil\n\tlocal handle = if current ~= nil then current.Handle else nil\n\tif handle ~= nil then\n\t\tpcall(function()\n\t\t\thandle:Release()\n\t\tend)\n\tend\nend\n\n-- under the wipe's cover: the banner leaves, then the teleport screen goes up (TeleportScreen.Show hides every screen" })
table.insert(H, { "\tif wipe ~= current or current.CoveredAt ~= nil then\n\t\treturn\n\tend\n\tcurrent.CoveredAt = now", "\tif wipe ~= current or current.CoveredAt ~= nil then\n\t\treturn\n\tend\n\t-- (2026-11-12, audit client_ui_lobby#9) the match went away while the wipe closed (a failed teleport, the server's\n\t-- Idle): no teleport screen over a search; the wipe just opens again\n\tlocal state = model.State\n\tif state ~= \"Found\" and state ~= \"Teleporting\" and state ~= \"Starting\" then\n\t\treleaseWipe()\n\t\treturn\n\tend\n\tcurrent.CoveredAt = now" })
table.insert(H, { "\t\t\tteleportShown = false\n\t\t\twipe = nil\n\t\t\tclearBanner()", "\t\t\tteleportShown = false\n\t\t\treleaseWipe() -- (audit client_ui_lobby#9) the lime cover still opens\n\t\t\tclearBanner()" })
table.insert(H, { "\t\telse\n\t\t\tif landed then\n\t\t\t\tcall(\"ShowCancel\")\n\t\t\telse\n\t\t\t\tscheduleLand(now)\n\t\t\tend\n\t\tend\n\telseif kind == \"Done\" then\n\t\twipeAt = nil\n\t\tif landed and not teleportShown then\n\t\t\tcall(\"HideCancel\")\n\t\t\tcall(\"Dry\", 0)\n\t\telseif not teleportShown then\n\t\t\tclearBanner()\n\t\tend\n\telseif kind == \"Gone\" then", "\t\telse\n\t\t\treleaseWipe() -- (audit client_ui_lobby#9) a lime wipe still closing opens again (no teleport screen)\n\t\t\tif landed then\n\t\t\t\tcall(\"ShowCancel\")\n\t\t\telse\n\t\t\t\tscheduleLand(now)\n\t\t\tend\n\t\tend\n\telseif kind == \"Done\" then\n\t\twipeAt = nil\n\t\tif landed and not teleportShown then\n\t\t\tcall(\"HideCancel\")\n\t\t\tcall(\"Dry\", 0)\n\t\telseif not teleportShown then\n\t\t\tclearBanner()\n\t\tend\n\t\t-- (2026-11-12, audit client_ui_lobby#8) the run is over: the next search prepares and wipes again. A given-up\n\t\t-- teleport (a reason) also takes the teleport screen down through its own wipe; a match that goes on (no reason:\n\t\t-- the Studio trip, the teleport itself) keeps it for its arrival.\n\t\tprepared = false\n\t\tlocal current = wipe\n\t\tif current ~= nil and current.CoveredAt == nil then\n\t\t\treleaseWipe()\n\t\tend\n\t\tif teleportShown then\n\t\t\tteleportShown = false\n\t\t\tif out.Reason ~= nil then\n\t\t\t\tteleportCall(\"SetPhase\", \"Failed\", {})\n\t\t\tend\n\t\tend\n\telseif kind == \"TimedOut\" then\n\t\t-- (2026-11-12, audit client_ui_lobby#7) no word from the server in TELEPORTING...: the teleport screen and the\n\t\t-- banner go; the player can search again\n\t\twipeAt = nil\n\t\tprepared = false\n\t\treleaseWipe()\n\t\tif teleportShown then\n\t\t\tteleportShown = false\n\t\t\tteleportCall(\"SetPhase\", \"Failed\", {})\n\t\tend\n\t\tclearBanner()\n\telseif kind == \"LeaveAgain\" then\n\t\t-- (2026-11-12, audit client_ui_lobby#10) the leave was not confirmed (no Idle): sent once more\n\t\tlocal ok, problem = pcall(env.Fire, \"RequestLeaveQueue\", {})\n\t\tif not ok then\n\t\t\twarnOnce(\"FireLeave\", \"RequestLeaveQueue failed: \" .. tostring(problem))\n\t\tend\n\telseif kind == \"Gone\" then" })
table.insert(H, { "\t\tModel.reset(model, env.Clock())\n\t\twipeAt = nil\n\t\twipe = nil\n\t\tprepared = false", "\t\tModel.reset(model, env.Clock())\n\t\twipeAt = nil\n\t\treleaseWipe() -- (audit client_ui_lobby#9) the lime cover still opens\n\t\tprepared = false" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 587261630 or #src ~= 44458 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 478856090 -> 587261630 live=%d bytes=%d", PATH, sum(now), #now)
