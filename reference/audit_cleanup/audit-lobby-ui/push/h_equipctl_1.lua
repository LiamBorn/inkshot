local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 3845528662 or #src ~= 64909 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "EquipController.AutoDeployDelay = 0.6 -- (2026-10-17, LoadoutSelect D4 A) the join screen deploys this long after its last pick\n", "EquipController.AutoDeployDelay = 0.6 -- (2026-10-17, LoadoutSelect D4 A) the join screen deploys this long after its last pick\n-- (2026-11-12, audit client_ui_meta#12) the most a spawn waits for picks still held by the rate limits (they go first)\nEquipController.SpawnWait = 2\n" })
table.insert(H, { "\t\tfinishClose(s)\n\t\tif reason == \"Spawn\" and s.Actions ~= nil and s.Actions.Spawn ~= nil then\n\t\t\ttask.spawn(s.Actions.Spawn :: () -> ())\n\t\tend\n\t\treturn\n\tend", "\t\tfinishClose(s)\n\t\tif reason == \"Spawn\" and s.Actions ~= nil and s.Actions.Spawn ~= nil then\n\t\t\tspawnAfterSends(out, s.Actions.Spawn :: () -> ()) -- (audit client_ui_meta#12)\n\t\tend\n\t\treturn\n\tend" })
table.insert(H, { "\tfinishClose(s)\n\tif reason == \"Spawn\" and s.Actions ~= nil and s.Actions.Spawn ~= nil then\n\t\ttask.spawn(s.Actions.Spawn :: () -> ())\n\tend\nend", "\tfinishClose(s)\n\tif reason == \"Spawn\" and s.Actions ~= nil and s.Actions.Spawn ~= nil then\n\t\tspawnAfterSends(out, s.Actions.Spawn :: () -> ()) -- (audit client_ui_meta#12)\n\tend\nend" })
table.insert(H, { "lock = function(reason: string)", "-- (2026-11-12, audit client_ui_meta#12) the deploy goes once the picks have left: a player who picks faster than the\n-- rate limits had the equip sent after the deploy (the server spawned the previous loadout). onStep keeps sending as\n-- the buckets refill; at most SpawnWait s.\nlocal function spawnAfterSends(out: EquipSender.Sender?, spawn: () -> ())\n\ttask.spawn(function()\n\t\tlocal until_ = now() + EquipController.SpawnWait\n\t\twhile out ~= nil and out:Pending() > 0 and now() < until_ do\n\t\t\ttask.wait()\n\t\tend\n\t\tspawn()\n\tend)\nend\n\nlock = function(reason: string)" })
table.insert(H, { "\t\tUiFx.PlaySound(UiFx.Sounds.Error)\n\tend\nend\n\n------------------------------------------------------------------------------------------------\n-- Dev bridge (Studio)", "\t\tUiFx.PlaySound(UiFx.Sounds.Error)\n\telse\n\t\t-- (2026-11-12, audit client_ui_meta#10) the refusal came after the lock (the frame had already closed, so the\n\t\t-- player spawned with another loadout than the one on screen, unwarned): the HUD's notice pill says so\n\t\tlocal okUi, ui = pcall(function(): any\n\t\t\treturn require(Controllers:FindFirstChild(\"UIController\") :: ModuleScript)\n\t\tend)\n\t\tif okUi and type(ui) == \"table\" and type(ui.ShowCallout) == \"function\" then\n\t\t\tpcall(ui.ShowCallout, ui, \"Toast\", {\n\t\t\t\tText = if info.Action == \"Equip\" then \"Loadout not applied - you spawn with your saved one\" else \"Loadout not saved\",\n\t\t\t})\n\t\tend\n\t\tUiFx.PlaySound(UiFx.Sounds.Error)\n\tend\nend\n\n------------------------------------------------------------------------------------------------\n-- Dev bridge (Studio)" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 644555213 or #src ~= 66309 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 3845528662 -> 644555213 live=%d bytes=%d", PATH, sum(now), #now)
