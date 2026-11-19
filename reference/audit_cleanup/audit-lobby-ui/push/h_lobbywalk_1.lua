local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.LobbyWalk"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 387180914 or #src ~= 56836 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "\tSpectateAttribute = \"AdminSpectate\", -- Player attribute (CameraController.AdminSpectate): its camera has the lobby\n})", "\tSpectateAttribute = \"AdminSpectate\", -- Player attribute (CameraController.AdminSpectate): its camera has the lobby\n\t-- (2026-11-12, audit client_ui_lobby#2) a walker whose display puppet failed is tried again after PuppetRetry\n\t-- seconds, at most PuppetTries times (a new look or combatant tries at once); one warning per walker\n\tPuppetRetry = 2,\n\tPuppetTries = 5,\n})" })
table.insert(H, { "\tPrepared: boolean,\n\tConnections: { RBXScriptConnection },\n}", "\tPrepared: boolean,\n\tConnections: { RBXScriptConnection },\n\tPuppetFails: number, -- (audit client_ui_lobby#2) failed builds in a row\n\tPuppetRetryAt: number, -- os.clock() before which resolve() does not build again\n\tPuppetWarned: boolean,\n}" })
table.insert(H, { "-- Whether the player with `userId` wears a title (TitleController draws that over their walker instead).", "-- (2026-11-12, audit client_ui_lobby#2) a failed display puppet is remembered on its walker: resolve() builds again\n-- only after T.PuppetRetry seconds and at most T.PuppetTries times (it used to rebuild and warn every frame for ever).\nfunction LobbyWalk.mayBuildPuppet(entry: any, now: number): boolean\n\treturn entry.Puppet == nil and entry.PuppetFails < T.PuppetTries and now >= entry.PuppetRetryAt\nend\n\n-- Notes a failed build on the walker; true the first time (the one warning).\nfunction LobbyWalk.notePuppetFailure(entry: any, now: number): boolean\n\tentry.PuppetFails += 1\n\tentry.PuppetRetryAt = now + T.PuppetRetry\n\tlocal first = not entry.PuppetWarned\n\tentry.PuppetWarned = true\n\treturn first\nend\n\n-- Whether the player with `userId` wears a title (TitleController draws that over their walker instead)." })
table.insert(H, { "\t\tif ok then\n\t\t\tentry.Puppet = result\n\t\t\tentry.PuppetKey = lookKey(entry)\n\t\t\tsetState(entry)\n\t\telse\n\t\t\twarn(\"[LobbyWalk] display puppet failed: \" .. tostring(result))\n\t\tend", "\t\tif ok and result ~= nil then\n\t\t\tentry.Puppet = result\n\t\t\tentry.PuppetKey = lookKey(entry)\n\t\t\tentry.PuppetFails = 0\n\t\t\tsetState(entry)\n\t\telseif LobbyWalk.notePuppetFailure(entry, os.clock()) then\n\t\t\twarn(\"[LobbyWalk] display puppet failed: \" .. tostring(result))\n\t\tend" })
table.insert(H, { "\t\tif entry.Root ~= nil then\n\t\t\tif entry.Puppet == nil then\n\t\t\t\tbuildPuppet(entry)\n\t\t\tend", "\t\tif entry.Root ~= nil then\n\t\t\tif LobbyWalk.mayBuildPuppet(entry, os.clock()) then\n\t\t\t\tbuildPuppet(entry)\n\t\t\tend" })
table.insert(H, { "\t\t\tPrepared = false,\n\t\t\tConnections = {},\n\t\t}", "\t\t\tPrepared = false,\n\t\t\tConnections = {},\n\t\t\tPuppetFails = 0,\n\t\t\tPuppetRetryAt = 0,\n\t\t\tPuppetWarned = false,\n\t\t}" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 4138629143 or #src ~= 58162 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 387180914 -> 4138629143 live=%d bytes=%d", PATH, sum(now), #now)
