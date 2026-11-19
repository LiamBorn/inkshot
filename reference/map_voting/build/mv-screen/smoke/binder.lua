-- mv-screen smoke test (Edit): the dispatcher (fresh code) bound to a non-Archivable clone of
-- Drafts.MapVotingScreen_V2 in ServerStorage; drives every flow with a fake store and a fake server clock, prints
-- Inspect() along the way, destroys the binder and the clone and reports any runtime leftovers.
local SS = game:GetService("ServerStorage")
local SP = game:GetService("StarterPlayer")
local F = loadstring(SS.DevTools.FreshRequire.Source)().new()
local MatchHud = SP.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local Dispatcher = F:Require(MatchHud.Screens.MapVotingScreen)
local Store = F:Require(MatchHud.Store)
local old = SS:FindFirstChild("MapVoteSmoke")
if old then old:Destroy() end
local folder = Instance.new("Folder")
folder.Name = "MapVoteSmoke"
folder.Archivable = false
folder.Parent = SS
local gui = game.StarterGui.UI.Drafts.MapVotingScreen_V2:Clone()
gui.Archivable = false
gui.Parent = folder
local out = {}
local function log(s) table.insert(out, s) end
local ok, err = pcall(function()
	local CTF, TDM, FFA = "TidewaterPlaza:CaptureTheFlag", "TidewaterPlaza:TeamDeathmatch", "TidewaterPlaza:FreeForAll"
	local server = 9000
	local vote = { Options = {
		{ Id = CTF, MapId = "TidewaterPlaza", ModeId = "CaptureTheFlag", DisplayName = "Tidewater Plaza", Votes = 0, Voters = {}, Replay = true },
		{ Id = TDM, MapId = "TidewaterPlaza", ModeId = "TeamDeathmatch", DisplayName = "Tidewater Plaza", Votes = 0, Voters = {} },
		{ Id = FFA, MapId = "TidewaterPlaza", ModeId = "FreeForAll", DisplayName = "Tidewater Plaza", Votes = 0, Voters = {} },
	}, EndsAt = server + 4 }
	local store = Store.new()
	local function push(phase) store:OnRotation({ Phase = phase or "Voting", MapId = "TidewaterPlaza", ModeId = "CaptureTheFlag", Deployed = false, Vote = vote }, 0) end
	push()
	local sent, closed = {}, 0
	local played = {}
	local screen = Dispatcher.new(gui, store, function(id) table.insert(sent, id) end, function() closed += 1 end,
		{ Random = Random.new(3), UserId = 4242, PlaySound = function(cue) table.insert(played, cue) end, LowQuality = function() return false end, BlurParent = folder })
	local clock = 0
	local function step(seconds)
		for _ = 1, math.max(1, math.floor(seconds * 60 + 0.5)) do
			clock += 1 / 60
			server += 1 / 60
			screen:Step({ Now = clock, ServerNow = server })
		end
	end
	local function brief(tag)
		local v = screen:Inspect()
		local cards = {}
		for _, c in v.Cards or {} do
			table.insert(cards, string.format("%s[%s %s vis=%s sc=%.3f splats=%d plus=%s mine=%.2f focus=%.2f dim=%.2f pic=%s]", c.Id, c.Mode, c.Title, tostring(c.Visible), c.Scale, c.Splats, tostring(c.PlusText), c.MineAlpha, c.Focus, c.Dim, string.sub(tostring(c.Picture), 14)))
		end
		log(string.format("%s: %s phase=%s left=%s total=%s mine=%s winner=%s bar=%.2f label=%s blur=%s/%.1f closable=%s keys=%s roulette=%s sprays=%s",
			tag, v.Design, tostring(v.Phase), tostring(v.SecondsLeft), tostring(v.Total), tostring(v.MyVote), tostring(v.Winner), v.BarFrac or -1, v.Label, tostring(v.Blur), v.BlurSize, tostring(v.Closable), tostring(v.Keys), if type(v.Roulette) == "table" then ("hop " .. tostring(v.Roulette.Focus) .. " " .. v.Roulette.Hops) else tostring(v.Roulette), tostring(v.Sprays)))
		log("   " .. table.concat(cards, " "))
	end
	log("default selection: " .. tostring(screen:GetDefaultSelection() and screen:GetDefaultSelection():GetFullName()))
	step(0.3) brief("v0.3")
	step(1.0) brief("v1.3")
	vote.Options[1].Votes = 2 vote.Options[1].Voters = { 11, 12 }
	vote.Options[3].Votes = 1 vote.Options[3].Voters = { 13 }
	push()
	step(0.5) brief("ballots")
	log("press 2: " .. tostring(screen:_press(2)) .. " sent " .. table.concat(sent, ","))
	step(0.2) brief("voted TDM")
	log("press 2 again (hop): " .. tostring(screen:_press(2)) .. " sent " .. #sent)
	log("key 3: " .. tostring(screen:_key(3)) .. " sent " .. table.concat(sent, ","))
	step(0.6) brief("changed to FFA")
	screen:OnVoteAnswer({ Ok = false, OptionId = FFA })
	step(0.6) brief("refused")
	log("close (lobby): " .. tostring(screen:Close()) .. " closed " .. closed)
	step(1.6) brief("locked")
	log("press after lock: " .. tostring(screen:_press(1)))
	vote.Options[2].Votes = 2 vote.Options[2].Voters = { 21, 22 }
	vote.WinnerOptionId = TDM vote.WinnerMapId = "TidewaterPlaza"
	push("Loading")
	step(0.4) brief("roulette")
	step(1.0) brief("revealed")
	local names = {}
	for _, d in gui:GetDescendants() do
		if d:GetAttribute("MapVoteRuntime") == true and not d:IsA("UIScale") then names[d.Name] = (names[d.Name] or 0) + 1 end
	end
	local list = {}
	for n, c in names do table.insert(list, n .. "x" .. c) end
	table.sort(list)
	log("runtime instances: " .. table.concat(list, " "))
	log("sounds: " .. table.concat(played, " "))
	screen:Reset()
	step(0.1)
	screen:Destroy()
	task.wait()
	local left = {}
	for _, d in gui:GetDescendants() do
		if d:GetAttribute("MapVoteRuntime") == true and not d:IsA("UIScale") then table.insert(left, d:GetFullName()) end
	end
	log("left after Destroy: " .. #left .. " " .. table.concat(left, ", "))
	log("blur left: " .. tostring(folder:FindFirstChild("MapVoteBlur")))
end)
folder:Destroy()
log(if ok then "ok" else ("ERROR " .. tostring(err)))
return table.concat(out, "\n")
