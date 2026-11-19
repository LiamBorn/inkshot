--!strict
-- Loading/LoadingArrival (2026-10-20, lobby matchmaking: reference/matchmaking/build/CONTRACT.md, build/tp/CHANGES.md):
-- loading screen v2's trip looks (ReplicatedFirst.LoadingScreen.V2 with Variant "Teleport" / "Match" / "Return") on
-- ReplicatedFirst.LoadingGuiV2's teleport parts. The template's parts; the pure helpers (the dots' flipbook and wave, the
-- label stamp, the mode / map / status words, the trip clock, the roster's label); the teleport screen (TELEPORTING, the
-- tint then the solid backdrop, the stepped bar, the retry note, no events, the travel picture's stamps, reading a copy
-- back); the Match arrival (taking over from the copy, LOADING, the dots pop into the logo, the Roster stage and its
-- seats: WAITING FOR PLAYERS, ADDING BOTS, YOU VS BOTS, READY held to the trip's 10 s minimum, the roster's own timeout,
-- the 45 s cap, a drop-in skips the roster, a copy-less arrival counts from SentAt); the Return arrival; the core's
-- MatchStages and per-state stage lists; MatchTripController's mode line and reward line; LoadingController.rosterSnapshot
-- (the seats). Manual screens, no RenderStepped.

local ReplicatedFirst = game:GetService("ReplicatedFirst")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local module = ReplicatedFirst:FindFirstChild("LoadingScreen")
local template = ReplicatedFirst:FindFirstChild("LoadingGuiV2")
local v2Module = if module ~= nil then module:FindFirstChild("V2") else nil

local STEP = 1 / 30
local TANGERINE = Color3.fromRGB(255, 138, 20)
local COBALT = Color3.fromRGB(47, 91, 255)
local DUEL = { Kind = "Match", MatchId = "spec", QueueId = "Duels2v2", ModeId = "Duel", MapId = "Tidewater", TeamSize = 2 }

local PARTS = {
	"Fader.Tint", "Fader.Tint.Vignette", "Fader.Board.Dots", "Fader.Board.Dots.Glow", "Fader.Board.Dots.Sheet",
	"Fader.Board.Dots.Pop1", "Fader.Board.Dots.Pop3.Gloss", "Fader.Board.Dots.Drops.Drop21",
	"Fader.Board.Loading.Segments", "Fader.Board.Loading.Segments.Seg1.Back", "Fader.Board.Loading.Segments.Seg1.Ink.Pop",
	"Fader.Board.Loading.Segments.Seg1.Ink.Shade", "Fader.Board.Loading.Segments.Seg1.Ink.You",
	"Fader.Board.Loading.Segments.Seg8.Ink.Flash", "Fader.Board.Loading.Segments.Drops.Drop12",
}

local function find(root: Instance?, path: string): Instance?
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		if node == nil then
			return nil
		end
		node = (node :: Instance):FindFirstChild(part)
	end
	return node
end

