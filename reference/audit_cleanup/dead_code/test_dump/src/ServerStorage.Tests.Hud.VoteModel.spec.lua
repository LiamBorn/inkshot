--!strict
-- Hud/VoteModel — the map vote view (RotationState.Vote): options in server order with live counts,
-- the viewer's vote (server MyVote, or the vote just sent), leaders, the countdown, lock and reveal.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local VoteModel = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Models.VoteModel)

local function vote(overrides: { [string]: any }?): any
	local base: { [string]: any } = {
		Options = {
			{ MapId = "TidewaterPlaza", DisplayName = "Tidewater Plaza", Votes = 3 },
			{ MapId = "SpecArena", DisplayName = "Spec Arena", Votes = 3 },
			{ MapId = "CoralDocks", DisplayName = "", Votes = 0 },
		},
		EndsAt = 110,
		MyVote = nil,
		WinnerMapId = nil,
	}
	local more: { [string]: any } = overrides or {}
	for key, value in more do
		base[key] = value
	end
	return base
end

return function(t: TestKit.Context)
	t.describe("VoteModel", function()
		t.it("lists the options with counts, names and the leaders", function()
			local view = VoteModel.build(vote(), 100, nil)
			t.expect(view).never.toBeNil()
			if view == nil then
				return
			end
			t.expect(#view.Options).toBe(3)
			t.expect(view.Total).toBe(6)
			t.expect(view.Options[1].Name).toBe("Tidewater Plaza")
			t.expect(view.Options[3].Name).toBe("Coral Docks") -- no display name: the id, spaced
			t.expect(view.Options[1].Leading).toBe(true)
			t.expect(view.Options[2].Leading).toBe(true) -- ties lead together
			t.expect(view.Options[3].Leading).toBe(false)
			t.expect(view.Phase).toBe("Open")
			t.expect(view.SecondsLeft).toBe(10)
			t.expect(VoteModel.build(vote(), 100.2, nil) and (VoteModel.build(vote(), 100.2, nil) :: any).SecondsLeft).toBe(10)
			t.expect((VoteModel.build(vote(), 109.01, nil) :: any).SecondsLeft).toBe(1)
		end)

		t.it("marks the viewer's vote: the server's, or the one just sent until the server answers", function()
			local confirmed = VoteModel.build(vote({ MyVote = "SpecArena" }), 100, nil) :: any
			t.expect(confirmed.MyVote).toBe("SpecArena")
			t.expect(confirmed.Options[2].Mine).toBe(true)
			local pending = VoteModel.build(vote(), 100, "CoralDocks") :: any
			t.expect(pending.MyVote).toBe("CoralDocks")
			t.expect(pending.Options[3].Mine).toBe(true)
			local invalid = VoteModel.build(vote(), 100, "Nowhere") :: any
			t.expect(invalid.MyVote).toBeNil()
			t.expect(VoteModel.canVote(confirmed, "TidewaterPlaza")).toBe(true)
			t.expect(VoteModel.canVote(confirmed, "SpecArena")).toBe(false) -- already the vote
			t.expect(VoteModel.canVote(confirmed, "Nowhere")).toBe(false)
		end)

		t.it("locks at zero and reveals the winner (pending votes no longer count)", function()
			local locked = VoteModel.build(vote(), 110.5, nil) :: any
			t.expect(locked.Phase).toBe("Locked")
			t.expect(locked.SecondsLeft).toBe(0)
			t.expect(VoteModel.canVote(locked, "CoralDocks")).toBe(false)
			local revealed = VoteModel.build(vote({ WinnerMapId = "SpecArena", MyVote = "TidewaterPlaza" }), 111, "CoralDocks") :: any
			t.expect(revealed.Phase).toBe("Revealed")
			t.expect(revealed.WinnerMapId).toBe("SpecArena")
			t.expect(revealed.Options[2].Winner).toBe(true)
			t.expect(revealed.MyVote).toBe("TidewaterPlaza")
			t.expect(VoteModel.canVote(revealed, "CoralDocks")).toBe(false)
		end)

		t.it("ignores bad options, keeps at most six and needs a vote", function()
			t.expect(VoteModel.build(nil, 0, nil)).toBeNil()
			local options: { any } = {}
			for index = 1, 8 do
				table.insert(options, { MapId = "Map" .. index, DisplayName = "Map " .. index, Votes = index })
			end
			table.insert(options, 2, { MapId = "", Votes = 4 })
			table.insert(options, 3, { MapId = "Odd", Votes = 0 / 0 })
			local view = VoteModel.build({ Options = options, EndsAt = 5 }, 0, nil) :: any
			t.expect(#view.Options).toBe(VoteModel.MAX_OPTIONS)
			t.expect(view.Options[2].MapId).toBe("Odd")
			t.expect(view.Options[2].Votes).toBe(0)
		end)
	end)

	-- (2026-10-22, Map Voting build, mv-screen: reference/map_voting/build/CONTRACT.md "Data contract") the InkShot vote's
	-- mode options: option Ids, modes, REPLAY!, MyVote / WinnerOptionId by id, the roulette, the bar, the map pictures
	t.describe("VoteModel mode options", function()
		local CTF, TDM, FFA = "TidewaterPlaza:CaptureTheFlag", "TidewaterPlaza:TeamDeathmatch", "TidewaterPlaza:FreeForAll"
		local function modeVote(overrides: { [string]: any }?): any
			local base: { [string]: any } = {
				Options = {
					{ Id = CTF, MapId = "TidewaterPlaza", ModeId = "CaptureTheFlag", DisplayName = "Tidewater Plaza", Votes = 2, Voters = { 1, 2 }, Replay = true },
					{ Id = TDM, MapId = "TidewaterPlaza", ModeId = "TeamDeathmatch", DisplayName = "Tidewater Plaza", Votes = 1, Voters = { 3 } },
					{ Id = FFA, MapId = "TidewaterPlaza", ModeId = "FreeForAll", DisplayName = "Tidewater Plaza", Votes = 0, Voters = {} },
				},
				EndsAt = 110,
				MyVote = TDM,
			}
			for key, value in overrides or {} do
				base[key] = value
			end
			return base
		end

		t.it("reads option Ids, mode tags and REPLAY!, and the viewer's vote by id (a MapId still resolves)", function()
			local view = VoteModel.buildModes(modeVote(), 100, nil) :: VoteModel.ModeView
			t.expect(#view.Options).toBe(3)
			t.expect(view.Options[1].Id).toBe(CTF)
			t.expect(view.Options[1].Mode).toBe("CTF")
			t.expect(view.Options[2].Mode).toBe("TDM")
			t.expect(view.Options[3].Mode).toBe("FFA")
			t.expect(view.Options[1].Replay).toBe(true)
			t.expect(view.Options[2].Replay).toBe(false)
			t.expect(view.Options[1].Name).toBe("Tidewater Plaza")
			t.expect(view.MyVote).toBe(TDM)
			t.expect(view.Options[2].Mine).toBe(true)
			t.expect(view.Total).toBe(3)
			t.expect(view.Options[1].Leading).toBe(true)
			t.expect(view.Phase).toBe("Open")
			t.expect(view.SecondsLeft).toBe(10)
			t.expect(view.Remaining).toBeCloseTo(10, 1e-9)
			t.expect((VoteModel.buildModes(modeVote(), 100, FFA) :: VoteModel.ModeView).MyVote).toBe(FFA) -- just sent
			t.expect((VoteModel.buildModes(modeVote(), 100, "Nowhere") :: VoteModel.ModeView).MyVote).toBe(TDM)
			t.expect((VoteModel.buildModes(modeVote({ MyVote = "TidewaterPlaza" }), 100, nil) :: VoteModel.ModeView).MyVote).toBe(CTF)
			-- an older server's options: no Id (map + mode, or a map only)
			local old = VoteModel.buildModes({
				Options = {
					{ MapId = "A", ModeId = "TeamDeathmatch", DisplayName = "Alpha", Votes = 1 },
					{ MapId = "B", DisplayName = "", Votes = 0 },
					{ MapId = "A", ModeId = "TeamDeathmatch", Votes = 5 }, -- the same Id again: dropped
					{ MapId = "", Votes = 2 },
				},
				EndsAt = 105,
			} :: any, 100, nil) :: VoteModel.ModeView
			t.expect(#old.Options).toBe(2)
			t.expect(old.Options[1].Id).toBe("A:TeamDeathmatch")
			t.expect(old.Options[1].ModeId).toBe("TeamDeathmatch")
			t.expect(old.Options[2].Id).toBe("B")
			t.expect(old.Options[2].Mode).toBe("")
			t.expect(old.Options[2].Name).toBe("B")
			t.expect(VoteModel.optionId({ Id = "X:Y", MapId = "Z" })).toBe("X:Y")
			t.expect(VoteModel.optionId({})).toBeNil()
			local many: { any } = {}
			for index = 1, 6 do
				table.insert(many, { Id = "M" .. index, MapId = "M" .. index, Votes = 0 })
			end
			t.expect(#(VoteModel.buildModes({ Options = many, EndsAt = 105 } :: any, 100, nil) :: VoteModel.ModeView).Options).toBe(VoteModel.MAX_MODE_OPTIONS)
			t.expect(VoteModel.buildModes(nil, 0, nil)).toBeNil()
		end)

		t.it("locks at zero and reveals WinnerOptionId (else WinnerMapId); only an open, other card takes a vote", function()
			local open = VoteModel.buildModes(modeVote(), 100, nil) :: VoteModel.ModeView
			t.expect(VoteModel.canVoteOption(open, CTF)).toBe(true)
			t.expect(VoteModel.canVoteOption(open, TDM)).toBe(false) -- already the vote
			t.expect(VoteModel.canVoteOption(open, "Nowhere")).toBe(false)
			local locked = VoteModel.buildModes(modeVote(), 110.2, nil) :: VoteModel.ModeView
			t.expect(locked.Phase).toBe("Locked")
			t.expect(locked.SecondsLeft).toBe(0)
			t.expect(VoteModel.canVoteOption(locked, CTF)).toBe(false)
			local revealed = VoteModel.buildModes(modeVote({ WinnerOptionId = FFA, WinnerMapId = "TidewaterPlaza" }), 111, CTF) :: VoteModel.ModeView
			t.expect(revealed.Phase).toBe("Revealed")
			t.expect(revealed.WinnerOptionId).toBe(FFA)
			t.expect(revealed.Options[3].Winner).toBe(true)
			t.expect(revealed.MyVote).toBe(TDM) -- the vote just sent no longer counts
			local byMap = VoteModel.buildModes(modeVote({ WinnerMapId = "TidewaterPlaza" }), 111, nil) :: VoteModel.ModeView
			t.expect(byMap.WinnerOptionId).toBe(CTF)
		end)

		t.it("names the card's mode: CTF / TDM / FFA, else the catalogue's short name or the id's capitals", function()
			t.expect(VoteModel.modeShort("CaptureTheFlag")).toBe("CTF")
			t.expect(VoteModel.modeShort("TeamDeathmatch")).toBe("TDM")
			t.expect(VoteModel.modeShort("FreeForAll")).toBe("FFA")
			t.expect(VoteModel.modeShort("TurfWar")).toBe("TURF")
			t.expect(VoteModel.modeShort("KingOfTheHill")).toBe("KOTH")
			t.expect(VoteModel.modeShort(nil)).toBe("")
			t.expect(VoteModel.modeShort("")).toBe("")
		end)

		t.it("starts the gamepad on the viewer's card, else the middle one", function()
			t.expect(VoteModel.defaultCard(VoteModel.buildModes(modeVote({ MyVote = FFA }), 100, nil))).toBe(3)
			t.expect(VoteModel.defaultCard(VoteModel.buildModes(modeVote({ MyVote = false }), 100, nil))).toBe(2)
			local two = modeVote({ MyVote = false })
			table.remove(two.Options, 3)
			t.expect(VoteModel.defaultCard(VoteModel.buildModes(two, 100, nil))).toBe(1)
			t.expect(VoteModel.defaultCard(nil)).toBeNil()
		end)

		t.it("hops the roulette 0.07 -> 0.26 s apart (x1.22) for 1.15 s and lands on the server's pick", function()
			local hops = VoteModel.rouletteHops()
			t.expect(#hops).toBe(8)
			t.expect(hops[1]).toBe(0)
			t.expect(hops[2]).toBeCloseTo(0.07, 1e-9)
			t.expect(hops[3] - hops[2]).toBeCloseTo(0.07 * 1.22, 1e-9)
			for k = 3, #hops - 1 do
				local gap, before = hops[k + 1] - hops[k], hops[k] - hops[k - 1]
				t.expect(gap).toBeCloseTo(math.min(0.26, before * 1.22), 1e-9)
			end
			t.expect(hops[#hops] < VoteModel.ROULETTE.Length).toBe(true)
			for _, winner in { 1, 3 } do
				local last = VoteModel.rouletteAt(hops[#hops] + 0.01, { 1, 3 }, winner, hops)
				t.expect(last).toBe(winner)
				for k = 1, #hops - 1 do
					local here = VoteModel.rouletteAt(hops[k] + 0.001, { 1, 3 }, winner, hops)
					local there = VoteModel.rouletteAt(hops[k + 1] + 0.001, { 1, 3 }, winner, hops)
					t.expect(here).never.toBe(there) -- every hop moves the frame
				end
				t.expect(VoteModel.rouletteAt(1.3, { 1, 3 }, winner, hops)).toBe(winner)
			end
			t.expect(VoteModel.rouletteAt(0.5, { 1, 2, 3 }, 9, hops)).toBe(9) -- the pick isn't a candidate: no hops
			local tie = VoteModel.buildModes(modeVote({ Options = {
				{ Id = CTF, MapId = "TidewaterPlaza", ModeId = "CaptureTheFlag", Votes = 2 },
				{ Id = TDM, MapId = "TidewaterPlaza", ModeId = "TeamDeathmatch", Votes = 0 },
				{ Id = FFA, MapId = "TidewaterPlaza", ModeId = "FreeForAll", Votes = 2 },
			}, WinnerOptionId = FFA }), 111, nil) :: VoteModel.ModeView
			t.expect(VoteModel.rouletteCandidates(tie)).toEqual({ 1, 3 })
			local none = VoteModel.buildModes(modeVote({ Options = {
				{ Id = CTF, MapId = "TidewaterPlaza", ModeId = "CaptureTheFlag", Votes = 0 },
				{ Id = TDM, MapId = "TidewaterPlaza", ModeId = "TeamDeathmatch", Votes = 0 },
				{ Id = FFA, MapId = "TidewaterPlaza", ModeId = "FreeForAll", Votes = 0 },
			}, WinnerOptionId = TDM }), 111, nil) :: VoteModel.ModeView
			t.expect(VoteModel.rouletteCandidates(none)).toEqual({ 1, 2, 3 })
			local clear = VoteModel.buildModes(modeVote({ WinnerOptionId = CTF }), 111, nil) :: VoteModel.ModeView
			t.expect(VoteModel.rouletteCandidates(clear)).toBeNil()
			local pinned = VoteModel.buildModes(modeVote({ Options = tie.Options, WinnerOptionId = TDM }), 111, nil) :: VoteModel.ModeView
			t.expect(VoteModel.rouletteCandidates(pinned)).toBeNil() -- an admin pin wins without a tie
		end)

		t.it("fills the timer bar from EndsAt (0 at the start, 1 at the lock)", function()
			local elapsed, fraction = VoteModel.voteClock(110, 100, 10)
			t.expect(elapsed).toBeCloseTo(0, 1e-9)
			t.expect(fraction).toBeCloseTo(0, 1e-9)
			elapsed, fraction = VoteModel.voteClock(110, 105, 10)
			t.expect(elapsed).toBeCloseTo(5, 1e-9)
			t.expect(fraction).toBeCloseTo(0.5, 1e-9)
			t.expect(VoteModel.barFraction(110, 111, 10)).toBe(1)
			t.expect(VoteModel.barFraction(110, 99, 10)).toBe(0)
			t.expect(VoteModel.barFraction(nil, 0, 10)).toBe(1)
			t.expect(VoteModel.voteSeconds() > 0).toBe(true)
			t.expect(VoteModel.barFraction(110, 110 - VoteModel.voteSeconds() / 2, nil)).toBeCloseTo(0.5, 1e-9)
		end)

		t.it("finds the card's map picture: the mode's, else the map's, else none (the template's stays)", function()
			local source = {
				For = function(mapId: string?, modeId: string?): string?
					if mapId == "A" and modeId == "CaptureTheFlag" then
						return "rbxassetid://1"
					elseif mapId == "A" and modeId == nil then
						return "rbxassetid://2"
					elseif mapId == "Broken" then
						error("no pictures")
					end
					return nil
				end,
			}
			t.expect(VoteModel.mapPicture("A", "CaptureTheFlag", source)).toBe("rbxassetid://1")
			t.expect(VoteModel.mapPicture("A", "TeamDeathmatch", source)).toBe("rbxassetid://2")
			t.expect(VoteModel.mapPicture("A", nil, source)).toBe("rbxassetid://2")
			t.expect(VoteModel.mapPicture("B", "CaptureTheFlag", source)).toBeNil()
			t.expect(VoteModel.mapPicture("Broken", "CaptureTheFlag", source)).toBeNil()
			t.expect(VoteModel.mapPicture(nil, "CaptureTheFlag", source)).toBeNil()
			t.expect(VoteModel.mapPicture("A", "CaptureTheFlag", {})).toBeNil()
			local module = ReplicatedStorage.Shared.Config:FindFirstChild("MapPictures")
			if module ~= nil and module:IsA("ModuleScript") then
				local MapPictures = require(module) :: any
				t.expect(VoteModel.mapPicture("TidewaterPlaza", "CaptureTheFlag")).toBe(MapPictures.For("TidewaterPlaza", "CaptureTheFlag"))
			end
		end)
	end)
end
