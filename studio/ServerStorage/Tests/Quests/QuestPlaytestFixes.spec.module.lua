--!strict
-- Quests/QuestPlaytestFixes (weekly quests build, lead, 2026-10-10; reference/quests/CHANGES.md "Playtest"):
-- the three things the first playtest found:
--   1. the Subtitle ("New quests every week") started 7 px left of the panel and lost its first letter: it now sits
--      inside the panel, left-aligned, and Destroy puts the template back;
--   2. a one-line quest text grew to fill its box (TextScaled): each text is capped at TextSizeRatio of its height;
--   3. a quest paid during the round-end show erupts in the lobby ~25 s later, but the lobby counter's 6 s hold had
--      run out: a queued eruption holds the coins up to HoldQueuedSeconds, and HoldSeconds counts from its start
--      (QuestEvents.extend).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local QuestPanel = require(Controllers.QuestController.QuestPanel)
local QuestEvents = require(Controllers.QuestController.QuestEvents)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

local function copy(): (ScreenGui?, Folder)
	local host = Instance.new("Folder")
	host.Archivable = false
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local source = if folder ~= nil then folder:FindFirstChild("LeaderboardQuestsScreen") else nil
	if source == nil or not source:IsA("ScreenGui") then
		return nil, host
	end
	local gui = ScreenCloner.CloneScreen(source, host)
	gui.Archivable = false
	return gui, host
end

return function(t: TestKit.Context)
	t.describe("the subtitle", function()
		t.it("sits inside the panel, left-aligned, and Destroy restores the template's own placement", function()
			local gui, host = copy()
			if gui == nil then
				host:Destroy()
				return
			end
			local subtitle = (gui :: any).Screen.Quests.Panel.Subtitle :: TextLabel
			local before = subtitle.Position
			local alignment = subtitle.TextXAlignment
			local panel = QuestPanel.bind(gui :: ScreenGui)
			t.expect(panel).never.toBeNil()
			local left = subtitle.Position.X.Scale - subtitle.Size.X.Scale * subtitle.AnchorPoint.X
			t.expect(left).toBeCloseTo(QuestPanel.SubtitleLeft, 1e-6)
			t.expect(left >= 0).toBe(true)
			t.expect(left + subtitle.Size.X.Scale <= 1).toBe(true)
			t.expect(subtitle.TextXAlignment).toBe(Enum.TextXAlignment.Left)
			t.expect(subtitle.Text).toBe(QuestPanel.Subtitle);
			(panel :: any):Destroy()
			t.expect(subtitle.Position).toEqual(before)
			t.expect(subtitle.TextXAlignment).toBe(alignment)
			host:Destroy()
		end)
	end)

	t.describe("quest text size", function()
		t.it("caps every quest text at TextSizeRatio of its box (a share of two lines), restored by Destroy", function()
			t.expect(QuestPanel.TextSizeRatio).toBeGreaterThan(0.25)
			t.expect(QuestPanel.TextSizeRatio).toBeLessThan(0.5)
			local gui, host = copy()
			if gui == nil then
				host:Destroy()
				return
			end
			local label = (gui :: any).Screen.Quests.Panel.Quest1.Description.Text :: TextLabel
			local constraint = label:FindFirstChildOfClass("UITextSizeConstraint") :: UITextSizeConstraint
			local original = constraint.MaxTextSize
			local panel = QuestPanel.bind(gui :: ScreenGui)
			-- a detached copy has no layout (AbsoluteSize 0): the cap waits for one and never goes above the template's
			t.expect(constraint.MaxTextSize <= original).toBe(true);
			(panel :: any):Destroy()
			t.expect(constraint.MaxTextSize).toBe(original)
			host:Destroy()
		end)
	end)

	t.describe("the lobby counter hold", function()
		t.it("extend moves a running hold's end, so a queued eruption keeps its coins off the counter", function()
			QuestEvents.reset()
			QuestEvents.noteCoins(1000)
			QuestEvents.hold("Burst:test", 500, 90, 0) -- the Notify: queued behind the round-end show
			t.expect(QuestEvents.held(25)).toBe(500) -- 25 s later, in the lobby: still held
			t.expect(QuestEvents.shownCoins(1500, 25)).toBe(1000)
			t.expect(QuestEvents.extend("Burst:test", 6, 25)).toBe(true) -- the eruption starts
			t.expect(QuestEvents.held(30.9)).toBe(500)
			t.expect(QuestEvents.held(31.1)).toBe(0) -- HoldSeconds after the start at most
			t.expect(QuestEvents.extend("Burst:missing", 6, 25)).toBe(false)
			QuestEvents.reset()
		end)
	end)
end
