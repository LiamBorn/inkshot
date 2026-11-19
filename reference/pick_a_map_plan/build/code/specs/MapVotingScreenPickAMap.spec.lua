--!strict
--[[
	Hud/MapVotingScreenPickAMap (Pick A Map go-live, 2026-11-17; reference/pick_a_map_plan/PLAN.md §5–§8, record
	build/CHANGES.md): the Pick A Map vote's binder (MapVotingScreenPickAMap, a fork of MapVotingScreenV2, picked by the
	MapVotingScreen dispatcher for Version "PickAMap") on a non-Archivable clone of the template (StarterGui.UI.
	MapVotingScreen once its Version is "PickAMap", else Drafts.MapVotingScreen_V3), parked in a non-Archivable
	ServerStorage folder (Edit mode: nothing is drawn, nothing stays). The binder's clock only moves with Step and the server
	clock is passed in, so every check is deterministic. V2's own spec keeps testing the vote engine on the parked
	InkShotVote template; this one checks what Pick A Map adds: the dispatcher's V3 branch, the Selected look (D2: hover /
	pad focus, else your vote, one card at a time), the underline timer, the reveal (winner x1.06 + glow, the others x0.94
	and dimmed, NEXT!), the shake after the lock, the pad hints, the phone / TV layouts, both pictures per card, Destroy,
	and the template (anchors, pictures, no ink parts).
]]

local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local MatchHudFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local Dispatcher = require(MatchHudFolder.Screens.MapVotingScreen) :: any
local Binder = require(MatchHudFolder.Screens.MapVotingScreenPickAMap) :: any
local Store = require(MatchHudFolder.Store)

local FOLDER = "MapVotingScreenPickAMapSpec"
local TIDE, TEST = "TidewaterPlaza", "TestingMap"
local CTF, TDM, FFA = "TidewaterPlaza:CaptureTheFlag", "TidewaterPlaza:TeamDeathmatch", "TestingMap:FreeForAll"
local ME = 4242
local SERVER = 5000

