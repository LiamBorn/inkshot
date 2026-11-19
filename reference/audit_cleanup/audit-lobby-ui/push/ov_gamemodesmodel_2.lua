local SES = game:GetService("ScriptEditorService")
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController.GamemodesModel"
local inst = resolve(PATH)
assert(inst ~= nil and inst:IsA("LuaSourceContainer"), "missing " .. PATH)
local src = inst.Source
if sum(src) ~= 3736288905 or #src ~= 26668 then return "LIVE CHANGED " .. PATH .. " " .. sum(src) .. " " .. #src end
local H = {}
table.insert(H, { "local function chipOf(queueId: string): string\n\tlocal p = Playlists[queueId]\n\treturn if p.TeamSize == 0 then p.MaxPlayers .. \" players\" else p.TeamSize .. \"v\" .. p.TeamSize\nend", "local function chipOf(queueId: string): string\n\tlocal p = Playlists[queueId]\n\treturn if p.TeamSize == 0 then p.MaxPlayers .. \" players\" else p.TeamSize .. \"v\" .. p.TeamSize\nend\n-- (2026-11-13, overnight decision via the lead) a row's map: its playlist's first map (QueueConfig MapPool), by name\nlocal function mapOf(queueId: string): string\n\tlocal pool = Playlists[queueId].MapPool\n\treturn GamemodesModel.mapName(if type(pool) == \"table\" then pool[1] else nil)\nend\n-- (2026-11-13, overnight decision via the lead) the Ranked lock from its owners: the level RankedConfig.AntiFarm.MinLevel,\n-- and locked whenever ranked can't be queued here (storage off, or no queueable ranked playlist outside Studio)\nlocal RankedConfig = require(game:GetService(\"ReplicatedStorage\").Shared.Config.RankedConfig) :: any\nlocal RANKED_LEVEL: number = RankedConfig.AntiFarm.MinLevel\nlocal function rankedOpen(): boolean\n\tif RankedConfig.Storage.UseDataStores ~= true then\n\t\treturn false\n\tend\n\tfor _, p in Playlists do\n\t\tif p.Ranked == true and p.Queueable == true and p.StudioOnly ~= true then\n\t\t\treturn true\n\t\tend\n\tend\n\treturn false\nend" })
table.insert(H, { "Map = \"Tidewater\", Size = sizeOf(\"QuickFreeForAll\") }),", "Map = mapOf(\"QuickFreeForAll\"), Size = sizeOf(\"QuickFreeForAll\") })," })
table.insert(H, { "Row = \"Reach level 100 to unlock\",\n\t\t\tRule = \"Season 1. Locked until you reach level 100.\", Locked = true }),", "Row = \"Reach level \" .. RANKED_LEVEL .. \" to unlock\",\n\t\t\tRule = \"Season 1. Locked until you reach level \" .. RANKED_LEVEL .. \".\", Locked = not rankedOpen() })," })
table.insert(H, { "\tRankedLevel = 100,", "\tRankedLevel = RANKED_LEVEL, -- (overnight decision) RankedConfig.AntiFarm.MinLevel (was a copied 100)" })
table.insert(H, { "\t\tlocal players = \"Up to 4 players \" .. DOT .. \" bots fill the rest\" .. (if m.Size == 0 then \" \" .. DOT .. \" no parties\" else \"\")", "\t\t-- (overnight decision) \"no parties\" only where the playlist takes no parties (MaxPartySize 1; FFA takes them since 11-08)\n\t\tlocal queueId = GamemodesModel.queueOf(card)\n\t\tlocal playlist = if queueId ~= nil then Playlists[queueId] else nil\n\t\tlocal solo = playlist ~= nil and (playlist.MaxPartySize or 1) <= 1\n\t\tlocal players = \"Up to 4 players \" .. DOT .. \" bots fill the rest\" .. (if solo then \" \" .. DOT .. \" no parties\" else \"\")" })
for i, h in H do
	local a, b = string.find(src, h[1], 1, true)
	assert(a ~= nil, "hunk " .. i .. " not found")
	assert(string.find(src, h[1], b + 1, true) == nil, "hunk " .. i .. " not unique")
	src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, b + 1)
end
if sum(src) ~= 2415938887 or #src ~= 28059 then return "AFTER MISMATCH " .. sum(src) .. " " .. #src end
local fn, err = loadstring(src)
if fn == nil then return "COMPILE " .. tostring(err) end
if string.sub(src, 1, 9) ~= "--!strict" then return "NOT STRICT" end
SES:UpdateSourceAsync(inst, function() return src end)
local now = inst.Source
return string.format("%s 3736288905 -> 2415938887 live=%d bytes=%d", PATH, sum(now), #now)
