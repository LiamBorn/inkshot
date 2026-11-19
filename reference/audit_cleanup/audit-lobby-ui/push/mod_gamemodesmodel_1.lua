local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController.GamemodesModel"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 576749217 or #src ~= 25862 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "local function mode(m: MinimalMode): MinimalMode\n\treturn table.freeze(m)\nend", "local function mode(m: MinimalMode): MinimalMode\n\treturn table.freeze(m)\nend\n\n-- (2026-11-13, audit Modular client_ui_lobby#46) team sizes and the free-for-all lobby size: QueueConfig.Playlists\nlocal Playlists = (require(game:GetService(\"ReplicatedStorage\").Shared.Config.QueueConfig) :: any).Playlists\nlocal function sizeOf(queueId: string): number\n\treturn Playlists[queueId].TeamSize\nend\nlocal function chipOf(queueId: string): string\n\tlocal p = Playlists[queueId]\n\treturn if p.TeamSize == 0 then p.MaxPlayers .. \" players\" else p.TeamSize .. \"v\" .. p.TeamSize\nend" })
table.insert(H, { "Icon = \"flag\", Chip = \"4v4\",", "Icon = \"flag\", Chip = chipOf(\"QuickCaptureTheFlag\")," })
table.insert(H, { "Map = \"Tidewater\", Size = 4 }),\n\t\tmode({ Card = \"TeamDeathmatchCard\"", "Map = \"Tidewater\", Size = sizeOf(\"QuickCaptureTheFlag\") }),\n\t\tmode({ Card = \"TeamDeathmatchCard\"" })
table.insert(H, { "Icon = \"users\", Chip = \"4v4\",", "Icon = \"users\", Chip = chipOf(\"QuickTeamDeathmatch\")," })
table.insert(H, { "Map = \"Tidewater\", Size = 4 }),\n\t\tmode({ Card = \"FreeForAllCard\"", "Map = \"Tidewater\", Size = sizeOf(\"QuickTeamDeathmatch\") }),\n\t\tmode({ Card = \"FreeForAllCard\"" })
table.insert(H, { "Icon = \"target\", Chip = \"8 players\",", "Icon = \"target\", Chip = chipOf(\"QuickFreeForAll\")," })
table.insert(H, { "Map = \"Tidewater\", Size = 0 }),", "Map = \"Tidewater\", Size = sizeOf(\"QuickFreeForAll\") })," })
table.insert(H, { "Map = \"Starter Arena 1v1\", Size = 1 }),", "Map = \"Starter Arena 1v1\", Size = sizeOf(\"Duels1v1\") })," })
table.insert(H, { "Map = \"Starter Arena 2v2\", Size = 2 }),", "Map = \"Starter Arena 2v2\", Size = sizeOf(\"Duels2v2\") })," })
table.insert(H, { "Map = \"Starter Arena 3v3\", Size = 3 }),", "Map = \"Starter Arena 3v3\", Size = sizeOf(\"Duels3v3\") })," })
table.insert(H, { "Map = \"Starter Arena 4v4\", Size = 4 }),", "Map = \"Starter Arena 4v4\", Size = sizeOf(\"Duels4v4\") })," })
table.insert(H, { "\t\tlocal teams = if m.Size == 0 then \"No teams \" .. DOT .. \" 8 players\" else (\"%d v %d\"):format(m.Size :: number, m.Size :: number)", "\t\t-- (audit Modular client_ui_lobby#46) the free-for-all lobby size from its playlist\n\t\tlocal teams = if m.Size == 0 then \"No teams \" .. DOT .. \" \" .. chipOf(\"QuickFreeForAll\") else (\"%d v %d\"):format(m.Size :: number, m.Size :: number)" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 3736288905 or #src ~= 26668 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 576749217 -> 3736288905 live=%d bytes=%d", PATH, sum(now), #now)