local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local live = ui:FindFirstChild("MapVotingScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "PickAMap" then
		return live
	end
	local drafts = ui:FindFirstChild("Drafts")
	local draft = if drafts ~= nil then drafts:FindFirstChild("MapVotingScreen_V3") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

local function parkedV2(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("MapVotingScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "InkShotVote" then
		return live
	end
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local draft = if drafts ~= nil then drafts:FindFirstChild("MapVotingScreen_V2") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

local function option(id: string, mapId: string, modeId: string, name: string, votes: number, voters: { number }, replay: boolean?): any
	return { Id = id, MapId = mapId, ModeId = modeId, DisplayName = name, Votes = votes, Voters = voters, Replay = replay == true }
end

-- The arcade trio after a CTF match (CODE_MAP A3): CTF · Tidewater (REPLAY!), TDM · Tidewater, FFA · Testing Map.
local function voteOf(endsIn: number?, overrides: { [string]: any }?): any
	local vote: { [string]: any } = {
		Options = {
			option(CTF, TIDE, "CaptureTheFlag", "Tidewater Plaza", 0, {}, true),
			option(TDM, TIDE, "TeamDeathmatch", "Tidewater Plaza", 0, {}),
			option(FFA, TEST, "FreeForAll", "Testing Map", 0, {}),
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
}

local function push(r: Rig, phase: string?)
	r.Store:OnRotation({ Phase = phase or "Voting", MapId = TIDE, ModeId = "CaptureTheFlag", Deployed = r.Deployed, Vote = r.Vote } :: any, 0)
end

local function rig(vote: any, deployed: boolean?, options: { [string]: any }?): Rig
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
	}
	push(r)
	local opts: { [string]: any } = { Random = Random.new(22), UserId = ME, PlaySound = function() end, LowQuality = function()
		return false
	end, Gamepad = false, Device = "PC" }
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

local function near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 1e-3)
end

return function(t: TestKit.Context)
	if template() == nil then
		t.skip("Hud/MapVotingScreenPickAMap (the Pick A Map template is not in this place)", function() end)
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
		t.it("binds Pick A Map with V3, the parked InkShot vote with V2, anything else with V1", function()
			local v3 = template() :: ScreenGui
			t.expect(Dispatcher.designOf(v3)).toBe("V3")
			t.expect(Dispatcher.moduleFor(v3).Name).toBe("MapVotingScreenPickAMap")
			local v2 = parkedV2()
			if v2 ~= nil then
				t.expect(Dispatcher.designOf(v2)).toBe("V2")
			end
			local bare = Instance.new("ScreenGui")
			bare:SetAttribute("Version", "PickAMap") -- the mark without the cards: not the new design
			t.expect(Dispatcher.designOf(bare)).toBe("V1")
			bare:Destroy()
			t.expect(Binder.Design).toBe("V2") -- MatchHud.votePayload sends { OptionId } for "V2"
			t.expect(Binder.Look).toBe("PickAMap")
			t.expect(Binder.InkFx).toBe(false)
		end)
	end)

	t.describe("cards", function()
		t.it("shows each option's map name, mode tag and picture on both looks, REPLAY! on the mode just played", function()
			local r = rig(voteOf())
			step(r, 1)
			t.expect(card(r, 1).Title).toBe("TIDEWATER PLAZA") -- D6: upper-case
			t.expect(card(r, 1).Mode).toBe("CTF")
			t.expect(card(r, 3).Title).toBe("TESTING MAP")
			t.expect(card(r, 3).Mode).toBe("FFA")
			t.expect(card(r, 1).ReplayShown).toBe(true)
			t.expect(card(r, 2).ReplayShown).toBe(false)
			for _, c in r.Screen._cards do
				if c.Option ~= nil then
					t.expect(#c.Pictures).toBe(2)
					t.expect(c.Pictures[1].Image).toBe(c.Pictures[2].Image)
				end
			end
			done(r)
		end)

		t.it("fades the cards in left -> right (M1) and draws the underline out from its centre", function()
			local r = rig(voteOf())
			step(r, 0.2)
			local first, third = card(r, 1), card(r, 3)
			t.expect(first.Scale > third.Scale).toBe(true) -- card 1 lands first (0.18 + 0.07 i)
			step(r, 1)
			t.expect(near(card(r, 3).Scale, 1)).toBe(true)
			t.expect(r.Screen._p.Track.Visible).toBe(true)
			done(r)
		end)
	end)

	t.describe("the Selected look (D2)", function()
		t.it("follows the hovered card, else your vote's card, one card at a time", function()
			local r = rig(voteOf())
			step(r, 1)
			t.expect(r.Screen:Inspect().Selected).toBeNil()
			r.Screen:_hoverChanged(r.Screen._cards[1], "Hot")
			step(r, 0.3)
			t.expect(r.Screen:Inspect().Selected).toBe(1)
			t.expect(near(card(r, 1).Selected, 1)).toBe(true)
			t.expect(card(r, 1).SelectedShown).toBe(true)
			t.expect(card(r, 1).RestShown).toBe(false)
			t.expect(near(card(r, 1).Look, 1.085)).toBe(true)
			r.Screen:_hoverChanged(r.Screen._cards[1], "Idle")
			t.expect(r.Screen:_press(2)).toBe(true)
			t.expect(r.Sent[#r.Sent]).toBe(TDM)
			step(r, 0.3)
			t.expect(r.Screen:Inspect().Selected).toBe(2)
			t.expect(near(card(r, 1).Selected, 0)).toBe(true)
			t.expect(card(r, 1).RestShown).toBe(true)
			local shown = 0
			for index = 1, 3 do
				if card(r, index).SelectedShown then
					shown += 1
				end
			end
			t.expect(shown).toBe(1)
			done(r)
		end)

		t.it("eases in 0.16 s and out 0.14 s", function()
			local r = rig(voteOf())
			step(r, 1)
			r.Screen:_hoverChanged(r.Screen._cards[3], "Hot")
			step(r, 0.08)
			local mid = card(r, 3).Selected
			t.expect(mid > 0.3 and mid < 1).toBe(true)
			step(r, 0.1)
			t.expect(near(card(r, 3).Selected, 1)).toBe(true)
			r.Screen:_hoverChanged(r.Screen._cards[3], "Idle")
			step(r, 0.16)
			t.expect(near(card(r, 3).Selected, 0)).toBe(true)
			done(r)
		end)
	end)

	t.describe("the timer and the reveal", function()
		t.it("opens the fill from the centre with the vote's clock", function()
			local r = rig(voteOf(5))
			step(r, 2)
			local frac = r.Screen:Inspect().BarFrac
			local keys = r.Screen._p.Window.Transparency.Keypoints
			local opened = 0
			for k = 1, #keys - 1 do
				if keys[k].Value < 0.5 and keys[k + 1].Value < 0.5 then
					opened += keys[k + 1].Time - keys[k].Time
				end
			end
			t.expect(math.abs(opened - frac) < 0.02).toBe(true)
			done(r)
		end)

		t.it("refuses a press after the lock (nothing sent) and shakes that card (M12)", function()
			local r = rig(voteOf(0.5))
			step(r, 1.2)
			t.expect(r.Screen:Inspect().Phase).toBe("Locked")
			t.expect(r.Screen:_press(1)).toBe(false)
			t.expect(#r.Sent).toBe(0)
			t.expect(r.Screen._cards[1].ShakeAt ~= nil).toBe(true)
			done(r)
		end)

		t.it("reveals the winner: Selected look, x1.06, the glow; the others x0.94 and dimmed; NEXT! replaces the title", function()
			local vote = voteOf(1)
			vote.Options[2] = option(TDM, TIDE, "TeamDeathmatch", "Tidewater Plaza", 3, { 21, 22, 23 })
			local r = rig(vote)
			step(r, 1.3)
			vote.WinnerOptionId = TDM
			push(r, "Loading")
			step(r, 0.8)
			local view = r.Screen:Inspect()
			t.expect(view.Phase).toBe("Revealed")
			t.expect(view.Label).toBe("NEXT!")
			t.expect(view.Selected).toBe(2)
			t.expect(near(card(r, 2).Scale, 1.06, 0.01)).toBe(true)
			t.expect(card(r, 2).Glow > 0.4).toBe(true)
			t.expect(near(card(r, 1).Scale, 0.94, 0.01)).toBe(true)
			t.expect(near(card(r, 1).Dim, 0.55, 0.01)).toBe(true)
			t.expect(r.Screen._p.Label.Frame.Visible).toBe(false)
			t.expect(r.Screen._p.Next.Frame.Visible).toBe(true)
			done(r)
		end)

		t.it("hops the Selected look over the tied cards and lands on the server's pick", function()
			local vote = voteOf(1)
			vote.Options[1] = option(CTF, TIDE, "CaptureTheFlag", "Tidewater Plaza", 2, { 11, 12 }, true)
			vote.Options[3] = option(FFA, TEST, "FreeForAll", "Testing Map", 2, { 13, 14 })
			local r = rig(vote)
			step(r, 1.5)
			vote.WinnerOptionId = FFA
			push(r, "Loading")
			local seen: { [number]: boolean } = {}
			for _ = 1, 80 do
				step(r, 1 / 60)
				local selected = r.Screen:Inspect().Selected
				if selected ~= nil then
					seen[selected] = true
				end
			end
			t.expect(seen[1] and seen[3]).toBe(true)
			t.expect(seen[2]).toBeNil()
			t.expect(r.Screen:Inspect().Selected).toBe(3)
			t.expect(r.Screen:Inspect().Phase).toBe("Revealed")
			done(r)
		end)
	end)

	t.describe("devices and hints", function()
		t.it("shows the pad hints only with a gamepad, B CLOSE only where the vote closes", function()
			local pad = rig(voteOf(), false, { Gamepad = true })
			step(pad, 1)
			t.expect(pad.Screen:Inspect().Hints).toBe(true)
			t.expect(pad.Screen._p.Close.Visible).toBe(true) -- the lobby: closable
			done(pad)
			local match = rig(voteOf(), true, { Gamepad = true })
			step(match, 1)
			t.expect(match.Screen:Inspect().Hints).toBe(true)
			t.expect(match.Screen._p.Close.Visible).toBe(false)
			done(match)
			local mouse = rig(voteOf(), true, { Gamepad = false })
			step(mouse, 1)
			t.expect(mouse.Screen:Inspect().Hints).toBe(false)
			done(mouse)
		end)

		t.it("lays a phone out wider (the card row x>1, the title x1.32) and a TV at x0.92", function()
			local phone = rig(voteOf(), true, { Device = "Phone" })
			step(phone, 0.5)
			local p = phone.Screen._p
			for _, scale in p.Phone do
				if scale.Parent == p.Header then
					t.expect(near(scale.Scale, 1.32)).toBe(true)
				else
					t.expect(scale.Scale >= 1).toBe(true)
				end
			end
			done(phone)
			local tv = rig(voteOf(), true, { Device = "TV" })
			step(tv, 0.5)
			t.expect(near(tv.Screen._p.BoardScale.Scale, 0.92)).toBe(true)
			done(tv)
			local pc = rig(voteOf(), true, { Device = "PC" })
			step(pc, 0.5)
			t.expect(near(pc.Screen._p.BoardScale.Scale, 1)).toBe(true)
			for _, scale in pc.Screen._p.Phone do
				t.expect(near(scale.Scale, 1)).toBe(true)
			end
			done(pc)
		end)

		t.it("lays out two options centred and four at x0.8 (Card4 a copy of Card3)", function()
			local two = voteOf()
			table.remove(two.Options, 3)
			local r2 = rig(two)
			step(r2, 1)
			t.expect(r2.Screen:Inspect().Count).toBe(2)
			done(r2)
			local four = voteOf()
			table.insert(four.Options, option("TestingMap:TeamDeathmatch", TEST, "TeamDeathmatch", "Testing Map", 0, {}))
			local r4 = rig(four)
			step(r4, 1)
			t.expect(r4.Screen:Inspect().Count).toBe(4)
			t.expect(near(r4.Screen._layout.Scale, 0.8)).toBe(true)
			done(r4)
		end)
	end)

	t.describe("lifecycle and template", function()
		t.it("Destroy leaves no runtime instance and puts every card back in its Rest look", function()
			local r = rig(voteOf(1))
			step(r, 1)
			r.Screen:_press(2)
			step(r, 0.6)
			r.Screen:Destroy()
			local left = 0
			for _, d in r.Gui:GetDescendants() do
				if d:GetAttribute("MapVoteRuntime") == true and not d:IsA("UIScale") then
					left += 1
				end
			end
			t.expect(left).toBe(0)
			for index = 1, 3 do
				local c = r.Gui.Screen.Board.Cards:FindFirstChild("Card" .. index) :: any
				t.expect(c.Rest.Visible).toBe(true)
				t.expect(c.Selected.Visible).toBe(false)
			end
			r.Folder:Destroy()
		end)

		t.it("keeps every anchor at 0.5, every picture set, and no ink parts", function()
			local gui = template() :: ScreenGui
			local off, blank = 0, 0
			for _, d in gui:GetDescendants() do
				if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
					off += 1
				end
				if d:IsA("ImageLabel") and d.Image == "" then
					blank += 1
				end
			end
			t.expect(off).toBe(0)
			t.expect(blank).toBe(0)
			local templates = gui.Screen:FindFirstChild("Templates") :: any
			t.expect(templates:FindFirstChild("Drop")).toBeNil()
			t.expect(templates:FindFirstChild("Burst")).toBeNil()
			t.expect(templates.VoterSplat.Ring.UIStroke.Color).toEqual(Color3.new(1, 1, 1)) -- D7: the white ring
			t.expect(gui:GetAttribute("Version")).toBe("PickAMap")
		end)
	end)
end
