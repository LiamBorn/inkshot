--!strict
--[[
	Hud/MapVotingScreenV2 (Map Voting build, mv-screen, 2026-10-22; reference/map_voting/PLAN.md §7–§14, build/CONTRACT.md
	"The screen", record build/mv-screen/CHANGES.md): the InkShot vote's binder (MapVotingScreenV2, picked by the
	MapVotingScreen dispatcher) on a non-Archivable clone of the new template (StarterGui.UI.MapVotingScreen once its
	Version is "InkShotVote", else Drafts.MapVotingScreen_V2), parked in a non-Archivable ServerStorage folder (Edit mode:
	nothing is drawn, nothing stays). The binder's clock only moves with Step and the server clock is passed in, so every
	check is deterministic. Every card votes its option Id; a change; your own card again (a hop, nothing sent); a locked
	press sends nothing (UiError); keys 1–3; close only in the lobby; the default selection; a refused vote reverts; the
	roulette lands on WinnerOptionId; crowd sizes and "+N"; the picture from MapPictures; 2 and 4 options; the blur;
	Inspect's fields; Reset / Destroy leave nothing; the template's anchors.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local MatchHudFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local Dispatcher = require(MatchHudFolder.Screens.MapVotingScreen) :: any
local BinderV2 = require(MatchHudFolder.Screens.MapVotingScreenV2) :: any
local Store = require(MatchHudFolder.Store)

local FOLDER = "MapVotingScreenV2Spec"
local MAP = "TidewaterPlaza"
local CTF, TDM, FFA = "TidewaterPlaza:CaptureTheFlag", "TidewaterPlaza:TeamDeathmatch", "TidewaterPlaza:FreeForAll"
local ME = 4242
local SERVER = 5000 -- the fake server clock the specs start at

local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local live = ui:FindFirstChild("MapVotingScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "InkShotVote" then
		return live
	end
	local drafts = ui:FindFirstChild("Drafts")
	local draft = if drafts ~= nil then drafts:FindFirstChild("MapVotingScreen_V2") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

-- Today's Group 333 screen: parked at the swap, the live one until then.
local function group333(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local drafts = ui:FindFirstChild("Drafts")
	local parked = if drafts ~= nil then drafts:FindFirstChild("MapVotingScreen_Group333") else nil
	if parked ~= nil and parked:IsA("ScreenGui") then
		return parked
	end
	local live = ui:FindFirstChild("MapVotingScreen")
	return if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Figma") == "Group 333 (326:6290)" then live else nil
end

local function option(id: string, modeId: string, votes: number, voters: { number }, replay: boolean?): any
	return { Id = id, MapId = MAP, ModeId = modeId, DisplayName = "Tidewater Plaza", Votes = votes, Voters = voters, Replay = replay == true }
end

-- A vote ending `endsIn` s after SERVER: CTF (REPLAY!) · TDM · FFA, nobody voted.
local function voteOf(endsIn: number?, overrides: { [string]: any }?): any
	local vote: { [string]: any } = {
		Options = {
			option(CTF, "CaptureTheFlag", 0, {}, true),
			option(TDM, "TeamDeathmatch", 0, {}),
			option(FFA, "FreeForAll", 0, {}),
		},
		EndsAt = SERVER + (endsIn or 8),
	}
	for key, value in overrides or {} do
		vote[key] = value
	end
	return vote
end

type Rig = {
	Screen: any,
	Gui: ScreenGui,
	Store: any,
	Vote: any,
	Sent: { string },
	Closed: { boolean },
	Folder: Folder,
	Clock: number,
	Server: number,
	Deployed: boolean,
	Source: string?,
}

local function push(r: Rig, phase: string?)
	r.Store:OnRotation({ Phase = phase or "Voting", MapId = MAP, ModeId = "CaptureTheFlag", Deployed = r.Deployed, Vote = r.Vote, Source = r.Source } :: any, 0)
end

local function rig(vote: any, deployed: boolean?, options: { [string]: any }?, source: string?): Rig
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Archivable = false
	folder.Parent = ServerStorage
	local gui = (template() :: ScreenGui):Clone()
	gui.Archivable = false
	gui.Parent = folder
	local r: Rig = {
		Screen = nil,
		Gui = gui,
		Store = Store.new(),
		Vote = vote,
		Sent = {},
		Closed = {},
		Folder = folder,
		Clock = 0,
		Server = SERVER,
		Deployed = deployed ~= false,
		Source = source,
	}
	push(r)
	local opts: { [string]: any } = { Random = Random.new(22), UserId = ME, PlaySound = function() end, LowQuality = function()
		return false
	end }
	for key, value in options or {} do
		opts[key] = value
	end
	r.Screen = Dispatcher.new(gui, r.Store, function(id: string)
		table.insert(r.Sent, id)
	end, function()
		table.insert(r.Closed, true)
	end, opts)
	return r
end

-- `seconds` of frames (1/60 s) on the binder's clock; the server clock moves along.
local function step(r: Rig, seconds: number)
	for _ = 1, math.max(1, math.floor(seconds * 60 + 0.5)) do
		r.Clock += 1 / 60
		r.Server += 1 / 60
		r.Screen:Step({ Now = r.Clock, ServerNow = r.Server })
	end
end

local function done(r: Rig)
	r.Screen:Destroy()
	r.Folder:Destroy()
end

local function card(r: Rig, index: number): any
	return r.Screen:Inspect().Cards[index]
end

local function last(list: { string }): string?
	return list[#list]
end

local function has(list: { string }, value: string): boolean
	return table.find(list, value) ~= nil
end

return function(t: TestKit.Context)
	if template() == nil then
		t.skip("Hud/MapVotingScreenV2 (the InkShot vote template is not in this place)", function() end)
		return
	end
	t.afterEach(function()
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
	end)

	t.describe("dispatcher", function()
		t.it("binds the InkShot vote with V2 and anything else with V1", function()
			local v2 = template() :: ScreenGui
			t.expect(Dispatcher.designOf(v2)).toBe("V2")
			t.expect(Dispatcher.moduleFor(v2).Name).toBe("MapVotingScreenV2")
			local old = group333()
			if old ~= nil then
				t.expect(Dispatcher.designOf(old)).toBe("V1")
				t.expect(Dispatcher.moduleFor(old).Name).toBe("MapVotingScreenV1")
			end
			t.expect(Dispatcher.designOf(nil)).toBe("V1")
			local bare = Instance.new("ScreenGui")
			bare:SetAttribute("Version", "InkShotVote") -- the mark without the cards: not the new design
			t.expect(Dispatcher.designOf(bare)).toBe("V1")
			bare:Destroy()
			t.expect(type(Dispatcher.blockedRects)).toBe("function") -- V1's statics stay reachable
			t.expect(BinderV2.Design).toBe("V2")
		end)
	end)

	t.describe("buttons", function()
		t.it("votes each card's option Id, changes the vote, and hops your splat on your own card", function()
			local r = rig(voteOf())
			step(r, 1.2)
			for index, id in { CTF, TDM, FFA } do
				t.expect(r.Screen:_press(index)).toBe(true)
				t.expect(last(r.Sent)).toBe(id)
				t.expect(r.Screen:Inspect().MyVote).toBe(id) -- shown at once (B3)
				step(r, 0.1)
				t.expect(card(r, index).Mine).toBe(true)
			end
			t.expect(r.Sent).toEqual({ CTF, TDM, FFA })
			t.expect(has(r.Screen:Inspect().Sounds, "UiConfirm")).toBe(true)
			-- your own card again: nothing sent, your splat hops (B3b)
			t.expect(r.Screen:_press(3)).toBe(true)
			t.expect(#r.Sent).toBe(3)
			t.expect(last(r.Screen:Inspect().Sounds)).toBe("UiDrip")
			local voter = r.Screen._field:Get(ME)
			t.expect(voter ~= nil and voter.HopAt ~= nil).toBe(true)
			-- Click (DevBridge VoteClick) takes an option Id, or a MapId (the first card on that map)
			t.expect(r.Screen:Click(TDM)).toBe(true)
			t.expect(last(r.Sent)).toBe(TDM)
			t.expect(r.Screen:Click("Nowhere")).toBe(false)
			done(r)
		end)

		t.it("sends nothing after the lock: a press plays UiError and the keys stop", function()
			local r = rig(voteOf(0.5))
			step(r, 1.2)
			local view = r.Screen:Inspect()
			t.expect(view.Phase).toBe("Locked")
			t.expect(r.Screen:_press(1)).toBe(false)
			t.expect(#r.Sent).toBe(0)
			t.expect(last(r.Screen:Inspect().Sounds)).toBe("UiError")
			t.expect(r.Screen:_key(2)).toBe(false)
			t.expect(#r.Sent).toBe(0)
			t.expect(r.Screen:Inspect().Keys).toBe(false)
			done(r)
		end)

		t.it("votes with the keys 1-3 (4 is no card with three options)", function()
			local r = rig(voteOf())
			step(r, 0.2) -- the keys work from the start
			t.expect(r.Screen:Inspect().Keys).toBe(true)
			t.expect(r.Screen:_key(1)).toBe(true)
			t.expect(r.Screen:_key(3)).toBe(true)
			t.expect(r.Screen:_key(4)).toBe(false)
			t.expect(r.Screen:_key(2)).toBe(true)
			t.expect(r.Sent).toEqual({ CTF, FFA, TDM })
			done(r)
		end)

		t.it("closes only in the lobby: Esc / B / a tap outside (not deployed, not a match server)", function()
			local deployed = rig(voteOf(), true)
			step(deployed, 0.5)
			t.expect(deployed.Screen:Close()).toBe(false)
			t.expect(deployed.Screen:_key("Back")).toBe(false)
			t.expect(deployed.Screen:_outside()).toBe(false)
			t.expect(#deployed.Closed).toBe(0)
			t.expect(deployed.Screen:Inspect().Closable).toBe(false)
			done(deployed)
			local lobby = rig(voteOf(), false)
			step(lobby, 0.5)
			t.expect(lobby.Screen:Inspect().Closable).toBe(true)
			t.expect(lobby.Screen:_key("Back")).toBe(true)
			t.expect(#lobby.Closed).toBe(1)
			t.expect(lobby.Screen:_outside()).toBe(true)
			t.expect(#lobby.Closed).toBe(2)
			t.expect(has(lobby.Screen:Inspect().Sounds, "UiBack")).toBe(true)
			done(lobby)
			local match = rig(voteOf(), false, nil, "Match")
			step(match, 0.5)
			t.expect(match.Screen:Close()).toBe(false)
			t.expect(#match.Closed).toBe(0)
			done(match)
		end)

		t.it("starts the gamepad on your vote's card, else the middle card (the first of two)", function()
			local mine = rig(voteOf(nil, { MyVote = FFA }))
			t.expect(mine.Screen:GetDefaultSelection()).toBe(mine.Screen._cards[3].Pick)
			done(mine)
			local none = rig(voteOf())
			t.expect(none.Screen:GetDefaultSelection()).toBe(none.Screen._cards[2].Pick)
			done(none)
			local two = voteOf()
			table.remove(two.Options, 3)
			local pair = rig(two)
			step(pair, 0.2)
			t.expect(pair.Screen:GetDefaultSelection()).toBe(pair.Screen._cards[1].Pick)
			done(pair)
		end)

		t.it("puts a refused vote back (Notify MapVote Ok = false): your splat returns, UiError", function()
			local vote = voteOf(nil, { MyVote = CTF })
			vote.Options[1] = option(CTF, "CaptureTheFlag", 1, { ME }, true)
			local r = rig(vote)
			step(r, 1.2)
			t.expect(r.Screen._field:Get(ME).Card).toBe(1)
			r.Screen:_press(2)
			step(r, 0.1)
			t.expect(r.Screen:Inspect().MyVote).toBe(TDM)
			t.expect(r.Screen._field:Get(ME).Card).toBe(2) -- on its way
			r.Screen:OnVoteAnswer({ Ok = false, Reason = "Cooldown", OptionId = TDM })
			local view = r.Screen:Inspect()
			t.expect(view.MyVote).toBe(CTF)
			t.expect(view.Pending).toBeNil()
			t.expect(last(view.Sounds)).toBe("UiError")
			step(r, 0.6)
			t.expect(r.Screen._field:Get(ME).Card).toBe(1)
			t.expect(card(r, 1).Mine).toBe(true)
			t.expect(card(r, 2).Mine).toBe(false)
			-- a first vote refused: the splat dries away
			r.Screen:OnVoteAnswer({ Ok = true }) -- an accepted answer changes nothing
			t.expect(r.Screen:Inspect().MyVote).toBe(CTF)
			done(r)
			local fresh = rig(voteOf())
			step(fresh, 1.2)
			fresh.Screen:_press(3)
			step(fresh, 0.1)
			t.expect(fresh.Screen._field:Get(ME).Card).toBe(3)
			fresh.Screen:OnVoteAnswer({ Ok = false, OptionId = FFA })
			step(fresh, 0.1)
			t.expect(fresh.Screen._field:Get(ME).LeftAt ~= nil).toBe(true)
			t.expect(fresh.Screen:Inspect().MyVote).toBeNil()
			done(fresh)
		end)
	end)

	t.describe("lock and reveal", function()
		t.it("hops the roulette between the tied cards and lands on WinnerOptionId", function()
			local vote = voteOf(1)
			vote.Options[1] = option(CTF, "CaptureTheFlag", 2, { 11, 12 }, true)
			vote.Options[3] = option(FFA, "FreeForAll", 2, { 13, 14 })
			local r = rig(vote)
			step(r, 1.5)
			t.expect(r.Screen:Inspect().Phase).toBe("Locked")
			vote.WinnerOptionId = FFA
			vote.WinnerMapId = MAP
			push(r, "Loading")
			local seen: { [string]: boolean } = {}
			local focusAtEnd: string? = nil
			local hops = 0
			for _ = 1, 80 do
				step(r, 1 / 60)
				local roulette = r.Screen:Inspect().Roulette
				if roulette ~= false and roulette.Active then
					t.expect(roulette.Candidates).toEqual({ CTF, FFA })
					seen[roulette.Focus] = true
					focusAtEnd = roulette.Focus
					hops = roulette.Hops
					t.expect(r.Screen:Inspect().Phase).toBe("Locked")
				end
			end
			t.expect(seen[CTF] and seen[FFA]).toBe(true)
			t.expect(seen[TDM]).toBeNil()
			t.expect(focusAtEnd).toBe(FFA)
			t.expect(hops).toBe(8)
			local view = r.Screen:Inspect()
			t.expect(view.Phase).toBe("Revealed")
			t.expect(view.Winner).toBe(FFA)
			t.expect(view.Label).toBe("NEXT!")
			t.expect(view.Roulette.Active).toBe(false)
			t.expect(has(view.Sounds, "UiVoteLock")).toBe(true)
			step(r, 0.5)
			t.expect(card(r, 3).Scale > 1.05).toBe(true) -- R3: the winner grows
			t.expect(card(r, 1).Dim > 0.5).toBe(true) -- R4: the others dim
			done(r)
		end)

		t.it("reveals a clear winner at once and rolls over every card when nobody voted", function()
			local vote = voteOf(1)
			vote.Options[2] = option(TDM, "TeamDeathmatch", 3, { 21, 22, 23 })
			local r = rig(vote)
			step(r, 1.3)
			vote.WinnerOptionId = TDM
			push(r, "Loading")
			step(r, 0.2)
			local view = r.Screen:Inspect()
			t.expect(view.Roulette).toBe(false)
			t.expect(view.Phase).toBe("Revealed")
			t.expect(view.Winner).toBe(TDM)
			done(r)
			local empty = voteOf(1)
			local n = rig(empty)
			step(n, 1.3)
			empty.WinnerOptionId = CTF
			push(n, "Loading")
			step(n, 0.3)
			t.expect(n.Screen:Inspect().Roulette.Candidates).toEqual({ CTF, TDM, FFA })
			step(n, 1.2)
			t.expect(n.Screen:Inspect().Winner).toBe(CTF)
			t.expect(n.Screen:Inspect().Phase).toBe("Revealed")
			done(n)
		end)
	end)

	t.describe("voters", function()
		t.it("shrinks a crowd (6 at 0.86, 9 at 0.74) and folds 14 into 11 splats and \"+3\"", function()
			local voters: { number } = {}
			for userId = 101, 106 do
				table.insert(voters, userId)
			end
			local vote = voteOf(9)
			vote.Options[1] = option(CTF, "CaptureTheFlag", #voters, voters, true)
			local r = rig(vote)
			step(r, 1.5)
			t.expect(card(r, 1).Splats).toBe(6)
			t.expect(card(r, 1).SplatScale).toBe(0.86)
			for userId = 107, 109 do
				table.insert(voters, userId)
			end
			vote.Options[1] = option(CTF, "CaptureTheFlag", #voters, table.clone(voters), true)
			push(r)
			step(r, 0.5)
			t.expect(card(r, 1).Splats).toBe(9)
			t.expect(card(r, 1).SplatScale).toBe(0.74)
			for userId = 110, 114 do
				table.insert(voters, userId)
			end
			vote.Options[1] = option(CTF, "CaptureTheFlag", #voters, table.clone(voters), true)
			push(r)
			step(r, 0.6)
			t.expect(card(r, 1).Splats).toBe(11)
			t.expect(card(r, 1).Plus).toBe(3)
			t.expect(card(r, 1).PlusText).toBe("+3")
			t.expect(r.Gui:FindFirstChild("Plus", true) ~= nil).toBe(true)
			t.expect(r.Gui:FindFirstChild("Voter_101", true) ~= nil).toBe(true)
			-- your vote on the crowded card always shows
			r.Screen:_press(1)
			step(r, 0.3)
			t.expect(table.find(card(r, 1).Voters, ME) ~= nil).toBe(true)
			t.expect(card(r, 1).Splats).toBe(11)
			t.expect(card(r, 1).PlusText).toBe("+4")
			done(r)
		end)

		t.it("plays a quiet UiSplatIn for other players' ballots (at most one per 0.15 s)", function()
			local played: { { any } } = {}
			local vote = voteOf()
			local r = rig(vote, true, { PlaySound = function(cue: string, volume: number?)
				table.insert(played, { cue, volume })
			end })
			step(r, 1.2)
			vote.Options[2] = option(TDM, "TeamDeathmatch", 2, { 31, 32 })
			push(r)
			step(r, 1 / 60)
			local splatIns = 0
			for _, entry in played do
				if entry[1] == "UiSplatIn" then
					splatIns += 1
					t.expect(entry[2] ~= nil and entry[2] < 1).toBe(true)
				end
			end
			t.expect(splatIns).toBe(1)
			done(r)
		end)
	end)

	t.describe("cards", function()
		t.it("shows each card's map picture (MapPictures), map name, mode tag and REPLAY!; no picture = the card's face", function()
			local pictures = {
				For = function(_mapId: string?, modeId: string?): string?
					return if modeId == "TeamDeathmatch" then "rbxassetid://777" else nil
				end,
			}
			local r = rig(voteOf(), true, { Pictures = pictures })
			step(r, 1.5)
			t.expect(card(r, 2).Picture).toBe("rbxassetid://777")
			t.expect(card(r, 2).PictureShown).toBe(true)
			-- (the lead, 2026-10-22) no picture for a map: the Picture hides (the template's Tidewater stand-in would name
			-- the wrong map) and the card's own face gradient shows under the grain / shade / halftone
			t.expect(card(r, 1).Picture).toBeNil()
			t.expect(card(r, 1).PictureShown).toBe(false)
			t.expect(((r.Gui :: any).Screen.Board.Cards.Card1.Clip.Picture :: ImageLabel).Visible).toBe(false)
			t.expect(((r.Gui :: any).Screen.Board.Cards.Card2.Clip.Picture :: ImageLabel).Visible).toBe(true)
			t.expect(card(r, 1).Title).toBe("Tidewater Plaza")
			t.expect(card(r, 1).Mode).toBe("CTF")
			t.expect(card(r, 2).Mode).toBe("TDM")
			t.expect(card(r, 3).Mode).toBe("FFA")
			t.expect(card(r, 1).ReplayShown).toBe(true)
			t.expect(card(r, 2).ReplayShown).toBe(false)
			done(r)
			local module = ReplicatedStorage.Shared.Config:FindFirstChild("MapPictures")
			if module ~= nil and module:IsA("ModuleScript") then
				local MapPictures = require(module) :: any
				local real = rig(voteOf())
				step(real, 1)
				t.expect(card(real, 3).Picture).toBe(MapPictures.For(MAP, "FreeForAll"))
				done(real)
				-- a vote map without pictures yet (TestingMap today): a neutral card, never a blank or another map's
				if MapPictures.For("TestingMap", "FreeForAll") == nil then
					local vote = voteOf()
					vote.Options[3] = { Id = "TestingMap:FreeForAll", MapId = "TestingMap", ModeId = "FreeForAll", DisplayName = "Testing Map", Votes = 0, Voters = {} }
					local testing = rig(vote)
					step(testing, 1)
					t.expect(card(testing, 3).Title).toBe("Testing Map")
					t.expect(card(testing, 3).Mode).toBe("FFA")
					t.expect(card(testing, 3).Picture).toBeNil()
					t.expect(card(testing, 3).PictureShown).toBe(false)
					done(testing)
				end
			end
		end)

		t.it("re-keys a card an admin pin swaps mid-vote: it lands again, its ballots dry away, the others' voters stay put", function()
			local vote = voteOf(8)
			vote.Options[1] = option(CTF, "CaptureTheFlag", 2, { 61, 62 }, true)
			vote.Options[2] = option(TDM, "TeamDeathmatch", 2, { 63, 64 })
			local r = rig(vote)
			step(r, 1.5)
			local field = r.Screen._field
			local before = Vector2.new(field:Get(61).X, field:Get(61).Y)
			-- the pin: TestingMap TDM replaces card 2; its ballots are dropped (the server's rule)
			vote.Options[2] = { Id = "TestingMap:TeamDeathmatch", MapId = "TestingMap", ModeId = "TeamDeathmatch", DisplayName = "Testing Map", Votes = 0, Voters = {} }
			push(r)
			step(r, 1 / 60)
			t.expect(card(r, 2).Id).toBe("TestingMap:TeamDeathmatch")
			t.expect(card(r, 2).Title).toBe("Testing Map")
			t.expect(card(r, 2).Scale < 0.9).toBe(true) -- landing again
			t.expect(field:Get(63).LeftAt ~= nil).toBe(true) -- drying away
			t.expect((Vector2.new(field:Get(61).X, field:Get(61).Y) - before).Magnitude < 2).toBe(true)
			step(r, 1)
			t.expect(card(r, 2).Scale).toBeCloseTo(1, 0.01)
			t.expect(card(r, 2).Splats).toBe(0)
			t.expect(card(r, 1).Splats).toBe(2)
			t.expect(r.Screen:_press(2)).toBe(true)
			t.expect(last(r.Sent)).toBe("TestingMap:TeamDeathmatch")
			done(r)
		end)

		t.it("centres two cards on a narrower panel and shows four at 80 % (Card4 cloned)", function()
			local two = voteOf()
			table.remove(two.Options, 3)
			local r = rig(two)
			step(r, 1.5)
			local view = r.Screen:Inspect()
			t.expect(view.Count).toBe(2)
			t.expect(#view.Cards).toBe(2)
			t.expect(math.abs(card(r, 1).X + card(r, 2).X - 1) < 0.01).toBe(true) -- symmetric round the centre
			local panel = (r.Gui :: any).Screen.Board.Panel
			local drawn = ((template() :: any).Screen.Board.Panel :: Frame).Size.X.Scale
			t.expect(panel.Size.X.Scale < drawn * 0.8).toBe(true)
			t.expect(((r.Gui :: any).Screen.Board.Cards.Card3 :: Frame).Visible).toBe(false)
			done(r)
			local four = voteOf()
			table.insert(four.Options, { Id = "TidewaterPlaza:KingOfTheHill", MapId = MAP, ModeId = "KingOfTheHill", DisplayName = "Tidewater Plaza", Votes = 0, Voters = {} })
			local q = rig(four)
			step(q, 1.5)
			local card4 = (q.Gui :: any).Screen.Board.Cards:FindFirstChild("Card4")
			t.expect(card4 ~= nil).toBe(true)
			t.expect(card4:GetAttribute(BinderV2.RuntimeAttribute)).toBe(true)
			t.expect(q.Screen:Inspect().Count).toBe(4)
			t.expect(card(q, 4).Mode).toBe("KOTH")
			t.expect(card(q, 4).Visible).toBe(true)
			local holder = ((template() :: any).Screen.Board.Cards :: Frame).Size.X.Scale
			local width = card(q, 1).Width * holder * 1920
			t.expect(math.abs(width - 393 * 0.8) < 1).toBe(true)
			for index = 1, 3 do
				t.expect(card(q, index + 1).X > card(q, index).X).toBe(true)
			end
			t.expect(q.Screen:_key(4)).toBe(true)
			t.expect(last(q.Sent)).toBe("TidewaterPlaza:KingOfTheHill")
			done(q)
		end)

		t.it("blurs the world 14 px (8 in the lobby, none on low graphics) and fills the bar from EndsAt", function()
			local function blurOf(deployed: boolean, low: boolean): (number?, number)
				local holder = Instance.new("Folder")
				holder.Archivable = false
				local r = rig(voteOf(), deployed, { BlurParent = holder, LowQuality = function()
					return low
				end })
				step(r, 0.6)
				local blur = holder:FindFirstChild("MapVoteBlur")
				local size = if blur ~= nil and blur:IsA("BlurEffect") then blur.Size else nil
				local target = r.Screen:Inspect().Blur
				done(r)
				t.expect(holder:FindFirstChild("MapVoteBlur")).toBeNil() -- Destroy takes it away
				holder:Destroy()
				return size, target
			end
			local size, target = blurOf(true, false)
			t.expect(target).toBe(14)
			t.expect(size :: number).toBeCloseTo(14, 0.01)
			size, target = blurOf(false, false)
			t.expect(target).toBe(8)
			t.expect(size :: number).toBeCloseTo(8, 0.01)
			size, target = blurOf(true, true)
			t.expect(target).toBe(0)
			t.expect(size).toBeNil()
			local r = rig(voteOf(5))
			step(r, 1)
			local view = r.Screen:Inspect()
			local duration = require(MatchHudFolder.Models.VoteModel).voteSeconds()
			t.expect(view.BarFrac).toBeCloseTo(1 - 4 / duration, 0.01)
			done(r)
		end)
	end)

	-- (2026-11-06, live audit B2: reference/live_audit_2026-11-06/fixes/ui_join) bare "rbxassetid://" strings always
	-- reported Failure for images, so the bind's preload never warmed the map pictures
	t.describe("picture preload", function()
		t.it("(2026-11-06) preloads the map pictures through one unparented ImageLabel per distinct id", function()
			local holders = BinderV2.pictureHolders({
				MapA = { Default = "rbxassetid://11", CaptureTheFlag = "rbxassetid://12", FreeForAll = "rbxassetid://11" },
				MapB = { Default = "rbxassetid://13", TeamDeathmatch = "" },
				Broken = "rbxassetid://14",
			})
			local ids: { string } = {}
			for _, holder in holders do
				t.expect(holder:IsA("ImageLabel")).toBe(true)
				t.expect(holder.Parent).toBeNil()
				t.expect(holder.Archivable).toBe(false)
				table.insert(ids, holder.Image)
				holder:Destroy()
			end
			table.sort(ids)
			t.expect(ids).toEqual({ "rbxassetid://11", "rbxassetid://12", "rbxassetid://13" })
			t.expect(#BinderV2.pictureHolders(nil)).toBe(0)
			-- the real MapPictures: every distinct picture once
			local module = ReplicatedStorage.Shared.Config:FindFirstChild("MapPictures")
			if module ~= nil then
				local MapPictures = require(module) :: any
				local distinct: { [string]: boolean } = {}
				local count = 0
				for _, entry in MapPictures.Pictures do
					for _, id in entry do
						if id ~= "" and not distinct[id] then
							distinct[id] = true
							count += 1
						end
					end
				end
				local real = BinderV2.pictureHolders(MapPictures.Pictures)
				t.expect(#real).toBe(count)
				for _, holder in real do
					t.expect(distinct[holder.Image]).toBe(true)
					holder:Destroy()
				end
			end
		end)
	end)

	t.describe("idle", function()
		t.it("drifts each card's picture inside its overscan (never its Size); a hidden picture and low graphics hold still", function()
			local drawn = ((template() :: any).Screen.Board.Cards.Card1.Clip.Picture :: ImageLabel)
			local overscan = drawn:GetAttribute("Overscan")
			local hasOverscan = type(overscan) == "number" and overscan > 0
			local pictures = { -- CTF / TDM have a picture; FFA none (not even the map's default: For(map) is the fallback)
				For = function(_mapId: string?, modeId: string?): string?
					return if modeId ~= nil and modeId ~= "FreeForAll" then "rbxassetid://777" else nil
				end,
			}
			local r = rig(voteOf(30), true, { Pictures = pictures })
			local spans = { { 1, -1, 1, -1 }, { 1, -1, 1, -1 } } -- min / max X, min / max Y of cards 1 and 2
			local sizeKept = true
			for _ = 1, 13 * 30 do
				step(r, 1 / 30)
				for index = 1, 2 do
					local offset = card(r, index).PictureOffset
					local span = spans[index]
					span[1] = math.min(span[1], offset.X)
					span[2] = math.max(span[2], offset.X)
					span[3] = math.min(span[3], offset.Y)
					span[4] = math.max(span[4], offset.Y)
				end
				for index = 1, 3 do
					local picture = (r.Gui :: any).Screen.Board.Cards["Card" .. index].Clip.Picture :: ImageLabel
					if picture.Size ~= drawn.Size then
						sizeKept = false
					end
				end
				local hidden = card(r, 3).PictureOffset -- FFA has no picture here: hidden, still
				if hidden.X ~= 0 or hidden.Y ~= 0 then
					t.fail("a hidden picture drifted")
				end
			end
			t.expect(sizeKept).toBe(true)
			t.expect(card(r, 3).PictureShown).toBe(false)
			if hasOverscan then
				for index = 1, 2 do
					local span = spans[index]
					t.expect(span[1] >= -0.0221 and span[2] <= 0.0221).toBe(true)
					t.expect(span[3] >= -0.0181 and span[4] <= 0.0181).toBe(true)
					t.expect(span[2] - span[1] > 0.03).toBe(true) -- it does travel (an ellipse, 12 s across, 9 s down)
					t.expect(span[4] - span[3] > 0.025).toBe(true)
				end
				local a, b = card(r, 1).PictureOffset, card(r, 2).PictureOffset
				t.expect(math.abs(a.X - b.X) + math.abs(a.Y - b.Y) > 1e-3).toBe(true) -- each card its own phase
				t.expect(card(r, 1).Drift).toBe(true)
			else
				t.expect(spans[1][2] - spans[1][1]).toBe(0) -- no overscan: no drift
			end
			done(r)
			local low = rig(voteOf(30), true, { LowQuality = function()
				return true
			end })
			step(low, 3)
			t.expect(card(low, 1).PictureOffset.X).toBe(0)
			t.expect(card(low, 1).PictureOffset.Y).toBe(0)
			done(low)
		end)

		t.it("pops each star's sparkle with its twinkle (StarR 0.25 s after StarL), turning 45°; none on low graphics", function()
			local star = (template() :: any).Screen.Board.Title.StarL
			if star:FindFirstChild("Sparkle") == nil then
				local r = rig(voteOf(30))
				step(r, 0.1)
				t.expect(#r.Screen:Inspect().Sparkles).toBe(0) -- an older template: no sparkles
				done(r)
				return
			end
			local r = rig(voteOf(30))
			local first: { number } = {}
			local gone: { number } = {}
			local peak = { 0, 0 }
			local turn = { 0, 0 }
			for _ = 1, 3 * 60 do
				step(r, 1 / 60)
				local view = r.Screen:Inspect()
				for side, sparkle in view.Sparkles do
					if sparkle.Shown then
						first[side] = first[side] or view.Opened
						peak[side] = math.max(peak[side], sparkle.Scale)
						turn[side] = sparkle.Rotation
					elseif first[side] ~= nil and gone[side] == nil then
						gone[side] = view.Opened
					end
				end
			end
			t.expect(first[1] ~= nil and first[2] ~= nil).toBe(true)
			t.expect(math.abs(first[1] - 2.0) < 0.04).toBe(true) -- with StarL's first punch
			t.expect(math.abs(first[2] - 2.25) < 0.04).toBe(true) -- StarR 0.25 s later
			t.expect(math.abs((gone[1] - first[1]) - 0.34) < 0.04).toBe(true) -- up 0.12 s, down 0.22 s, hidden
			t.expect(peak[1] > 1).toBe(true) -- the out-back overshoot
			t.expect(turn[1] > 40 and turn[1] <= 45).toBe(true)
			done(r)
			local low = rig(voteOf(30), true, { LowQuality = function()
				return true
			end })
			local shown = false
			for _ = 1, 3 * 30 do
				step(low, 1 / 30)
				for _, sparkle in low.Screen:Inspect().Sparkles do
					shown = shown or sparkle.Shown
				end
			end
			t.expect(shown).toBe(false)
			done(low)
		end)
	end)

	t.describe("inspect and lifecycle", function()
		t.it("reports the contract's Inspect fields", function()
			local vote = voteOf(nil, { MyVote = TDM })
			vote.Options[2] = option(TDM, "TeamDeathmatch", 1, { ME })
			local r = rig(vote)
			step(r, 1.2)
			local view = r.Screen:Inspect()
			for _, key in { "Design", "Open", "Phase", "SecondsLeft", "Total", "MyVote", "Options", "Cards", "BarFrac", "Roulette", "Label", "Blur" } do
				t.expect(view[key] ~= nil).toBe(true)
			end
			t.expect(view.Design).toBe("V2")
			t.expect(view.Open).toBe(true)
			t.expect(view.Phase).toBe("Open")
			t.expect(view.Total).toBe(1)
			t.expect(view.MyVote).toBe(TDM)
			t.expect(view.Winner).toBeNil()
			t.expect(view.Label).toBe("VOTING")
			t.expect(view.Options).toEqual({ CTF .. "=0 (replay)", TDM .. "=1 (mine)", FFA .. "=0" })
			local first = view.Cards[1]
			for _, key in { "Id", "MapId", "ModeId", "Mode", "Title", "Picture", "Replay", "Votes", "Splats" } do
				t.expect(first[key] ~= nil).toBe(true)
			end
			t.expect(first.Id).toBe(CTF)
			t.expect(first.MapId).toBe(MAP)
			t.expect(first.ModeId).toBe("CaptureTheFlag")
			t.expect(view.Cards[2].Splats).toBe(1)
			done(r)
		end)

		t.it("Reset then Destroy leaves no runtime instance in the clone", function()
			local vote = voteOf()
			vote.Options[1] = option(CTF, "CaptureTheFlag", 2, { 51, 52 }, true)
			local r = rig(vote)
			step(r, 1.5)
			r.Screen:_press(2)
			step(r, 0.2)
			r.Screen:Reset()
			step(r, 0.2)
			r.Screen:Destroy()
			task.wait()
			for _, descendant in r.Gui:GetDescendants() do
				if descendant:GetAttribute(BinderV2.RuntimeAttribute) == true and not descendant:IsA("UIScale") then
					t.fail("runtime instance left: " .. descendant:GetFullName())
				end
			end
			r.Folder:Destroy()
		end)

		t.it("never touches the template, which keeps every anchor at 0.5, 0.5", function()
			local source = template() :: ScreenGui
			for _, descendant in source:GetDescendants() do
				if descendant:GetAttribute(BinderV2.RuntimeAttribute) ~= nil then
					t.fail("runtime instance in the template: " .. descendant:GetFullName())
				end
				if descendant:IsA("GuiObject") and descendant.AnchorPoint ~= Vector2.new(0.5, 0.5) then
					t.fail("anchor not 0.5, 0.5: " .. descendant:GetFullName())
				end
			end
			t.expect(source.Enabled).toBe(false)
			t.expect(source:GetAttribute("Version")).toBe("InkShotVote")
			t.expect(ServerStorage:FindFirstChild(FOLDER)).toBeNil()
		end)
	end)
end
