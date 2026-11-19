-- mv-screen: the pure modules (VoteModel after-source, VoterField) as temporary non-Archivable copies in ServerStorage,
-- loaded with FreshRequire and poked; the folder is destroyed at the end (nothing else changes)
local Http = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local SS = game:GetService("ServerStorage")
local old = SS:FindFirstChild("MapVoteSmoke")
if old then old:Destroy() end
local folder = Instance.new("Folder")
folder.Name = "MapVoteSmoke"
folder.Archivable = false
folder.Parent = SS
local function module(name, file)
	local src = Http:GetAsync("http://127.0.0.1:8896/" .. file .. "?t=" .. tostring(os.clock()), true)
	local m = Instance.new("ModuleScript")
	m.Name = name
	m.Archivable = false
	m.Parent = folder
	SES:UpdateSourceAsync(m, function() return src end)
	return m
end
local out = {}
local ok, err = pcall(function()
	local F = loadstring(SS.DevTools.FreshRequire.Source)().new()
	local VoteModel = F:Require(module("VoteModel", "after/VoteModel.lua"))
	local VoterField = F:Require(module("VoterField", "code/VoterField.lua"))
	local CTF, TDM, FFA = "TidewaterPlaza:CaptureTheFlag", "TidewaterPlaza:TeamDeathmatch", "TidewaterPlaza:FreeForAll"
	local vote = { Options = {
		{ Id = CTF, MapId = "TidewaterPlaza", ModeId = "CaptureTheFlag", DisplayName = "Tidewater Plaza", Votes = 2, Voters = { 1, 2 }, Replay = true },
		{ Id = TDM, MapId = "TidewaterPlaza", ModeId = "TeamDeathmatch", DisplayName = "Tidewater Plaza", Votes = 1, Voters = { 3 } },
		{ Id = FFA, MapId = "TidewaterPlaza", ModeId = "FreeForAll", DisplayName = "Tidewater Plaza", Votes = 0, Voters = {} },
	}, EndsAt = 110, MyVote = TDM }
	local view = VoteModel.buildModes(vote, 105, nil)
	table.insert(out, "view " .. view.Phase .. " " .. view.SecondsLeft .. " mine " .. tostring(view.MyVote) .. " modes " .. view.Options[1].Mode .. "/" .. view.Options[2].Mode .. "/" .. view.Options[3].Mode .. " replay " .. tostring(view.Options[1].Replay))
	table.insert(out, "old V1 build still works: " .. tostring(VoteModel.build({ Options = { { MapId = "A", DisplayName = "Alpha", Votes = 1 } }, EndsAt = 110 }, 100, nil).Options[1].Name))
	local hops = VoteModel.rouletteHops()
	local parts = {}
	for _, h in hops do table.insert(parts, string.format("%.3f", h)) end
	table.insert(out, "hops " .. #hops .. ": " .. table.concat(parts, " "))
	table.insert(out, "TurfWar " .. VoteModel.modeShort("TurfWar") .. " KOTH " .. VoteModel.modeShort("KingOfTheHill") .. " picture " .. tostring(VoteModel.mapPicture("TidewaterPlaza", "CaptureTheFlag")) .. " voteSeconds " .. VoteModel.voteSeconds())
	local f = VoterField.new({ Cards = 3, Random = Random.new(1) })
	local events = f:Sync({ { 1, 2, 3, 4, 5, 6 }, { 7 }, {} })
	for _ = 1, 300 do f:Step(1 / 60) end
	local s = {}
	for _, v in f:List() do table.insert(s, string.format("%d@%d:%.0f,%.0f x%.2f", v.UserId, v.Card, v.X, v.Y, v.Scale)) end
	table.insert(out, "field events " .. #events .. ": " .. table.concat(s, " "))
	local moved = f:Sync({ { 1, 2, 3, 4, 5 }, { 7, 6 }, {} })
	table.insert(out, "moved " .. moved[1].Kind .. " " .. moved[1].UserId .. " from " .. tostring(moved[1].From))
end)
folder:Destroy()
table.insert(out, if ok then "ok" else ("ERROR " .. tostring(err)))
return table.concat(out, "\n")
