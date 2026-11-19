--!strict
-- Audit/Hud/VoteCooldown (2026-11-14, audit client_ui_hud#33; DECISIONS_OVERNIGHT Round 6): MapVotingScreenV2.VoteCooldown,
-- a client copy of the server's RequestMapVote rate budget (Remotes RateLimit; QuitModel.trySpend's rule, VoteMargin s of
-- refill kept in hand). Off (the old answers): every change press sends. On (R6-13): change presses past the budget do
-- nothing (nothing sent, no sound); the budget refills on the binder's clock. The InkShot vote's binder on a
-- non-Archivable clone of its template (Hud/MapVotingScreenV2's way), the binder's clock moved only by Step.

local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local MatchHudFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local Dispatcher = require(MatchHudFolder.Screens.MapVotingScreen) :: any
local BinderV2 = require(MatchHudFolder.Screens.MapVotingScreenV2) :: any
local Store = require(MatchHudFolder.Store)

local MAP = "TidewaterPlaza"
local CTF, TDM = "TidewaterPlaza:CaptureTheFlag", "TidewaterPlaza:TeamDeathmatch"
local ME = 4242
local SERVER = 5000

local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("MapVotingScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "InkShotVote" then
		return live
	end
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local draft = if drafts ~= nil then drafts:FindFirstChild("MapVotingScreen_V2") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

local function option(id: string, modeId: string): any
	return { Id = id, MapId = MAP, ModeId = modeId, DisplayName = "Tidewater Plaza", Votes = 0, Voters = {}, Replay = false }
end

type Rig = { Screen: any, Store: any, Sent: { string }, Played: { string }, Folder: Folder, Clock: number, Server: number }

local function rig(): Rig?
	local source = template()
	if source == nil then
		return nil
	end
	local folder = Instance.new("Folder")
	folder.Name = "VoteCooldownSpec"
	folder.Archivable = false
	folder.Parent = ServerStorage
	local gui = source:Clone()
	gui.Archivable = false
	gui.Parent = folder
	local store = Store.new()
	local vote = { Options = { option(CTF, "CaptureTheFlag"), option(TDM, "TeamDeathmatch") }, EndsAt = SERVER + 30 }
	store:OnRotation({ Phase = "Voting", MapId = MAP, ModeId = "CaptureTheFlag", Deployed = true, Vote = vote } :: any, 0)
	local r: Rig = { Screen = nil, Store = store, Sent = {}, Played = {}, Folder = folder, Clock = 0, Server = SERVER }
	r.Screen = Dispatcher.new(gui, store, function(id: string)
		table.insert(r.Sent, id)
	end, function() end, { Random = Random.new(22), UserId = ME, PlaySound = function(cue: string)
		table.insert(r.Played, cue) -- every cue (the binder's own log keeps 40)
	end, LowQuality = function()
		return false
	end })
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

local function count(list: { string }, value: string): number
	local n = 0
	for _, entry in list do
		if entry == value then
			n += 1
		end
	end
	return n
end

-- eight change presses at one instant (cards 1, 2, 1, 2, ...: each one changes the vote)
local function burst(r: Rig, presses: number)
	for i = 1, presses do
		r.Screen:_press(if i % 2 == 1 then 1 else 2)
	end
end

return function(t: TestKit.Context)
	t.describe("the vote's client cool-down (audit client_ui_hud#33)", function()
		local function withSwitch(value: boolean, body: () -> ())
			local module = BinderV2 :: any
			local was = module.VoteCooldown
			module.VoteCooldown = value
			local ok, err = pcall(body)
			module.VoteCooldown = was
			if not ok then
				error(err, 0)
			end
		end

		t.it("off (the old answers): every change press sends", function()
			t.expect((BinderV2 :: any).VoteCooldown).toBe(true) -- R6-13: ON since 11-14; this case pins the OFF answers
			withSwitch(false, function()
				local r = rig()
				if r == nil then
					t.fail("no vote template")
					return
				end
				step(r, 1.2)
				burst(r, 8)
				t.expect(#r.Sent).toBe(8)
				done(r)
			end)
		end)

		t.it("on: presses past the server's budget do nothing (nothing sent, no sound); it refills on the binder's clock", function()
			withSwitch(true, function()
				local r = rig()
				if r == nil then
					t.fail("no vote template")
					return
				end
				local burstN, rate, margin = (BinderV2 :: any).VoteBurst, (BinderV2 :: any).VotePerSecond, (BinderV2 :: any).VoteMargin
				t.expect(burstN).toBe(5) -- Remotes: RequestMapVote's RateLimit
				t.expect(rate).toBe(2)
				local allowed = 0 -- what the budget lets through at one instant (the margin kept in hand)
				local tokens = burstN
				while tokens + 1e-9 >= 1 + margin * rate do
					tokens -= 1
					allowed += 1
				end
				step(r, 1.2)
				local before = #r.Played
				burst(r, 8)
				t.expect(#r.Sent).toBe(allowed)
				local played = { table.unpack(r.Played, before + 1) }
				t.expect(count(played, "UiConfirm")).toBe(allowed) -- one Confirm per sent change
				t.expect(count(played, "UiError")).toBe(0) -- nothing for the ignored ones
				-- the budget refills: after a second a change sends again
				step(r, 1)
				r.Screen:_press(if allowed % 2 == 0 then 1 else 2)
				t.expect(#r.Sent).toBe(allowed + 1)
				done(r)
			end)
		end)
	end)
end
