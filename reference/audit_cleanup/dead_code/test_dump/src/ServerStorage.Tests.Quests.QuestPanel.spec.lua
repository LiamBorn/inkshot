--!strict
-- Quests/QuestPanel (weekly quests build, client helper, 2026-10-10; reference/quests/CONTRACT.md §6, PLAN.md §6.2):
-- QuestController.QuestPanel on a DETACHED, script-free, non-Archivable copy of the live LeaderboardQuestsScreen
-- (StarterGui.UI, else its Drafts import): 3 rows, the subtitle, the countdown, counts with commas, rewards, the done
-- look built in code, hidden rows, missing / bad data, the springs and pulses on a fixed step; and QuestController
-- itself without any screen (it never errors). The place is only read.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local QuestWeek = require(ReplicatedStorage.Shared.Quests.QuestWeek)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local QuestPanel = require(Controllers.QuestController.QuestPanel)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

local NOW = 1791158400 + 3 * 86400 + 5 * 3600 + 7 * 60 + 0.25 -- a Thursday afternoon of week 2961 (unix)
local DT = 1 / 60

local function template(): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local source = if folder ~= nil then folder:FindFirstChild("LeaderboardQuestsScreen") else nil
	if source == nil then
		local ui = StarterGui:FindFirstChild("UI")
		local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
		source = if drafts ~= nil then (drafts:FindFirstChild("LeaderboardQuestsScreen") or drafts:FindFirstChild("LeaderboardQuestsScreen_Import")) else nil
	end
	return if source ~= nil and source:IsA("ScreenGui") then source else nil
end

-- A non-Archivable, script-free copy in a detached folder.
local function copy(): (ScreenGui?, Folder)
	local host = Instance.new("Folder")
	host.Archivable = false
	local source = template()
	if source == nil then
		return nil, host
	end
	local gui = ScreenCloner.CloneScreen(source, host)
	gui.Archivable = false
	return gui, host
end

local function slot(text: string, progress: number, target: number, amount: number, done: boolean?): { [string]: any }
	return {
		Tier = "Easy",
		Text = text,
		Target = target,
		Progress = progress,
		Reward = { Kind = "Coins", Amount = amount },
		Done = done == true,
	}
end

local function view(slots: { any }, week: number?, resetsAt: number?): { [string]: any }
	return { Enabled = true, Week = week or 2961, ResetsAt = resetsAt or QuestWeek.resetsAt(2961), Slots = slots }
end

local function part(gui: Instance, path: string): Instance
	local node: Instance? = gui
	for name in string.gmatch(path, "[^%.]+") do
		node = (node :: Instance):FindFirstChild(name)
		assert(node ~= nil, "missing " .. path)
	end
	return node :: Instance
end

local function run(panel: QuestPanel.Panel, seconds: number, now: number, visible: boolean)
	for step = 1, math.floor(seconds / DT + 0.5) do
		panel:Step(DT, now + step * DT, visible)
	end
end

