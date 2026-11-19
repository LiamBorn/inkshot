local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchmakingController"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 587261630 or #src ~= 44458 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "local lastPublic = \"\"\n", "local lastPublic: { State: any, QueueId: any, StartedAt: any, Reason: any }? = nil -- the last state published\n" })
table.insert(H, { "\tlocal state = Model.public(model)\n\tlocal key = string.format(\"%s|%s|%s|%s\", state.State, tostring(state.QueueId), tostring(state.StartedAt), tostring(state.Reason))\n\tif key == lastPublic then\n\t\treturn\n\tend\n\tlastPublic = key\n\tMatchmakingController.StateChanged:Fire(state)", "\t-- (2026-11-12, audit client_ui_lobby#29) field by field: no table or string built per frame while nothing changed\n\t-- (the step runs for the whole session, match servers too)\n\tlocal last = lastPublic\n\tif last ~= nil and last.State == model.State and last.QueueId == model.QueueId and last.StartedAt == model.StartedAt\n\t\tand last.Reason == model.Reason then\n\t\treturn\n\tend\n\tlastPublic = { State = model.State, QueueId = model.QueueId, StartedAt = model.StartedAt, Reason = model.Reason }\n\tMatchmakingController.StateChanged:Fire(Model.public(model))" })
table.insert(H, { "\ttable.clear(menusUp)\n\tlastPublic = \"\"\n", "\ttable.clear(menusUp)\n\tlastPublic = nil\n" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 4105396933 or #src ~= 44825 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 587261630 -> 4105396933 live=%d bytes=%d", PATH, sum(now), #now)
