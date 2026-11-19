-- 2026-10-29 (roster/bigger, try 3): lane A back at its morning spot (top y 253.25): rebakes Screen.Announce.LaneA with a
-- fresh copy of the restored Announce (98949 / 2587967966), in one ChangeHistory recording. Top10 is left as rebaked.
local CHS = game:GetService("ChangeHistoryService")
local function sum(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local final = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew.Final
local m = final:FindFirstChild("Announce") :: ModuleScript
assert(m ~= nil and #m.Source == 98949 and sum(m.Source) == 2587967966, "Announce is not the restored copy")
local c = m:Clone()
c.Name = "Announce_Bake1029"
c.Archivable = false
c.Parent = final
local ok, Announce = pcall(require, c)
c:Destroy()
assert(ok, tostring(Announce))
local screen = game.StarterGui.UI.GameplayHUDScreen.Screen
local ann = screen:FindFirstChild("Announce") :: Frame
local laneB = ann:FindFirstChild("LaneB")
local before = (ann:FindFirstChild("LaneA") :: Frame).Position
local rec = CHS:TryBeginRecording("Rebake LaneA at 253.25 (2026-10-29)")
local done, err = pcall(Announce.bake, screen, "LaneA")
if rec then
	CHS:FinishRecording(rec, if done then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not done then
	return "FAILED (cancelled): " .. tostring(err)
end
local laneA = ann:FindFirstChild("LaneA") :: Frame
local parts, off = 0, 0
for _, d in laneA:GetDescendants() do
	parts += 1
	if d:IsA("GuiObject") and (d.AnchorPoint.X ~= 0.5 or d.AnchorPoint.Y ~= 0.5) then
		off += 1
	end
end
return string.format("LaneA %s -> %s size %s, %d parts, %d anchors off; LaneB same %s; Dots %s; template descendants %d",
	tostring(before), tostring(laneA.Position), tostring(laneA.Size), parts, off, tostring(ann:FindFirstChild("LaneB") == laneB),
	tostring(ann:GetAttribute("Dots")), #screen.Parent:GetDescendants())