return function(t: TestKit.Context)
	t.describe("QuestPanel helpers", function()
		t.it("counts with thousands commas, 'Done!' when done; rewards by kind; the bar's fraction", function()
			t.expect(QuestPanel.countText(7, 25, false)).toBe("7/25")
			t.expect(QuestPanel.countText(1250, 5000, false)).toBe("1,250/5,000")
			t.expect(QuestPanel.countText(99, 40, false)).toBe("40/40") -- never past the target
			t.expect(QuestPanel.countText(3, 3, true)).toBe("Done!")
			t.expect(QuestPanel.rewardText({ Kind = "Coins", Amount = 500 })).toBe("500 Coins")
			t.expect(QuestPanel.rewardText({ Kind = "Coins", Amount = 1000 })).toBe("1,000 Coins")
			t.expect(QuestPanel.rewardText({ Kind = "Xp", Amount = 300 })).toBe("300 XP")
			t.expect(QuestPanel.rewardText(nil)).toBe("")
			t.expect(QuestPanel.fraction(7, 25, false)).toBeCloseTo(0.28)
			t.expect(QuestPanel.fraction(0, 0, false)).toBe(0)
			t.expect(QuestPanel.fraction(1, 9, true)).toBe(1)
			t.expect(QuestPanel.fraction(0 / 0, 9, false)).toBe(0)
		end)

		t.it("the countdown reads days-hours-minutes, then minutes-seconds under an hour, over 'Till reset'", function()
			t.expect(QuestPanel.timerText(NOW + 6 * 86400 + 23 * 3600 + 59 * 60 + 30, NOW)).toBe("6D 23H 59M\nTill reset")
			t.expect(QuestPanel.timerText(NOW + 3599.5, NOW)).toBe("59M 59S\nTill reset")
			t.expect(QuestPanel.timerText(NOW - 5, NOW)).toBe("00M 00S\nTill reset")
		end)
	end)

	t.describe("QuestPanel on the screen", function()
		t.it("binds Screen.Quests: 3 rows, the subtitle; no quests yet: rows hidden, the countdown still runs", function()
			local gui, host = copy()
			if gui == nil then
				t.fail("no LeaderboardQuestsScreen template")
				return
			end
			local panel = QuestPanel.bind(gui) :: QuestPanel.Panel
			t.expect(panel).never.toBeNil()
			local seen = panel:Inspect()
			t.expect(#seen.Rows).toBe(3)
			t.expect(seen.Subtitle).toBe("New quests every week")
			t.expect((part(gui, "Screen.Quests.Panel.Subtitle") :: TextLabel).Text).toBe("New quests every week")
			-- the starting look is written at bind (before any fade records it): no rows
			for _, row in seen.Rows do
				t.expect(row.Visible).toBe(false)
			end
			panel:SetData(nil, NOW)
			seen = panel:Inspect()
			t.expect(seen.Mode).toBe("None")
			t.expect(seen.Visible).toBe(true)
			local expected = QuestWeek.timeLeftText(QuestWeek.resetsAt(QuestWeek.weekOf(NOW)) - NOW) .. "\nTill reset"
			t.expect(seen.Timer).toBe(expected)
			t.expect((part(gui, "Screen.Quests.Panel.Timer") :: TextLabel).Text).toBe(expected)
			-- bad data is "no quests" or skipped rows, never an error
			panel:SetData({ Enabled = true, Slots = "nope" }, NOW)
			panel:SetData({ Enabled = true, Week = 2961, ResetsAt = 0, Slots = { {}, 5, { Text = 7 } } }, NOW)
			seen = panel:Inspect()
			t.expect(seen.Rows[2].Visible).toBe(false)
			t.expect(seen.Timer).toBe(expected) -- ResetsAt 0 (none drawn yet): this week's reset
			panel:Destroy()
			host:Destroy()
		end)

		t.it("fills each row: text, count with commas, reward and coin, the bar's width", function()
			local gui, host = copy()
			if gui == nil then
				t.fail("no LeaderboardQuestsScreen template")
				return
			end
			local panel = QuestPanel.bind(gui) :: QuestPanel.Panel
			panel:SetData(view({
				slot("Splat 15 enemies", 7, 25, 250),
				slot("Deal 5,000 damage", 1250, 5000, 500),
				slot("Win 3 rounds", 0, 3, 1000),
			}), NOW)
			local rows = panel:Inspect().Rows
			t.expect(rows[1].Visible and rows[2].Visible and rows[3].Visible).toBe(true)
			t.expect(rows[1].Text).toBe("Splat 15 enemies")
			t.expect((part(gui, "Screen.Quests.Panel.Quest1.Description.Shadow") :: TextLabel).Text).toBe("Splat 15 enemies")
			t.expect(rows[1].Count).toBe("7/25")
			t.expect(rows[2].Count).toBe("1,250/5,000")
			t.expect(rows[3].Count).toBe("0/3")
			t.expect(rows[1].Reward).toBe("250 Coins")
			t.expect(rows[3].Reward).toBe("1,000 Coins")
			t.expect((part(gui, "Screen.Quests.Panel.Quest3.Reward.Shadow") :: TextLabel).Text).toBe("1,000 Coins")
			t.expect(rows[1].Coin).toBe(true)
			-- the first look snaps (no animation): the bar's width is the fraction, the left edge kept
			t.expect(rows[1].Fill).toBeCloseTo(0.28)
			t.expect(rows[2].Fill).toBeCloseTo(0.25)
			t.expect(rows[3].Fill).toBe(0)
			local fill = part(gui, "Screen.Quests.Panel.Quest1.Progress.Bar.Fill") :: Frame
			t.expect(fill.Position.X.Scale).toBeCloseTo(0.14)
			t.expect((part(gui, "Screen.Quests.Panel.Quest3.Progress.Bar.Fill") :: Frame).Visible).toBe(false)
			-- the count box spans the bar, centred (live values like "1,250/5,000")
			local count = part(gui, "Screen.Quests.Panel.Quest2.Progress.Bar.Count") :: TextLabel
			t.expect(count.TextXAlignment).toBe(Enum.TextXAlignment.Center)
			t.expect(count.Size.X.Scale).toBeCloseTo(0.92)
			for _, row in rows do
				t.expect(row.Done).toBe(false)
				t.expect(row.Check).toBe(false)
			end
			panel:Destroy()
			host:Destroy()
		end)

		t.it("shows a done quest: full lime bar, 'Done!', the check stamp, the band dimmed, the reward greyed", function()
			local gui, host = copy()
			if gui == nil then
				t.fail("no LeaderboardQuestsScreen template")
				return
			end
			local band = part(gui, "Screen.Quests.Panel.Quest2.Band") :: Frame
			local coin = part(gui, "Screen.Quests.Panel.Quest2.Coin") :: ImageLabel
			local gradient = (part(gui, "Screen.Quests.Panel.Quest2.Progress.Bar.Fill") :: Frame):FindFirstChildOfClass("UIGradient") :: UIGradient
			local bandColor, coinColor, fillColor = band.BackgroundColor3, coin.ImageColor3, gradient.Color
			local bandTransparency = band.BackgroundTransparency
			local panel = QuestPanel.bind(gui) :: QuestPanel.Panel
			panel:SetData(view({ slot("A", 1, 10, 250), slot("B", 40, 40, 500, true), slot("C", 2, 3, 1000) }), NOW)
			local row = panel:Inspect().Rows[2]
			t.expect(row.Done).toBe(true)
			t.expect(row.Count).toBe("Done!")
			t.expect(row.Fill).toBeCloseTo(1)
			t.expect(row.Check).toBe(true)
			local check = part(gui, "Screen.Quests.Panel.Quest2.QuestDone") :: Frame
			t.expect(check.Visible).toBe(true)
			t.expect(#check:GetChildren() >= 3).toBe(true) -- the two arms (and the square)
			t.expect(gradient.Color.Keypoints[1].Value).never.toEqual(fillColor.Keypoints[1].Value) -- lime
			t.expect(band.BackgroundColor3).never.toEqual(bandColor)
			t.expect(coin.ImageColor3).never.toEqual(coinColor)
			-- colours only: no transparency written (the screen's fades restore them)
			t.expect(band.BackgroundTransparency).toBe(bandTransparency)
			t.expect(coin.ImageTransparency).toBe(0)
			-- the others are not done
			t.expect(panel:Inspect().Rows[1].Check).toBe(false)
			-- a new week: the look comes off again
			panel:SetData(view({ slot("D", 0, 10, 250), slot("E", 0, 40, 500), slot("F", 0, 3, 1000) }, 2962, QuestWeek.resetsAt(2962)), NOW + 7 * 86400)
			row = panel:Inspect().Rows[2]
			t.expect(row.Done).toBe(false)
			t.expect(row.Check).toBe(false)
			t.expect(row.Count).toBe("0/40")
			t.expect(gradient.Color).toEqual(fillColor)
			t.expect(band.BackgroundColor3).toEqual(bandColor)
			t.expect(coin.ImageColor3).toEqual(coinColor)
			panel:Destroy()
			t.expect(gui:FindFirstChild("QuestDone", true)).toBeNil() -- what bind built goes
			host:Destroy()
		end)

		t.it("hides the rows it has no quest for; Enabled = false hides the whole panel", function()
			local gui, host = copy()
			if gui == nil then
				t.fail("no LeaderboardQuestsScreen template")
				return
			end
			local panel = QuestPanel.bind(gui) :: QuestPanel.Panel
			panel:SetData(view({ slot("A", 1, 10, 250), slot("B", 2, 40, 500) }), NOW)
			local rows = panel:Inspect().Rows
			t.expect(rows[1].Visible).toBe(true)
			t.expect(rows[2].Visible).toBe(true)
			t.expect(rows[3].Visible).toBe(false)
			t.expect((part(gui, "Screen.Quests.Panel.Quest3") :: Frame).Visible).toBe(false)
			panel:SetData(view({}), NOW)
			for _, row in panel:Inspect().Rows do
				t.expect(row.Visible).toBe(false)
			end
			panel:SetData({ Enabled = false, Week = 2961, ResetsAt = QuestWeek.resetsAt(2961), Slots = {} }, NOW)
			t.expect(panel:Inspect().Mode).toBe("Disabled")
			t.expect((part(gui, "Screen.Quests.Panel") :: Frame).Visible).toBe(false)
			panel:SetData(view({ slot("A", 1, 10, 250) }), NOW)
			t.expect((part(gui, "Screen.Quests.Panel") :: Frame).Visible).toBe(true)
			panel:Destroy()
			host:Destroy()
		end)

		t.it("ticks the countdown once a second while it shows (server time), nothing while hidden", function()
			local gui, host = copy()
			if gui == nil then
				t.fail("no LeaderboardQuestsScreen template")
				return
			end
			local panel = QuestPanel.bind(gui) :: QuestPanel.Panel
			local resetsAt = math.floor(NOW) + 3600
			panel:SetData(view({ slot("A", 1, 10, 250) }, 2961, resetsAt), NOW)
			t.expect(panel:Inspect().Timer).toBe("59M 59S\nTill reset")
			panel:Step(DT, NOW + 1, true)
			t.expect(panel:Inspect().Timer).toBe("59M 58S\nTill reset")
			panel:Step(DT, NOW + 1.5, true)
			t.expect(panel:Inspect().Timer).toBe("59M 58S\nTill reset") -- the same second
			panel:Step(DT, NOW + 5, false)
			t.expect(panel:Inspect().Timer).toBe("59M 58S\nTill reset") -- hidden: untouched
			panel:Step(DT, NOW + 5, true)
			t.expect(panel:Inspect().Timer).toBe("59M 54S\nTill reset") -- shown again: up to date at once
			panel:Step(DT, resetsAt + 30, true)
			t.expect(panel:Inspect().Timer).toBe("00M 00S\nTill reset")
			panel:Destroy()
			host:Destroy()
		end)

		t.it("springs the bar to new progress and pulses the row once; the week turning flips the rows in", function()
			local gui, host = copy()
			if gui == nil then
				t.fail("no LeaderboardQuestsScreen template")
				return
			end
			local panel = QuestPanel.bind(gui) :: QuestPanel.Panel
			local pulse = part(gui, "Screen.Quests.Panel.Quest1.QuestPulse") :: UIScale
			panel:SetData(view({ slot("A", 5, 20, 250), slot("B", 0, 40, 500), slot("C", 0, 3, 1000) }), NOW)
			t.expect(panel:Inspect().Rows[1].Fill).toBeCloseTo(0.25)
			panel:SetData(view({ slot("A", 10, 20, 250), slot("B", 0, 40, 500), slot("C", 0, 3, 1000) }), NOW)
			t.expect(panel:Inspect().Rows[1].Count).toBe("10/20") -- the words at once
			t.expect(panel:Inspect().Rows[1].Fill).toBeCloseTo(0.25) -- the bar waits for the panel to show
			run(panel, 0.5, NOW, false)
			t.expect(panel:Inspect().Rows[1].Fill).toBeCloseTo(0.25)
			-- shown: it springs forward (a little past, then settles) and the row pulses once
			local peak, biggest = 0, 1
			for step = 1, 90 do
				panel:Step(DT, NOW + step * DT, true)
				local fill = panel:Inspect().Rows[1].Fill
				peak = math.max(peak, fill)
				biggest = math.max(biggest, pulse.Scale)
			end
			t.expect(peak).toBeGreaterThan(0.5)
			t.expect(peak).toBeLessThan(0.56)
			t.expect(biggest).toBeGreaterThan(1.03)
			run(panel, 1.5, NOW + 2, true)
			t.expect(panel:Inspect().Rows[1].Fill).toBeCloseTo(0.5)
			t.expect(pulse.Scale).toBe(1)
			t.expect((part(gui, "Screen.Quests.Panel.Quest2.QuestPulse") :: UIScale).Scale).toBe(1) -- B didn't move
			-- the week turns while it shows: new quests, every row fills from empty, one after the other
			panel:SetData(view({ slot("D", 3, 6, 250), slot("E", 20, 40, 500), slot("F", 0, 3, 1000) }, 2962, QuestWeek.resetsAt(2962)), NOW + 7 * 86400)
			t.expect(panel:Inspect().Week).toBe(2962)
			t.expect(panel:Inspect().Rows[1].Fill).toBe(0)
			run(panel, 2, NOW + 7 * 86400, true)
			t.expect(panel:Inspect().Rows[1].Fill).toBeCloseTo(0.5)
			t.expect(panel:Inspect().Rows[2].Fill).toBeCloseTo(0.5)
			t.expect(panel:Inspect().Rows[1].Text).toBe("D")
			panel:Destroy()
			host:Destroy()
		end)
	end)

	t.describe("QuestController", function()
		t.it("runs without the screen: no bind, no error; keeps the latest quests and inspects them", function()
			local QuestController = require(Controllers.QuestController) :: any
			t.expect(QuestController.Name).toBe("QuestController")
			t.expect(QuestController.ScreenName).toBe("LeaderboardQuestsScreen")
			QuestController:SetQuests(view({ slot("A", 1, 10, 250) }))
			local seen = QuestController:Inspect()
			t.expect(seen.Bound).toBe(false)
			t.expect(seen.Quests).toBe(true)
			t.expect(QuestController:GetQuests().Week).toBe(2961)
			QuestController:SetQuests(nil)
			t.expect(QuestController:GetQuests()).toBeNil()
			QuestController:Stop()
		end)
	end)
end
