-- FinalV5 piece C "crosshair" template builder (2026-11-18, reference/gameplay_ui_build/crosshair/CHANGES.md).
-- Idempotent; paste inline into execute_luau (Edit). It touches only the DRAFT's Screen.Crosshair: the ammo bar's
-- switches (CrosshairRig builds every part of the bar at runtime, so no template parts are needed):
--   ArcLook = "Ticks"     the ink arc becomes the ammo bar (round 3 point 2, D25); unset / anything else = the ink arc
--   ArcAlways = true      the bar stays on while a gun is held (D24); false = the arc's fade 2 s after the last shot
--   AmmoBarLook = "Plan"  the plan's spent ticks (white 22 %, no track); "Video" = the user's video (black 62 % ticks
--                         and a black 62 % track under the rising ring)
-- The live FinalV4 template is not touched (its Crosshair has none of these: the rollback).
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local drafts = UI:FindFirstChild("Drafts")
local draft = if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_FinalV5") else nil
assert(draft ~= nil, "no StarterGui.UI.Drafts.GameplayHUDScreen_FinalV5")
assert(draft:GetAttribute("Version") == "FinalV5", "the draft's Version is " .. tostring(draft:GetAttribute("Version")))
local screen = draft:FindFirstChild("Screen")
local crosshair = if screen ~= nil then screen:FindFirstChild("Crosshair") else nil
assert(crosshair ~= nil and crosshair:IsA("GuiObject"), "the draft has no Screen.Crosshair")
assert(crosshair:GetAttribute("CrosshairStyle") ~= "Classic", "the draft's Crosshair is Classic (no rig, no bar)")
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local rec = ChangeHistoryService:TryBeginRecording("FinalV5 crosshair: ammo bar switches")
crosshair:SetAttribute("ArcLook", "Ticks")
crosshair:SetAttribute("ArcAlways", true)
crosshair:SetAttribute("AmmoBarLook", "Plan")
crosshair:SetAttribute(
	"AmmoBarNote",
	"2026-11-18 FinalV5 (reference/gameplay_ui_build/crosshair/CHANGES.md; PLAN.md round 3 point 2, D24 / D25): "
		.. "ArcLook = Ticks: CrosshairRig draws the ammo bar (one white tick per round on the board's quarter ring, the "
		.. "AmmoRing solid ring for a reload and the grenade's ink) in place of the ink arc; ArcAlways = true: it stays on "
		.. "while a gun is held (false = the arc's 2 s fade); AmmoBarLook = Plan (or Video: the video's dark spent ticks + "
		.. "track). Rollback: remove ArcLook (or swap FinalV4 back)."
)
if rec then
	ChangeHistoryService:FinishRecording(rec, Enum.FinishRecordingOperation.Commit)
end
local attrs = {}
for _, key in { "ArcLook", "ArcAlways", "AmmoBarLook", "CrosshairStyle", "GaugeStyle" } do
	table.insert(attrs, key .. "=" .. tostring(crosshair:GetAttribute(key)))
end
return crosshair:GetFullName() .. ": " .. table.concat(attrs, ", ")
