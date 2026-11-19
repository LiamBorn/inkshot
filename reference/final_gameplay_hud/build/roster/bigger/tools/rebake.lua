-- 2026-10-29 (reference/final_gameplay_hud/build/roster/bigger): rebakes the live template's Screen.Top10 (Roster.bake: the
-- x1.15 sizes, YouHighlight / YouOnLast written false, YouGlow hidden) and Screen.Announce.LaneA (Announce.bake(screen,
-- "LaneA"): its top at y 260.75) with fresh copies of the pushed modules, in one ChangeHistory recording. Refuses unless
-- both modules are the pushed copies. Top10's Note is carried over with a dated line.
local CHS = game:GetService("ChangeHistoryService")
local function sum(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local final = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew.Final
local function fresh(name: string, bytes: number, h: number): any
	local m = final:FindFirstChild(name) :: ModuleScript
	assert(m ~= nil and #m.Source == bytes and sum(m.Source) == h, name .. " is not the pushed copy")
	local c = m:Clone()
	c.Name = name .. "_Bake1029"
	c.Archivable = false
	c.Parent = final
	local ok, mod = pcall(require, c)
	c:Destroy()
	assert(ok, name .. ": " .. tostring(mod))
	return mod
end
local Roster = fresh("Roster", 66674, 70161924)
local Announce = fresh("Announce", 99196, 2263017641)
local screen = game.StarterGui.UI.GameplayHUDScreen.Screen
local function count(root: Instance): (number, number)
	local parts, off = 0, 0
	for _, d in root:GetDescendants() do
		parts += 1
		if d:IsA("GuiObject") and (d.AnchorPoint.X ~= 0.5 or d.AnchorPoint.Y ~= 0.5) then
			off += 1
		end
	end
	return parts, off
end
local out = {}
local rec = CHS:TryBeginRecording("Rebake Top10 + LaneA (2026-10-29)")
local ok, err = pcall(function()
	local old = screen:FindFirstChild("Top10") :: Frame
	assert(old ~= nil, "no Top10")
	local note = old:GetAttribute("Note")
	local was = string.format("Top10 was %s %s z %d, %d parts", tostring(old.Position), tostring(old.Size), old.ZIndex, #old:GetDescendants())
	old.Parent = nil
	local top = Roster.bake(screen) :: Frame
	assert(top ~= nil, "Roster.bake returned nil")
	top:SetAttribute("Note", (string.gsub(tostring(note or ""), " | 2026%-10%-29 rebaked.*$", ""))
		.. " | 2026-10-29 rebaked: x1.15 (Roster.Grow), no glow / yellow rank (YouHighlight), the real top 10 (YouOnLast); roster/bigger/CHANGES.md")
	old:Destroy()
	local parts, off = count(top)
	table.insert(out, was)
	table.insert(out, string.format("Top10 now %s %s z %d, %d parts, %d anchors off; YouHighlight %s YouOnLast %s YouGlow.Visible %s",
		tostring(top.Position), tostring(top.Size), top.ZIndex, parts, off, tostring(top:GetAttribute("YouHighlight")),
		tostring(top:GetAttribute("YouOnLast")), tostring((top:FindFirstChild("YouGlow") :: GuiObject).Visible)))
	local ann = screen:FindFirstChild("Announce") :: Frame
	local laneB = ann:FindFirstChild("LaneB")
	local before = (ann:FindFirstChild("LaneA") :: Frame).Position
	Announce.bake(screen, "LaneA")
	local laneA = ann:FindFirstChild("LaneA") :: Frame
	local aparts, aoff = count(laneA)
	table.insert(out, string.format("LaneA %s -> %s size %s, %d parts, %d anchors off; LaneB same %s; Dots %s",
		tostring(before), tostring(laneA.Position), tostring(laneA.Size), aparts, aoff, tostring(ann:FindFirstChild("LaneB") == laneB),
		tostring(ann:GetAttribute("Dots"))))
	table.insert(out, string.format("Screen children %d, template descendants %d", #screen:GetChildren(), #screen.Parent:GetDescendants()))
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	return "FAILED (cancelled): " .. tostring(err)
end
return table.concat(out, "\n")
