--!strict
-- MatchEnd/Top5PlayersScreen — the top-5 cards binder (match end build, helper D, 2026-10-09; CONTRACT.md §7.3) on
-- a clone of the Top5PlayersScreen template in a non-Archivable folder (its Screen laid out at 1920 x 1080): the
-- template parts (with helper D's additions), hidden at bind, the texts after Prepare for 0-5 entries, the pop
-- order (#n first … #1 last), the count-up, YOU, the award roll and cycle, GetCardPoints, LOBBY (hidden and inert
-- until it appears, then onLobby), the XP strip and LEVEL UP!, long names on 4K (UiScale's BigText labels fitted to
-- their box), purity, Reset and Destroy. Accolades.describe is stubbed (Prepare's Describe), so the spec does not
-- depend on helper A's module.
-- (Top 3 build, t3-screen, 2026-10-21; reference/top3_show/build/screen/CHANGES.md) Retargeted to the rollback: the
-- binder is Screens.Top5PlayersScreenV1 (the Top5PlayersScreen module is now the dispatcher) on the 10-09 template —
-- parked as Drafts.Top5PlayersScreen_Top5 after the Top3 swap, else the live screen while it still carries the top-5
-- mark (Figma 634:581, no Version "Top3") — so the rollback stays tested before and after the swap.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local TextService = game:GetService("TextService")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Client = StarterPlayer.StarterPlayerScripts.Client
local UIController = Client.Controllers.UIController
local Top5PlayersScreen = require(UIController.MatchHud.Screens.Top5PlayersScreenV1)
local ResultsTimeline = require(UIController.MatchHud.Models.ResultsTimeline)
local JudgeScreen = require(UIController.Widgets.JudgeScreen)
local UiFx = require(Client.UI.UiFx)
local UiScale = require(Client.UI.UiScale)
local MatchEndConfig = require(ReplicatedStorage.Shared.Config.MatchEndConfig)

local TOP5 = MatchEndConfig.Top5
local AWARDS = MatchEndConfig.Awards
local REST = 10 -- every card landed, the strip counted, LEVEL UP! in
local LIME = Color3.fromHex("#a6f01a")
local GRAPE = Color3.fromHex("#8a3cff")
local WHITE = Color3.new(1, 1, 1)
local COLORS = { [1] = LIME, [2] = GRAPE }

local REASONS: { [string]: { string } } = {
	Mvp = { "MVP", "Top score!" },
	Mercenary = { "Mercenary", "Got %d kills!" },
	TeamPlayer = { "Team Player", "%d assists!" },
	Survivor = { "Survivor", "Only %d deaths!" },
	Top5 = { "Top 5", "Top 5 finish!" },
}

local function describe(id: string, value: number): (string, string)
	local item = REASONS[id]
	if item == nil then
		return "", ""
	end
	return item[1], string.format(item[2], value)
end

local function entry(id: number, team: number, rank: number, score: number, kills: number, deaths: number, assists: number, awards: { string }, values: { number }): any
	return {
		CombatantId = id,
		TeamId = team,
		Rank = rank,
		Score = score,
		Kills = kills,
		Deaths = deaths,
		Assists = assists,
		Captures = 0,
		Returns = 0,
		Headshots = 0,
		Dominations = 0,
		BestStreak = 0,
		Awards = awards,
		AwardValues = values,
		DisplayName = "Bot" .. id,
	}
end

local ENTRIES = {
	entry(12, 1, 1, 2350, 14, 6, 10, { "Mvp", "Mercenary", "TeamPlayer" }, { 2350, 14, 10 }),
	entry(4, 2, 2, 1950, 20, 12, 5, { "Mercenary", "TeamPlayer" }, { 20, 5 }),
	entry(7, 1, 3, 1800, 22, 20, 2, { "Mercenary" }, { 22 }),
	entry(2, 2, 4, 900, 9, 3, 1, { "Mercenary", "Survivor" }, { 9, 3 }),
	entry(9, 1, 5, 300, 3, 0, 0, { "Top5" }, { 0 }),
}

local NAMES: { [number]: string } = { [12] = "NightCode", [4] = "LiamBorn", [7] = "Milkyway", [2] = "A1STEAKO", [9] = "diff" }

local function nameOf(id: number): string
	return NAMES[id] or ""
end

-- The 10-09 template: Drafts.Top5PlayersScreen_Top5 (parked by the Top3 swap), else the live screen while it carries the
-- top-5 mark (Figma "… Top5Players (634:581)", not Version "Top3"), else the old draft.
local OLD_MARK = "Top5Players (634:581)"
local function isTop5(gui: Instance?): boolean
	return gui ~= nil
		and gui:IsA("ScreenGui")
		and gui:GetAttribute("Version") ~= "Top3"
		and string.find(tostring(gui:GetAttribute("Figma") or ""), OLD_MARK, 1, true) ~= nil
end

local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local drafts = ui:FindFirstChild("Drafts")
	local parked = if drafts ~= nil then drafts:FindFirstChild("Top5PlayersScreen_Top5") else nil
	if isTop5(parked) then
		return parked :: ScreenGui
	end
	local live = ui:FindFirstChild("Top5PlayersScreen")
	if isTop5(live) then
		return live :: ScreenGui
	end
	local draft = if drafts ~= nil then drafts:FindFirstChild("Top5PlayersScreen") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") and draft:GetAttribute("Version") ~= "Top3" then draft else nil
end

local function node(root: Instance?, path: string): any
	local current: Instance? = root
	for name in string.gmatch(path, "[^%.]+") do
		current = if current ~= nil then current:FindFirstChild(name) else nil
	end
	return current
end

local function text(root: Instance?, path: string): string
	local label = node(root, path .. ".Text")
	return if label ~= nil then label.Text else ""
end

-- A clone laid out at 1920 x 1080 (or `size`: its Screen at a fixed size), bound.
local function rig(onLobby: (() -> ())?, size: Vector2?): (Top5PlayersScreen.Top5PlayersScreen, ScreenGui, Folder)
	local host = Instance.new("Folder")
	host.Name = "Top5PlayersScreenSpec"
	host.Archivable = false
	local gui = (template() :: ScreenGui):Clone()
	local screen = gui:FindFirstChild("Screen") :: Frame
	local px = size or Vector2.new(1920, 1080)
	screen.AnchorPoint = Vector2.new(0, 0)
	screen.Position = UDim2.fromOffset(0, 0)
	screen.Size = UDim2.fromOffset(px.X, px.Y)
	gui.Parent = host
	return Top5PlayersScreen.new(gui, onLobby), gui, host
end

local function prepared(count: number?, localId: number?): (Top5PlayersScreen.Top5PlayersScreen, ScreenGui, Folder)
	local screen, gui, host = rig()
	screen:Prepare({
		Entries = table.move(ENTRIES, 1, count or 5, 1, {}),
		NameOf = nameOf,
		LocalId = localId,
		Colors = COLORS,
		Describe = describe,
	})
	return screen, gui, host
end

local function cleanup(screen: Top5PlayersScreen.Top5PlayersScreen, host: Folder)
	screen:Destroy()
	host:Destroy()
end

return function(t: TestKit.Context)
	t.describe("Top5PlayersScreen template", function()
		t.it("has every part the binder drives (cards, awards, YOU, LOBBY, XP strip)", function()
			local gui = template()
			t.expect(gui).never.toBeNil()
			for index = 1, 5 do
				local place = "Screen.Place" .. index
				for _, path in {
					".PlayerName.Text",
					".PlayerName.Shadow",
					".Rank.Text",
					".Stats.Panel.Art",
					".Stats.Panel.ScoreRow.Value.Text",
					".Stats.Panel.KillsRow.Value.Text",
					".Stats.Panel.AssistsRow.Value.Text",
					".Stats.Panel.DeathsRow.Value.Text",
					".Award.Title.Text",
					".Award.Title.Shadow",
					".Award.Reason.Text",
					".Award.Reason.Shadow",
					".YouTag.Text",
				} do
					if node(gui, place .. path) == nil then
						t.fail("the template is missing " .. place .. path)
					end
				end
			end
			t.expect((node(gui, "Screen.LobbyBtn") :: Instance):IsA("GuiButton")).toBe(true)
			t.expect(node(gui, "Screen.XpStrip.Text")).never.toBeNil()
			t.expect(node(gui, "Screen.XpStrip.LevelUp.Text")).never.toBeNil()
			-- the additions follow the template rules
			for _, path in { "Screen.Place1.Award", "Screen.Place1.YouTag", "Screen.LobbyBtn", "Screen.XpStrip" } do
				local part = node(gui, path) :: GuiObject
				t.expect(part.AnchorPoint).toEqual(Vector2.new(0.5, 0.5))
				t.expect(type(part:GetAttribute("Note"))).toBe("string")
			end
		end)

		t.it("binds with everything hidden and LOBBY not clickable", function()
			local screen, gui, host = rig()
			t.expect(screen:Inspect().Built).toBe(true)
			t.expect((node(gui, "Screen.Place1.PlayerName.Text") :: TextLabel).TextTransparency).toBe(1)
			t.expect((node(gui, "Screen.Place1.Stats.Panel.Art") :: ImageLabel).ImageTransparency).toBe(1)
			t.expect((node(gui, "Screen.LobbyBtn") :: GuiButton).Visible).toBe(false)
			t.expect((node(gui, "Screen.XpStrip") :: GuiObject).Visible).toBe(false)
			cleanup(screen, host)
		end)
	end)

	t.describe("Top5PlayersScreen texts", function()
		t.it("Prepare writes names, ranks and the final stats; unused places hide (0-5 entries)", function()
			for count = 0, 5 do
				local screen, gui, host = prepared(count)
				t.expect(screen:Inspect().Count).toBe(count)
				for index = 1, 5 do
					local place = node(gui, "Screen.Place" .. index) :: GuiObject
					t.expect(place.Visible).toBe(index <= count)
				end
				if count >= 1 then
					t.expect(text(gui, "Screen.Place1.PlayerName")).toBe("NightCode")
					t.expect((node(gui, "Screen.Place1.PlayerName.Shadow") :: TextLabel).Text).toBe("NightCode")
					t.expect(text(gui, "Screen.Place1.Rank")).toBe("1st")
					t.expect(text(gui, "Screen.Place1.Stats.Panel.ScoreRow.Value")).toBe("2,350")
					t.expect(text(gui, "Screen.Place1.Stats.Panel.KillsRow.Value")).toBe("14")
					t.expect(text(gui, "Screen.Place1.Stats.Panel.AssistsRow.Value")).toBe("10")
					t.expect(text(gui, "Screen.Place1.Stats.Panel.DeathsRow.Value")).toBe("6")
					t.expect(text(gui, "Screen.Place1.Award.Title")).toBe("MVP")
					t.expect(text(gui, "Screen.Place1.Award.Reason")).toBe("Top score!")
				end
				if count >= 5 then
					t.expect(text(gui, "Screen.Place5.PlayerName")).toBe("diff")
					t.expect(text(gui, "Screen.Place5.Rank")).toBe("5th")
					t.expect(text(gui, "Screen.Place4.Award.Reason")).toBe("Got 9 kills!")
				end
				cleanup(screen, host)
			end
		end)

		t.it("falls back to the entry's DisplayName when NameOf has none", function()
			local screen, gui, host = rig()
			screen:Prepare({ Entries = { ENTRIES[1] }, NameOf = function(_id: number): string
				return ""
			end, Colors = COLORS, Describe = describe })
			t.expect(text(gui, "Screen.Place1.PlayerName")).toBe("Bot12")
			cleanup(screen, host)
		end)
	end)

	t.describe("Top5PlayersScreen frames", function()
		t.it("hides everything before the cards (negative l too)", function()
			local screen, _gui, host = prepared()
			for _, l in { -5, -0.01, 0, TOP5.CardsAt - 0.001 } do
				screen:Render(l, false, { Xp = 120, Coins = 40 })
				local view = screen:Inspect()
				for index = 1, 5 do
					t.expect(view.Places[index].Alpha).toBe(0)
					t.expect(view.Places[index].ReasonAlpha).toBe(0)
				end
				t.expect(view.Lobby).toBe(false)
				t.expect(view.XpAlpha).toBe(0)
			end
			cleanup(screen, host)
		end)

		t.it("pops #n first … #1 last, CardStagger apart", function()
			for _, count in { 5, 3, 1 } do
				local screen, _gui, host = prepared(count)
				for rank = 1, count do
					local at = TOP5.CardsAt + TOP5.CardStagger * (count - rank)
					t.expect(Top5PlayersScreen.popAt(rank, count)).toBeCloseTo(at, 1e-9)
					screen:Render(at - 0.001, false, nil)
					t.expect(screen:Inspect().Places[rank].Alpha).toBe(0)
					screen:Render(at + 0.02, false, nil)
					local view = screen:Inspect()
					t.expect(view.Places[rank].Alpha).toBeGreaterThan(0)
					t.expect(view.Places[rank].Scale).toBeLessThan(1)
					for other = 1, rank - 1 do
						t.expect(view.Places[other].Alpha).toBe(0) -- better ranks come later
					end
				end
				cleanup(screen, host)
			end
		end)

		t.it("counts each card's stats up from 0 over CountUp", function()
			local screen, gui, host = prepared()
			local at = Top5PlayersScreen.popAt(3, 5)
			screen:Render(at, false, nil)
			t.expect(text(gui, "Screen.Place3.Stats.Panel.KillsRow.Value")).toBe("0")
			screen:Render(at + TOP5.CountUp * 0.3, false, nil)
			local middle = tonumber(text(gui, "Screen.Place3.Stats.Panel.KillsRow.Value")) :: number
			t.expect(middle).toBeGreaterThan(0)
			t.expect(middle).toBeLessThan(22)
			screen:Render(at + TOP5.CountUp, false, nil)
			t.expect(text(gui, "Screen.Place3.Stats.Panel.KillsRow.Value")).toBe("22")
			t.expect(text(gui, "Screen.Place3.Stats.Panel.ScoreRow.Value")).toBe("1,800")
			cleanup(screen, host)
		end)

		t.it("is at rest after the beats: the authored look", function()
			local screen, gui, host = prepared()
			screen:Render(REST, false, nil)
			local view = screen:Inspect()
			for index = 1, 5 do
				t.expect(view.Places[index].Alpha).toBe(1)
				t.expect(view.Places[index].Scale).toBe(1)
				t.expect(view.Places[index].ReasonAlpha).toBe(1)
			end
			local source = template() :: ScreenGui
			for _, path in { "Screen.Place2.PlayerName.Text", "Screen.Place2.Award.Reason.Text", "Screen.Place2.Rank.Shadow" } do
				t.expect((node(gui, path) :: TextLabel).TextTransparency).toBe((node(source, path) :: TextLabel).TextTransparency)
			end
			t.expect((node(gui, "Screen.Place2.Stats.Panel.Art") :: ImageLabel).ImageTransparency)
				.toBe((node(source, "Screen.Place2.Stats.Panel.Art") :: ImageLabel).ImageTransparency)
			cleanup(screen, host)
		end)

		t.it("is pure in time: the same l draws the same frame", function()
			local screen, _gui, host = prepared(5, 7)
			local xp = { Xp = 120, Coins = 40, LeveledUp = true }
			screen:Render(1.15, false, xp)
			local first = screen:Inspect()
			screen:Render(REST, false, xp)
			screen:Render(0.3, false, xp)
			screen:Render(1.15, false, xp)
			t.expect(screen:Inspect()).toEqual(first)
			cleanup(screen, host)
		end)

		t.it("Reset hides everything again (LOBBY not clickable)", function()
			local screen, gui, host = prepared()
			screen:Render(REST, false, { Xp = 120 })
			screen:Reset()
			local view = screen:Inspect()
			for index = 1, 5 do
				t.expect(view.Places[index].Alpha).toBe(0)
			end
			t.expect(view.Lobby).toBe(false)
			t.expect(view.Xp).toBeNil()
			t.expect((node(gui, "Screen.Place1.Award.Title.Text") :: TextLabel).TextTransparency).toBe(1)
			cleanup(screen, host)
		end)
	end)

	t.describe("Top5PlayersScreen YOU", function()
		t.it("marks the viewer's card: the name in their ink and the YOU sticker", function()
			local screen, gui, host = prepared(5, 7) -- rank 3, team 1 (lime)
			local view = screen:Inspect()
			for index = 1, 5 do
				t.expect(view.Places[index].You).toBe(index == 3)
				t.expect(view.Places[index].YouTag).toBe(index == 3)
			end
			t.expect((node(gui, "Screen.Place3.PlayerName.Text") :: TextLabel).TextColor3).toBe(LIME:Lerp(WHITE, 0.3))
			t.expect((node(gui, "Screen.Place3.PlayerName.Shadow") :: TextLabel).TextColor3)
				.toBe((node(template(), "Screen.Place3.PlayerName.Shadow") :: TextLabel).TextColor3)
			t.expect((node(gui, "Screen.Place3.YouTag") :: Frame).BackgroundColor3).toBe(LIME)
			t.expect((node(gui, "Screen.Place3.YouTag.Text") :: TextLabel).TextColor3).toBe(JudgeScreen.textOn(LIME))
			t.expect((node(gui, "Screen.Place1.PlayerName.Text") :: TextLabel).TextColor3)
				.toBe((node(template(), "Screen.Place1.PlayerName.Text") :: TextLabel).TextColor3)
			cleanup(screen, host)
		end)

		t.it("marks nobody when the viewer is not in the top 5, and a new Prepare clears the old mark", function()
			local screen, gui, host = prepared(5, 7)
			screen:Prepare({ Entries = ENTRIES, NameOf = nameOf, LocalId = 99, Colors = COLORS, Describe = describe })
			for index = 1, 5 do
				t.expect(screen:Inspect().Places[index].YouTag).toBe(false)
			end
			t.expect((node(gui, "Screen.Place3.PlayerName.Text") :: TextLabel).TextColor3)
				.toBe((node(template(), "Screen.Place3.PlayerName.Text") :: TextLabel).TextColor3)
			cleanup(screen, host)
		end)
	end)

	t.describe("Top5PlayersScreen awards", function()
		t.it("rolls like a slot machine, lands on the best award, then cuts to the next every CycleSeconds", function()
			local screen, _gui, host = prepared()
			local popAt = Top5PlayersScreen.popAt(1, 5)
			local landAt = Top5PlayersScreen.landAt(popAt, false)
			t.expect(landAt - popAt).toBeCloseTo(AWARDS.RollSeconds, 1e-9)
			-- the roll: never the landing title, the reason hidden, a new title every RollStep
			local seen: { [string]: boolean } = {}
			local step = AWARDS.RollStep
			local rolled = 0
			local l = popAt + step * 0.5
			while l < landAt do
				screen:Render(l, false, nil)
				local place = screen:Inspect().Places[1]
				t.expect(place.Award).never.toBe("MVP")
				t.expect(place.Award).never.toBe("")
				t.expect(place.ReasonAlpha).toBe(0)
				seen[place.Award] = true
				rolled += 1
				l += step
			end
			t.expect(rolled).toBe(Top5PlayersScreen.rollLength())
			-- landed: MVP, then Mercenary, Team Player, and around again
			local expected = { { "MVP", "Top score!" }, { "Mercenary", "Got 14 kills!" }, { "Team Player", "10 assists!" }, { "MVP", "Top score!" } }
			for cut, pair in expected do
				screen:Render(landAt + AWARDS.CycleSeconds * (cut - 1) + 0.05, false, nil)
				local place = screen:Inspect().Places[1]
				t.expect(place.Award).toBe(pair[1])
				t.expect(place.Reason).toBe(pair[2])
				t.expect(place.ReasonAlpha).toBe(1)
			end
			cleanup(screen, host)
		end)

		t.it("keeps a single award", function()
			local screen, _gui, host = prepared()
			local landAt = Top5PlayersScreen.landAt(Top5PlayersScreen.popAt(3, 5), false)
			for cut = 0, 3 do
				screen:Render(landAt + AWARDS.CycleSeconds * cut + 0.05, false, nil)
				t.expect(screen:Inspect().Places[3].Award).toBe("Mercenary")
				t.expect(screen:Inspect().Places[3].Reason).toBe("Got 22 kills!")
			end
			cleanup(screen, host)
		end)

		t.it("reduced motion: no roll, the best award at once (the cuts stay)", function()
			local screen, _gui, host = prepared()
			local popAt = Top5PlayersScreen.popAt(1, 5)
			screen:Render(popAt + 0.01, true, nil)
			local place = screen:Inspect().Places[1]
			t.expect(place.Award).toBe("MVP")
			t.expect(place.Scale).toBe(1)
			t.expect(place.ReasonAlpha).toBeGreaterThan(0)
			screen:Render(popAt + AWARDS.CycleSeconds + 0.05, true, nil)
			t.expect(screen:Inspect().Places[1].Award).toBe("Mercenary")
			cleanup(screen, host)
		end)

		t.it("rollTitles is seeded, skips the landing title and never repeats in a row", function()
			local pool = { "A", "B", "C", "MVP" }
			local first = Top5PlayersScreen.rollTitles(pool, "MVP", 8, 42)
			t.expect(first).toEqual(Top5PlayersScreen.rollTitles(pool, "MVP", 8, 42))
			t.expect(#first).toBe(8)
			for index, title in first do
				t.expect(title).never.toBe("MVP")
				if index > 1 then
					t.expect(title).never.toBe(first[index - 1])
				end
			end
			t.expect(#Top5PlayersScreen.rollTitles({ "MVP" }, "MVP", 5, 1)).toBe(0)
		end)
	end)

	t.describe("Top5PlayersScreen card points", function()
		t.it("gives one point per entry, in rank order, FeetGap above each card's award", function()
			for _, count in { 5, 3, 0 } do
				local screen, gui, host = prepared(count)
				local points = screen:GetCardPoints()
				t.expect(#points).toBe(count)
				for rank = 1, count do
					local place = node(gui, "Screen.Place" .. rank) :: GuiObject
					local award = node(place, "Award") :: GuiObject
					t.expect(points[rank].X).toBeCloseTo(place.AbsolutePosition.X + place.AbsoluteSize.X / 2, 0.01)
					t.expect(points[rank].Y).toBeCloseTo(award.AbsolutePosition.Y - TOP5.FeetGap, 0.01) -- 1080p: 1 px = 1 design px
					t.expect(points[rank].Y).toBeLessThan(place.AbsolutePosition.Y)
				end
				if count >= 3 then
					t.expect(points[1].Y).toBeGreaterThan(points[2].Y) -- the centre card is the lowest (nearest)
					t.expect(points[2].X).toBeLessThan(points[1].X) -- #2 left, #3 right
					t.expect(points[3].X).toBeGreaterThan(points[1].X)
				end
				cleanup(screen, host)
			end
		end)

		t.it("gives the rest pose while a card pops (the pop scale is undone)", function()
			local screen, _gui, host = prepared()
			local rest = screen:GetCardPoints()
			screen:Render(Top5PlayersScreen.popAt(1, 5) + 0.03, false, nil)
			t.expect(screen:Inspect().Places[1].Scale).never.toBe(1)
			local popping = screen:GetCardPoints()
			for rank = 1, 5 do
				t.expect(popping[rank].X).toBeCloseTo(rest[rank].X, 0.05)
				t.expect(popping[rank].Y).toBeCloseTo(rest[rank].Y, 0.05)
			end
			cleanup(screen, host)
		end)
	end)

	t.describe("Top5PlayersScreen LOBBY and XP", function()
		t.it("LOBBY is hidden and inert until ButtonsAt, then calls onLobby", function()
			local calls = 0
			local screen, gui, host = rig(function()
				calls += 1
			end)
			screen:Prepare({ Entries = ENTRIES, NameOf = nameOf, Colors = COLORS, Describe = describe })
			local lobby = node(gui, "Screen.LobbyBtn") :: GuiButton
			local buttons = screen:GetButtons()
			t.expect(#buttons).toBe(1)
			t.expect(buttons[1]).toBe(lobby)
			screen:Render(TOP5.ButtonsAt - 0.01, false, nil)
			t.expect(lobby.Visible).toBe(false)
			UiFx.Activate(lobby)
			t.expect(calls).toBe(0)
			screen:Render(TOP5.ButtonsAt + ResultsTimeline.Beats.XpFade, false, nil)
			t.expect(lobby.Visible).toBe(true)
			t.expect(screen:Inspect().LobbyAlpha).toBe(1)
			UiFx.Activate(lobby)
			t.expect(calls).toBe(1)
			screen:Reset()
			UiFx.Activate(lobby)
			t.expect(calls).toBe(1)
			screen:Destroy()
			UiFx.Activate(lobby)
			t.expect(calls).toBe(1)
			host:Destroy()
		end)

		t.it("the XP strip: hidden without a reward, counts from 0 at ButtonsAt, LEVEL UP! after the count", function()
			local screen, gui, host = prepared()
			local strip = node(gui, "Screen.XpStrip") :: GuiObject
			screen:Render(REST, false, nil)
			t.expect(strip.Visible).toBe(false)
			local xp = { Xp = 120, Coins = 40, LeveledUp = false }
			screen:Render(TOP5.ButtonsAt, false, xp)
			t.expect(strip.Visible).toBe(true)
			t.expect(text(gui, "Screen.XpStrip")).toBe("+0 XP  +0 COINS")
			t.expect((node(gui, "Screen.XpStrip.Shadow") :: TextLabel).Text).toBe("+0 XP  +0 COINS")
			screen:Render(TOP5.ButtonsAt + ResultsTimeline.Beats.XpCount * 0.4, false, xp)
			local middle = tonumber(string.match(text(gui, "Screen.XpStrip"), "^%+(%d+)")) :: number
			t.expect(middle).toBeGreaterThan(0)
			t.expect(middle).toBeLessThan(120)
			screen:Render(Top5PlayersScreen.levelAt(), false, xp)
			t.expect(text(gui, "Screen.XpStrip")).toBe("+120 XP  +40 COINS")
			t.expect(screen:Inspect().LevelUp).toBe(0)
			local leveled = { Xp = 1250, Coins = 0, LeveledUp = true }
			screen:Render(Top5PlayersScreen.levelAt() - 0.01, false, leveled)
			t.expect(screen:Inspect().LevelUp).toBe(0)
			screen:Render(Top5PlayersScreen.levelAt() + 0.02, false, leveled)
			local level = node(gui, "Screen.XpStrip.LevelUp") :: Frame
			local base = (node(template(), "Screen.XpStrip.LevelUp") :: Frame).Size
			local s = screen:Inspect().LevelScale :: number
			t.expect(s).toBeGreaterThan(1) -- it pops in (by Size: no UIScale over its FitLine labels)
			t.expect(level.Size.Y.Scale).toBeCloseTo(base.Y.Scale * s, 1e-6)
			t.expect(level:FindFirstChildOfClass("UIScale")).toBeNil()
			screen:Render(Top5PlayersScreen.levelAt() + 0.5, false, leveled)
			t.expect(screen:Inspect().LevelUp).toBe(1)
			t.expect(screen:Inspect().LevelScale).toBe(1)
			t.expect(level.Size).toEqual(base)
			t.expect(text(gui, "Screen.XpStrip")).toBe("+1,250 XP")
			t.expect(text(gui, "Screen.XpStrip.LevelUp")).toBe("LEVEL UP!")
			cleanup(screen, host)
		end)
	end)

	t.describe("Top5PlayersScreen big screens", function()
		t.it("fits a long name into its card on 4K (UiScale's BigText labels, also after a re-fit)", function()
			local screen, gui, host = rig(nil, Vector2.new(3840, 2160)) -- names are 116 px tall: BigText
			local labels = { node(gui, "Screen.Place1.PlayerName.Text") :: TextLabel, node(gui, "Screen.Place1.PlayerName.Shadow") :: TextLabel }
			local factor = UiScale.factor(Vector2.new(3840, 2160), 1920, 1080)
			for _, label in labels do
				UiScale.FitLine(label, factor) -- as UiScreens' UiScale.Attach does
				t.expect(label:FindFirstChild("BigText")).never.toBeNil()
			end
			local long = table.clone(ENTRIES[1])
			screen:Prepare({ Entries = { long }, NameOf = function(_id: number): string
				return "Milkyway_Long_Name20"
			end, Colors = COLORS, Describe = describe })
			screen:Render(REST, false, nil)
			for _, label in labels do
				local box = 100 * label.AbsoluteSize.X / label.AbsoluteSize.Y
				t.expect(label.TextSize).toBeLessThan(100)
				t.expect(TextService:GetTextSize(label.Text, label.TextSize, Enum.Font.FredokaOne, Vector2.new(1e5, 1e5)).X)
					.toBeLessThanOrEqual(box)
			end
			local fitted = labels[1].TextSize
			UiScale.FitLine(labels[1], factor) -- a resize: drawn at 100 again, then fitted back (deferred signal)
			task.wait()
			t.expect(labels[1].TextSize).toBe(fitted)
			cleanup(screen, host)
		end)
	end)
end
