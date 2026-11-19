--!nocheck
-- Helper B preview (Edit mode only): a non-Archivable copy of Drafts.JudgingMeterScreen in StarterGui, scaled by the
-- game's Client/UI/UiScale (Attach: FitLine labels, strokes), bound with JudgingMeterScreen and rendered at J.
-- Run with loadstring(src)(J, KIND) ; KIND = "Score" (TDM 24 vs 18, KILLS) | "Turf" | "Draw" | "Clear" (remove).
local J, KIND = ...
local StarterGui = game:GetService("StarterGui")
local NAME = "MatchEndPreview_B"
local old = StarterGui:FindFirstChild(NAME)
if old then
	old:Destroy()
end
if KIND == "Clear" then
	return "cleared"
end
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local UIC = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController
local Meter = F:Require(UIC.MatchHud.Screens.JudgingMeterScreen)
local JudgeModel = F:Require(UIC.ViewModels.JudgeModel)
local RT = F:Require(UIC.MatchHud.Models.ResultsTimeline)
local UiScale = F:Require(game.StarterPlayer.StarterPlayerScripts.Client.UI.UiScale)

local gui = (StarterGui.UI:FindFirstChild("JudgingMeterScreen") or StarterGui.UI.Drafts.JudgingMeterScreen):Clone()
for _, d in gui:GetDescendants() do
	if d:IsA("LuaSourceContainer") then
		d:Destroy()
	end
end
gui.Name = NAME
gui.Archivable = false
gui.DisplayOrder = 200
gui.Enabled = true
gui.Parent = StarterGui
task.wait()
local attachment = UiScale.Attach(gui)
task.wait()

local LIME, MAGENTA = Color3.fromHex("#a6f01a"), Color3.fromHex("#e02cd8")
local data, info
if KIND == "Turf" then
	data = { Kind = "Turf", FractionA = 0.482, FractionB = 0.352, TeamA = 1, TeamB = 2, NameA = "Lime", NameB = "Magenta", Winner = "A" }
	info = { Unit = "%", ColorA = LIME, ColorB = MAGENTA, TotalsA = { Kills = 21, Assists = 8, Deaths = 15, Captures = 0 }, TotalsB = { Kills = 15, Assists = 4, Deaths = 21, Captures = 0 } }
elseif KIND == "Draw" then
	data = { Kind = "Score", FractionA = 0.5, FractionB = 0.5, ScoreA = 3, ScoreB = 3, TeamA = 1, TeamB = 2, NameA = "Bubblegum", NameB = "Mint", Winner = "Draw" }
	info = { Unit = "FLAGS", ColorA = Color3.fromHex("#ff3f9e"), ColorB = Color3.fromHex("#18d48c"), TotalsA = { Kills = 30, Assists = 11, Deaths = 27, Captures = 3 }, TotalsB = { Kills = 27, Assists = 9, Deaths = 30, Captures = 3 } }
else
	data = { Kind = "Score", FractionA = 24 / 42, FractionB = 18 / 42, ScoreA = 24, ScoreB = 18, TeamA = 1, TeamB = 2, NameA = "Lime", NameB = "Magenta", Winner = "A" }
	info = { Unit = "KILLS", ColorA = LIME, ColorB = MAGENTA, TotalsA = { Kills = 24, Assists = 9, Deaths = 18, Captures = 0 }, TotalsB = { Kills = 18, Assists = 7, Deaths = 24, Captures = 0 } }
end
local meter = Meter.new(gui)
meter:Prepare(data, info)
local frame = JudgeModel.sample(J, data, 1, RT.meterTiming()) -- (lead) the show's timing: suspense, no fade
meter:Render(J, frame, false)
attachment:Refresh()
task.wait()
meter:Render(J, frame, false) -- once more after the layout settled (slice scale reads the drawn height)
local i = meter:Inspect()
return string.format("%s j=%.2f title=%q L=%q R=%q shareA=%.3f shareB=%.3f splash=%s factor=%.3f abs=%s",
	tostring(KIND), J, i.Title, i.Left.Text, i.Right.Text, i.Left.Share, i.Right.Share, tostring(i.Splash), attachment:GetFactor(), tostring(gui.AbsoluteSize))