return function(t: TestKit.Context)
	if module == nil or template == nil or v2Module == nil or (template :: Instance):GetAttribute("TeleportParts") == nil then
		t.skip("no ReplicatedFirst.LoadingScreen.V2 / LoadingGuiV2 with the teleport parts in this place", function() end)
		return
	end
	local LoadingScreen = require(module) :: any
	local V2 = require(v2Module) :: any
	local T = V2.T
	local core = LoadingScreen._core

	local function newScreen(options: { [string]: any }?): (any, Folder)
		local holder = Instance.new("Folder")
		local o: { [string]: any } = {
			TemplateV2 = template, Parent = holder, Manual = true, Mode = "Full", Reduced = false, Low = false,
			Watch = true, Seed = 7, MinSeconds = 10,
			Loaded = function(): boolean
				return true
			end,
			BootState = function(): string?
				return "Ready"
			end,
		}
		for k, v in options or {} do
			o[k] = v
		end
		return V2.new(o, core), holder
	end
	local function run(screen: any, from: number, to: number, each: ((at: number) -> ())?)
		local at = from
		while at <= to + 1e-9 do
			if each ~= nil then
				each(at)
			end
			screen:StepAt(at)
			if screen:IsDone() then
				return
			end
			at += STEP
		end
	end
	-- a teleport screen run for `seconds` and its travel picture (parented as LoadingBoot does with the arriving copy)
	local function travelCopy(hint: any, seconds: number, dev: string?): (ScreenGui, Folder)
		local tp, holder = newScreen({ Variant = "Teleport", Hint = hint, Dev = dev or "Night", Watch = false })
		run(tp, 0, seconds)
		local snap = tp:Snapshot()
		tp:Destroy()
		snap.Parent = holder
		return snap, holder
	end
	local function seats(n: number, inCount: number, bots: boolean?): { [string]: any }
		local slots = {}
		for i = 1, n do
			local isBot = bots == true and i > 1
			slots[i] = {
				In = i <= inCount,
				You = i == 1,
				Bot = isBot,
				Ink = if isBot then V2.Ink.Bot elseif i <= n / 2 then TANGERINE else COBALT,
			}
		end
		return { Total = n, Slots = slots }
	end

	t.describe("the template's teleport parts (tp/code/build_teleport_parts.lua)", function()
		t.it("has the tint, the dots and the roster's seats, all off until a trip look shows them", function()
			local missing = {}
			for _, path in PARTS do
				if find(template, path) == nil then
					table.insert(missing, path)
				end
			end
			t.expect(missing).toEqual({})
			t.expect((find(template, "Fader.Tint") :: GuiObject).Visible).toBe(false)
			t.expect((find(template, "Fader.Board.Dots") :: GuiObject).Visible).toBe(false)
			t.expect((find(template, "Fader.Board.Loading.Segments") :: GuiObject).Visible).toBe(false)
		end)

		t.it("steps the dots' flipbook in 340 x 120 cells of one uploaded sheet", function()
			local sheet = find(template, "Fader.Board.Dots.Sheet") :: ImageLabel
			t.expect(string.match(sheet.Image, "^rbxassetid://[1-9]%d+$") ~= nil).toBe(true)
			t.expect(sheet.ImageRectSize).toEqual(Vector2.new(340, 120))
			local last = T.DotFrames - 1
			t.expect((last % 3) * 340 + 340).toBeLessThanOrEqual(1024)
			t.expect(math.floor(last / 3) * 120 + 120).toBeLessThanOrEqual(1024)
		end)
	end)

	t.describe("the pure helpers", function()
		t.it("runs the dots' 24 frames over the 1.2 s wave, one dot after another", function()
			t.expect(V2.dotFrame(0)).toBe(0)
			t.expect(V2.dotFrame(T.DotCycle - 0.001)).toBe(T.DotFrames - 1)
			t.expect(V2.dotFrame(T.DotCycle + 0.06)).toBe(1)
			t.expect(V2.dotBump(0, 1)).toBe(0)
			t.expect(V2.dotBump(0.3, 1)).toBeCloseTo(1, 1e-6)
			t.expect(V2.dotBump(0.5, 2)).toBeCloseTo(1, 1e-6)
			t.expect(V2.dotBump(1.1, 3)).toBe(0) -- the cycle ends with three clean dots
		end)

		t.it("stamps a label change 1.3 -> 0.96 -> 1", function()
			t.expect(V2.stamp(0)).toBeCloseTo(1.3, 1e-6)
			t.expect(V2.stamp(0.1)).toBeCloseTo(0.96, 1e-6)
			t.expect(V2.stamp(T.StampDur)).toBe(1)
			t.expect(V2.stamp(-1)).toBe(1)
		end)

		t.it("says the mode and the map: 2V2 DUEL, SOLO FREE FOR ALL, CAPTURE THE FLAG, STARTER ARENA 3V3", function()
			t.expect(V2.modeText(DUEL)).toBe("2V2 DUEL")
			t.expect(V2.modeText({ QueueId = "Duels4v4" })).toBe("4V4 DUEL")
			t.expect(V2.modeText({ ModeId = "FreeForAll", Solo = true })).toBe("SOLO FREE FOR ALL")
			t.expect(V2.modeText({ QueueId = "QuickCaptureTheFlag" })).toBe("CAPTURE THE FLAG")
			t.expect(V2.modeText({ ModeId = "TeamDeathmatch", ModeName = "Team Battle" })).toBe("TEAM BATTLE")
			t.expect(V2.mapText({ MapId = "Starter3v3" })).toBe("STARTER ARENA 3V3")
			t.expect(V2.mapText({ MapId = "FooBar2" })).toBe("FOO BAR 2")
			t.expect(V2.modeText({})).toBeNil()
		end)

		t.it("builds the status line: lime mode + map, a return's reward line, BACK TO THE LOBBY", function()
			local a, b = V2.statusParts(DUEL)
			t.expect(a).toBe("2V2 DUEL")
			t.expect(b).toBe("  \u{00B7}  TIDEWATER")
			a, b = V2.statusParts({ Kind = "Return", RewardLine = "+60 COINS \u{00B7} quests saved" })
			t.expect(a).toBe("+60 COINS")
			t.expect(b).toBe("  \u{00B7}  quests saved")
			a, b = V2.statusParts({ Kind = "Return" })
			t.expect(a).toBe("BACK TO THE LOBBY")
			t.expect(b).toBe("")
			t.expect(V2.statusRich("2V2 DUEL", "  x")).toBe('<font color="#B2F02C">2V2 DUEL</font><font transparency="0.2">  x</font>')
		end)

		t.it("counts the trip from the teleport screen's ShownAt, else the server's SentAt; nil when unbelievable", function()
			t.expect(V2.tripElapsed(1000, 4000, nil, nil)).toBeCloseTo(3, 1e-9)
			t.expect(V2.tripElapsed(nil, 4000, 100, 104.5)).toBeCloseTo(4.5, 1e-9)
			t.expect(V2.tripElapsed(1000, 4000, 100, 150)).toBeCloseTo(3, 1e-9) -- ShownAt wins
			t.expect(V2.tripElapsed(5000, 4000, nil, nil)).toBeNil() -- a clock in the future
			t.expect(V2.tripElapsed(nil, 0, 0, T.TripMax + 1)).toBeNil()
			t.expect(V2.tripElapsed(nil, 0, nil, nil)).toBeNil()
		end)

		t.it("names the roster: WAITING FOR PLAYERS, ADDING BOTS, YOU VS BOTS", function()
			t.expect(V2.rosterLabel(seats(4, 3), 3)).toBe("WAITING FOR PLAYERS")
			t.expect(V2.rosterLabel(seats(4, 4), 4)).toBe("WAITING FOR PLAYERS")
			t.expect(V2.rosterLabel(seats(4, 2, true), 2)).toBe("ADDING BOTS")
			t.expect(V2.rosterLabel(seats(4, 4, true), 4)).toBe("YOU VS BOTS")
		end)
	end)

	t.describe("the teleport screen (Variant Teleport)", function()
		t.it("shows TELEPORTING over the tint, no card, no logo, no number; turns solid by itself; steps the bar to 40 %", function()
			local screen, holder = newScreen({ Variant = "Teleport", Hint = DUEL, Dev = "Liam", Line = V2.TeleportTips.Duel, Watch = false })
			local fired = {}
			screen.Revealing:Connect(function()
				table.insert(fired, "Revealing")
			end)
			screen.Done:Connect(function()
				table.insert(fired, "Done")
			end)
			screen:StepAt(0)
			local info = screen:Inspect()
			t.expect(info.Variant).toBe("Teleport")
			t.expect(info.Label).toBe("TELEPORTING")
			t.expect(info.Number).toBe("")
			t.expect(info.Solid).toBe(0)
			t.expect(screen.Gui.Name).toBe("TeleportScreen")
			t.expect(screen.Gui.DisplayOrder).toBe(T.TeleportOrder)
			t.expect(screen.Gui.Fader.Tint.Visible).toBe(true)
			t.expect(screen.Gui.Fader.Board.Card.Visible).toBe(false)
			t.expect(screen.Gui.Fader.Board.Logo.Visible).toBe(false)
			t.expect(string.find(screen.Gui.Fader.Board.Loading.Status.Text, "2V2 DUEL", 1, true) ~= nil).toBe(true)
			run(screen, STEP, T.SolidAfter + T.SolidDur + 0.8)
			info = screen:Inspect()
			t.expect(info.Solid).toBeCloseTo(1, 1e-6)
			t.expect(screen.Gui.Fader.Tint.Visible).toBe(false)
			t.expect(info.Fill).toBeCloseTo(0.4, 0.02)
			t.expect(info.Line).toBe(V2.TeleportTips.Duel)
			t.expect(screen.Gui.Fader.Board.Dots.Visible).toBe(true)
			t.expect(screen.Gui.Fader.Board.Dots.Sheet.Visible).toBe(true)
			run(screen, T.SolidAfter + T.SolidDur + 0.8 + STEP, 12)
			t.expect(screen:Inspect().ReadyAt).toBeNil() -- it never reveals by itself
			task.wait() -- the events run deferred in this place
			t.expect(fired).toEqual({})
			screen:Destroy()
			holder:Destroy()
		end)

		t.it("goes back to the tint with the retry note, and solid again", function()
			local screen, holder = newScreen({ Variant = "Teleport", Hint = DUEL, Dev = "Liam", Watch = false })
			run(screen, 0, 2.5)
			screen:SetSolid(false)
			screen:SetNote(V2.RetryNote)
			run(screen, 2.5 + STEP, 3.2)
			t.expect(screen:Inspect().Solid).toBeCloseTo(0, 1e-6)
			t.expect(screen.Gui.Fader.Board.Loading.Status.Text).toBe(V2.RetryNote)
			screen:SetSolid(true)
			screen:SetNote(nil)
			run(screen, 3.2 + STEP, 3.9)
			t.expect(screen:Inspect().Solid).toBeCloseTo(1, 1e-6)
			t.expect(string.find(screen.Gui.Fader.Board.Loading.Status.Text, "TIDEWATER", 1, true) ~= nil).toBe(true)
			screen:Destroy()
			holder:Destroy()
		end)

		t.it("says RETURNING TO LOBBY and the reward line on the way back", function()
			local screen, holder = newScreen({ Variant = "Teleport", Hint = { Kind = "Return", RewardLine = "+60 COINS \u{00B7} quests saved" }, Watch = false })
			run(screen, 0, 1)
			t.expect(screen:Inspect().Label).toBe("RETURNING TO LOBBY")
			t.expect(string.find(screen.Gui.Fader.Board.Loading.Status.Text, "+60 COINS", 1, true) ~= nil).toBe(true)
			screen:Destroy()
			holder:Destroy()
		end)

		t.it("poses a travel picture: solid, the line typed in full, a still dots frame, stamped for the arrival", function()
			local snap, holder = travelCopy(DUEL, 2.2)
			t.expect(snap.Name).toBe("TeleportScreen")
			t.expect(snap.DisplayOrder).toBe(1000)
			t.expect(snap.Fader.Tint.Visible).toBe(false)
			t.expect(snap.Fader.Backdrop.BackgroundTransparency).toBe(0)
			t.expect(snap.Fader.Board.Bubble.Text.MaxVisibleGraphemes).toBe(-1)
			t.expect(snap.Fader.Board.Dots.Sheet.Visible).toBe(true)
			t.expect(type(snap:GetAttribute("ShownAt"))).toBe("number")
			t.expect(snap:GetAttribute("TeleportDev")).toBe("Night")
			t.expect(snap:GetAttribute("TeleportLabel")).toBe("TELEPORTING")
			t.expect(snap:GetAttribute("TeleportGuiT")).toBeCloseTo(2.2, 0.05)
			t.expect(snap:FindFirstChild("TeleportMeta") ~= nil).toBe(true)
			local info = V2.readArriving(snap) :: any
			t.expect(info.Dev).toBe("Night")
			t.expect(info.Label).toBe("TELEPORTING")
			t.expect(info.Fill).toBeGreaterThan(0.25)
			holder:Destroy()
		end)

		t.it("reads a copy back from its parts when the stamps did not travel", function()
			local snap, holder = travelCopy(DUEL, 2.2)
			for name in snap:GetAttributes() do
				snap:SetAttribute(name, nil)
			end
			(snap:FindFirstChild("TeleportMeta") :: Instance):Destroy()
			local info = V2.readArriving(snap) :: any
			t.expect(info.Dev).toBe("Night")
			t.expect(info.Label).toBe("TELEPORTING")
			t.expect(info.Line ~= nil).toBe(true)
			t.expect(info.Fill).toBeGreaterThan(0.25)
			t.expect(info.ShownAt).toBeNil()
			t.expect(V2.readArriving(Instance.new("ScreenGui"))).toBeNil()
			holder:Destroy()
		end)
	end)

	t.describe("arriving on a match server (Variant Match)", function()
		t.it("takes over from the copy: same dev, clock and fill; LOADING; the dots pop into the logo", function()
			local snap, holder = travelCopy(DUEL, 2.4, "Night")
			local fill0 = snap:GetAttribute("TeleportFill") :: number
			local screen, holder2 = newScreen({ Variant = "Match", Hint = DUEL, Arriving = snap })
			screen:StepAt(0)
			local info = screen:Inspect()
			t.expect(snap.Parent).toBeNil() -- the copy goes in the take-over's frame
			t.expect(info.Inherited).toBe(true)
			t.expect(info.Dev).toBe("Night")
			t.expect(info.Clock).toBeCloseTo(2.4, 0.05)
			t.expect(info.Label).toBe("TELEPORTING")
			t.expect(info.Fill).toBeGreaterThanOrEqual(fill0 - 1e-6)
			t.expect(screen.Gui.Enabled).toBe(true)
			run(screen, STEP, T.ArriveLabel + 0.04)
			t.expect(screen:Inspect().Label).toBe("LOADING")
			t.expect(string.match(screen:Inspect().Number, "^%d+%%$") ~= nil).toBe(true)
			run(screen, T.ArriveLabel + 0.04 + STEP, T.PopAt + 0.03)
			t.expect(screen.Gui.Fader.Board.Dots.Sheet.Visible).toBe(false)
			t.expect(screen.Gui.Fader.Board.Dots.Pop1.Visible).toBe(true)
			run(screen, T.PopAt + 0.03 + STEP, T.ArriveLogo + 0.1)
			t.expect(screen.Gui.Fader.Board.Logo.Visible).toBe(true)
			t.expect(screen.Gui.Fader.Board.Card.Visible).toBe(false)
			t.expect(screen:Inspect().Line).toBe(V2.ArriveLines.Match)
			screen:Destroy()
			holder:Destroy()
			holder2:Destroy()
		end)

		t.it("follows Join, Boot, Save, Roster, Pictures (no lobby on a match server)", function()
			local screen, holder = newScreen({ Variant = "Match", Hint = DUEL })
			local stages = screen:Inspect().Stages
			t.expect(stages.Roster ~= nil).toBe(true)
			t.expect(stages.Lobby).toBeNil()
			screen:Finish("Lobby") -- LoadingController's lobby report: ignored here
			t.expect(screen:Inspect().Stages.Lobby).toBeNil()
			screen:Destroy()
			holder:Destroy()
		end)

		t.it("splits the bar into seats: WAITING FOR PLAYERS 3/4 -> 4/4, READY held to the trip's 10 s minimum", function()
			local snap, holder = travelCopy(DUEL, 2.2)
			snap:SetAttribute("ShownAt", DateTime.now().UnixTimestampMillis - 3000) -- the teleport screen showed 3 s ago
			local screen, holder2 = newScreen({ Variant = "Match", Hint = DUEL, Arriving = snap })
			local labels, readyAt = {}, nil
			run(screen, 0, 12, function(at: number)
				if at >= 0.5 then
					screen:Finish("Save")
					screen:Finish("Pictures")
				end
				if at >= 1.0 then
					screen:SetRoster(seats(4, if at >= 1.5 then 4 else 3))
				end
				if at >= 1.6 then
					screen:Finish("Roster")
				end
				local info = screen:Inspect()
				local key = tostring(info.Label) .. " " .. tostring(info.Number)
				if labels[#labels] ~= key then
					table.insert(labels, key)
				end
				if readyAt == nil and info.ReadyAt ~= nil then
					readyAt = at
				end
			end)
			t.expect(table.find(labels, "WAITING FOR PLAYERS 3/4") ~= nil).toBe(true)
			t.expect(table.find(labels, "WAITING FOR PLAYERS 4/4") ~= nil).toBe(true)
			t.expect(table.find(labels, "READY! 4/4") ~= nil).toBe(true)
			-- 10 s from the teleport screen's first frame: 3 s gone, then ReadyHold + FadeDur to the end
			local expected = 10 - 3 - T.ReadyHold - T.FadeDur
			t.expect(readyAt).toBeGreaterThanOrEqual(expected - 0.15)
			t.expect(readyAt).toBeLessThanOrEqual(expected + 0.3)
			t.expect(screen:IsDone()).toBe(true)
			screen:Destroy()
			holder:Destroy()
			holder2:Destroy()
		end)

		t.it("shows the seats: YOU on the first, a seat's ink only once its player is in", function()
			local snap, holder = travelCopy(DUEL, 2.2)
			local screen, holder2 = newScreen({ Variant = "Match", Hint = DUEL, Arriving = snap })
			run(screen, 0, 1.4, function(at: number)
				if at >= 0.5 then
					screen:Finish("Save")
				end
				if at >= 1.0 then
					screen:SetRoster(seats(4, 3))
				end
			end)
			local segments = screen.Gui.Fader.Board.Loading.Segments
			t.expect(segments.Visible).toBe(true)
			t.expect(segments.Seg1.Ink.Visible).toBe(true)
			t.expect(segments.Seg1.Ink.You.Visible).toBe(true)
			t.expect(segments.Seg2.Ink.You.Visible).toBe(false)
			t.expect(segments.Seg4.Ink.Visible).toBe(false)
			t.expect(segments.Seg5.Visible).toBe(false)
			screen:Destroy()
			holder:Destroy()
			holder2:Destroy()
		end)

		t.it("against bots: ADDING BOTS, a seat every BotGap s, then YOU VS BOTS", function()
			local snap, holder = travelCopy(DUEL, 2.2)
			local screen, holder2 = newScreen({ Variant = "Match", Hint = DUEL, Arriving = snap, MinSeconds = 0 })
			local seen: { [string]: number } = {}
			run(screen, 0, 6, function(at: number)
				if at >= 0.5 then
					screen:Finish("Save")
					screen:Finish("Pictures")
				end
				screen:SetRoster(seats(4, if at >= 1.0 then 4 else 1, true))
				if at >= 1.0 then
					screen:Finish("Roster")
				end
				local info = screen:Inspect()
				local key = tostring(info.Label) .. " " .. tostring(info.Number)
				if seen[key] == nil then
					seen[key] = at
				end
			end)
			t.expect(seen["WAITING FOR PLAYERS 1/4"] ~= nil).toBe(true)
			t.expect(seen["ADDING BOTS 2/4"] ~= nil).toBe(true)
			t.expect(seen["ADDING BOTS 3/4"] ~= nil).toBe(true)
			t.expect(seen["YOU VS BOTS 4/4"] ~= nil).toBe(true)
			t.expect(seen["ADDING BOTS 3/4"] - seen["ADDING BOTS 2/4"]).toBeCloseTo(T.BotGap, STEP + 1e-6)
			t.expect(seen["READY! 4/4"]).toBeGreaterThanOrEqual(seen["YOU VS BOTS 4/4"] + T.RosterHold - STEP)
			screen:Destroy()
			holder:Destroy()
			holder2:Destroy()
		end)

		t.it("never holds the player out of a live match: READY without the minimum once the roster says Live", function()
			local snap, holder = travelCopy(DUEL, 2.2)
			local screen, holder2 = newScreen({ Variant = "Match", Hint = DUEL, Arriving = snap })
			local readyAt = nil
			run(screen, 0, 9, function(at: number)
				if at >= 0.3 then
					screen:Finish("Save")
					screen:Finish("Pictures")
					screen:Finish("Roster")
				end
				local roster = seats(4, 4)
				roster.Live = at >= 0.3
				screen:SetRoster(roster)
				if readyAt == nil and screen:Inspect().ReadyAt ~= nil then
					readyAt = at
				end
			end)
			-- the trip began a moment ago (10 s minimum): without Live this would wait ~9 s
			t.expect(readyAt).toBeLessThan(4)
			screen:Destroy()
			holder:Destroy()
			holder2:Destroy()
		end)

		t.it("stops waiting for players at the roster's own timeout (the server's 20 s wait + 5)", function()
			local screen, holder = newScreen({ Variant = "Match", Hint = DUEL, MinSeconds = 0 })
			local readyAt = nil
			local at = 0
			while at <= 40 and readyAt == nil do
				if at >= 0.5 then
					screen:Finish("Save")
					screen:Finish("Pictures")
				end
				screen:StepAt(at)
				if screen:Inspect().ReadyAt ~= nil then
					readyAt = at
				end
				at += 0.25
			end
			t.expect(readyAt).toBeGreaterThanOrEqual(25)
			t.expect(readyAt).toBeLessThanOrEqual(27)
			t.expect(screen:Inspect().Stages.Roster.TimedOut).toBe(true)
			screen:Destroy()
			holder:Destroy()
		end)

		t.it("leaves by the 45 s cap whatever happens", function()
			local screen, holder = newScreen({
				Variant = "Match", Hint = DUEL, MinSeconds = 0,
				Loaded = function(): boolean
					return false -- the join never finishes
				end,
			})
			local readyAt = nil
			local at = 0
			while at <= 50 and readyAt == nil do
				screen:StepAt(at)
				if screen:Inspect().ReadyAt ~= nil then
					readyAt = at
				end
				at += 0.25
			end
			t.expect(readyAt).toBeGreaterThanOrEqual(LoadingScreen.Times.Cap)
			t.expect(readyAt).toBeLessThanOrEqual(LoadingScreen.Times.Cap + 0.5)
			t.expect(screen:Inspect().Capped).toBe(true)
			screen:Destroy()
			holder:Destroy()
		end)

		t.it("skips the roster for a drop-in (Late) and counts a copy-less arrival from SentAt", function()
			local hint = table.clone(DUEL) :: any
			hint.Late = true
			hint.SentAt = Workspace:GetServerTimeNow() - 4
			local screen, holder = newScreen({ Variant = "Match", Hint = hint, Fake = 1.0, Watch = false })
			t.expect(screen:Inspect().Stages.Roster.Done).toBe(true)
			local readyAt = nil
			run(screen, 0, 9, function(at: number)
				if readyAt == nil and screen:Inspect().ReadyAt ~= nil then
					readyAt = at
				end
			end)
			t.expect(screen:Inspect().Inherited).toBe(false)
			t.expect(screen:Inspect().TripElapsed).toBeCloseTo(4, 0.5)
			local expected = 10 - 4 - T.ReadyHold - T.FadeDur
			t.expect(readyAt).toBeGreaterThanOrEqual(expected - 0.6)
			t.expect(readyAt).toBeLessThanOrEqual(expected + 0.6)
			screen:Destroy()
			holder:Destroy()
		end)
	end)

	t.describe("arriving back in a lobby (Variant Return)", function()
		t.it("takes over RETURNING TO LOBBY, follows the lobby's stages, and reveals (the lobby's gate opens)", function()
			local snap, holder = travelCopy({ Kind = "Return", RewardLine = "+60 COINS \u{00B7} quests saved" }, 2.0)
			local screen, holder2 = newScreen({ Variant = "Return", Hint = { Kind = "Return" }, Arriving = snap, Fake = 1.0, MinSeconds = 0 })
			local fired = {}
			screen.Revealing:Connect(function()
				table.insert(fired, "Revealing")
			end)
			screen.Done:Connect(function()
				table.insert(fired, "Done")
			end)
			screen:StepAt(0)
			t.expect(screen:Inspect().Label).toBe("RETURNING TO LOBBY")
			t.expect(screen:Inspect().Stages.Lobby ~= nil).toBe(true)
			t.expect(string.find(screen.Gui.Fader.Board.Loading.Status.Text, "+60 COINS", 1, true) ~= nil).toBe(true)
			run(screen, STEP, 8)
			task.wait() -- the events run deferred in this place
			t.expect(fired).toEqual({ "Revealing", "Done" })
			screen:Destroy()
			holder:Destroy()
			holder2:Destroy()
		end)
	end)

	t.describe("the core's stage lists", function()
		t.it("has the Match stages (Roster instead of Lobby) and keeps a list per progress state", function()
			local names = {}
			local total = 0
			for _, spec in LoadingScreen.MatchStages do
				table.insert(names, spec.Name)
				total += spec.Weight
			end
			t.expect(names).toEqual({ "Join", "Boot", "Save", "Roster", "Pictures" })
			t.expect(total).toBeCloseTo(1, 1e-9)
			local P = LoadingScreen.Progress
			local state = P.new(LoadingScreen.MatchStages)
			P.finish(state, "Lobby", 0)
			t.expect(state.Stages.Lobby).toBeNil()
			for _, name in names do
				P.finish(state, name, 1)
			end
			t.expect(P.complete(state)).toBe(true)
			t.expect(P.target(state)).toBeCloseTo(1, 1e-9)
			local join = P.new()
			t.expect(join.Stages.Lobby ~= nil).toBe(true) -- the join's list is unchanged
			t.expect(join.Stages.Roster).toBeNil()
		end)

		t.it("makes a teleport screen only in Style V2 with the parts (LoadingScreen.NewTeleport)", function()
			local holder = Instance.new("Folder")
			local screen = LoadingScreen.NewTeleport({ Hint = DUEL, Parent = holder, Manual = true, Dev = "Liam" })
			t.expect(screen ~= nil).toBe(true)
			t.expect((screen :: any).Variant).toBe("Teleport")
			;(screen :: any):Destroy()
			holder:Destroy()
		end)
	end)

	t.describe("MatchTripController's words (the match start's mode line, the return's reward line)", function()
		local MatchTripController = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchTripController) :: any
		t.it("says TIDEWATER · 2V2 DUEL: the white map, a dot, the lime mode", function()
			local line = MatchTripController.modeLine(DUEL, V2) :: string
			local plain = string.gsub(line, "<[^>]*>", "")
			t.expect(plain).toBe("TIDEWATER  \u{00B7}  2V2 DUEL")
			t.expect(string.find(line, '<font color="#B2F02C">2V2 DUEL</font>', 1, true) ~= nil).toBe(true)
			t.expect(MatchTripController.modeLine({}, V2)).toBeNil()
		end)

		t.it("pays the return's line from the match's coins: +60 COINS · quests saved, none without a gain", function()
			t.expect(MatchTripController.rewardLine(100, 160)).toBe("+60 COINS \u{00B7} quests saved")
			t.expect(MatchTripController.rewardLine(100, 100)).toBeNil()
			t.expect(MatchTripController.rewardLine(nil, 160)).toBeNil()
		end)
	end)

	t.describe("LoadingController.rosterSnapshot (the seats)", function()
		local LoadingController = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LoadingController) :: any
		local function colour(teamId: number): Color3?
			return if teamId == 2 then Color3.fromRGB(10, 200, 10) else nil
		end

		t.it("puts your team first and YOU first in it; bots take the empty seats once everyone is in", function()
			local snap = LoadingController.rosterSnapshot({
				Size = 4, TeamSize = 2, Expected = 3, Ready = 2, Started = false, LocalUserId = 7, LocalTeam = 2,
				Players = { { UserId = 3, TeamId = 1 }, { UserId = 9, TeamId = 2 }, { UserId = 7, TeamId = 2 } },
				TeamColor = colour,
			}) :: any
			t.expect(snap.Total).toBe(4)
			t.expect(snap.Live).toBe(false)
			t.expect(snap.Slots[1].You).toBe(true)
			t.expect(snap.Slots[1].Ink).toEqual(Color3.fromRGB(10, 200, 10))
			t.expect(snap.Slots[2].In).toBe(true)
			t.expect(snap.Slots[2].You).toBe(false)
			t.expect(snap.Slots[3].In).toBe(true)
			t.expect(snap.Slots[3].Ink).toEqual(TANGERINE) -- no team colour yet: the fallback
			t.expect(snap.Slots[4].In).toBe(false) -- a human is still coming
			t.expect(snap.Slots[4].Bot).toBe(true)
			local started = LoadingController.rosterSnapshot({
				Size = 4, TeamSize = 2, Expected = 3, Ready = 2, Started = true, LocalUserId = 7, LocalTeam = 2,
				Players = { { UserId = 3, TeamId = 1 }, { UserId = 9, TeamId = 2 }, { UserId = 7, TeamId = 2 } },
			}) :: any
			t.expect(started.Slots[4].In).toBe(true)
		end)

		t.it("free-for-all: you in lime, the others lavender, bots grey; nothing without a size", function()
			local snap = LoadingController.rosterSnapshot({
				Size = 6, Expected = 2, Ready = 2, LocalUserId = 5,
				Players = { { UserId = 8, TeamId = 0 }, { UserId = 5, TeamId = 0 } },
			}) :: any
			t.expect(#snap.Slots).toBe(6)
			t.expect(snap.Slots[1].You).toBe(true)
			t.expect(snap.Slots[1].Ink).toEqual(Color3.fromRGB(178, 240, 44))
			t.expect(snap.Slots[2].Ink).toEqual(Color3.fromRGB(201, 195, 255))
			t.expect(snap.Slots[6].Bot).toBe(true)
			t.expect(snap.Slots[6].In).toBe(true) -- every expected human is in: the bots seat
			t.expect(LoadingController.rosterSnapshot({ Players = {} })).toBeNil()
		end)
	end)
end
