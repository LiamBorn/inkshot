-- GameplayShowcase (2026-11-09; CHANGES.md here): builds Drafts.GameplayHUDScreen_Showcase (Version FinalV4) from the live FinalV3 template. Run once in
-- Edit (swap.lua then makes it live). Needs the pushed Final.Announce (for bakeSplat): the checksum line below names the copy it was run with.
local CHS = game:GetService("ChangeHistoryService")
local UI = game.StarterGui.UI
local Drafts = UI.Drafts
local live = UI.GameplayHUDScreen
assert(live:GetAttribute("Version") == "FinalV3", "live is not FinalV3")
assert(Drafts:FindFirstChild("GameplayHUDScreen_Showcase") == nil, "Showcase draft exists")
local final = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew.Final
local c = final.Announce:Clone()
c.Name = "Announce_Bake1109"
c.Archivable = false
c.Parent = final
local okRequire, Announce = pcall(require, c)
c:Destroy()
assert(okRequire, tostring(Announce))
local ART = {
	TexSq = "rbxassetid://99521574416660", ShadeSq = "rbxassetid://113590407637521", TexHd = "rbxassetid://112189799476939", ShadeHd = "rbxassetid://114285174494893",
	BandSq = "rbxassetid://86024600468054", TriSq = "rbxassetid://107031296442126", BandHd = "rbxassetid://98691758097668", TriHd = "rbxassetid://105698607840448",
	Sparkle = "rbxassetid://72019839183925", Pin = "rbxassetid://116317270625202", Splat = "rbxassetid://70566078588928",
}
local WHITE = Color3.new(1, 1, 1)
local function image(name, parent, x, y, w, h, z, art, transparency, color)
	local i = Instance.new("ImageLabel")
	i.Name = name
	i.AnchorPoint = Vector2.new(0.5, 0.5)
	i.Position = UDim2.fromScale(x, y)
	i.Size = UDim2.fromScale(w, h)
	i.BackgroundTransparency = 1
	i.BorderSizePixel = 0
	i.Image = art
	i.ImageTransparency = transparency or 0
	i.ImageColor3 = color or WHITE
	i.ScaleType = Enum.ScaleType.Stretch
	i.ZIndex = z
	i.Parent = parent
	return i
end
local new = live:Clone()
new.Name = "GameplayHUDScreen_Showcase"
new.Enabled = false
new:SetAttribute("Version", "FinalV4")
new:SetAttribute("ShowcaseNote", "2026-11-09 GameplayShowcase (Figma 1785:38, reference/gameplay_showcase/build/CHANGES.md): gun cards with the sunburst / checker art + corner accent + sparkles, Announce Look = Splat (the lime splat band), ServerStatus (region, pin, ping, FPS, version) replaces the bottom Version line, TagCounter 45 px lower under it, KeyBar pills' hover + press splat. Rollback: build/rollback.lua swaps Drafts.GameplayHUDScreen_FinalV3 back")
local S = new.Screen
-- 1. the gun cards (positions: the Figma's, as shares of the 110 px card / the 120 px held card)
local SQ_SPARKS = { { 85.2, 38.2, 16, 17, 0.72 }, { 44.2, 26.7, 16, 17, 0.72 }, { 27.3, 63.8, 15, 16, 0.78 }, { 69.7, 77.2, 13, 14, 0.8 } }
local HD_SPARKS = { { 92.9, 42, 16, 18, 0.72 }, { 48, 29.4, 16, 18, 0.72 }, { 29.5, 69.5, 15, 16, 0.78 }, { 76, 84.7, 13, 15, 0.8 } }
for slot = 1, 3 do
	local btn = S.GunSlots["Slot" .. slot]
	local face, held = btn.Square.Face, btn.Held
	local tex = face.Texture
	tex.Image, tex.ImageTransparency, tex.ImageColor3, tex.ZIndex = ART.TexSq, 0.75, WHITE, 5
	image("TextureShade", face, tex.Position.X.Scale, tex.Position.Y.Scale, tex.Size.X.Scale, tex.Size.Y.Scale, 6, ART.ShadeSq, 0.75).Visible = false
	image("CornerBand", face, 78.55 / 110, 79.55 / 110, 61 / 110, 59 / 110, 7, ART.BandSq, 0, Color3.fromHex("#cecece"))
	image("CornerTri", face, 89.55 / 110, 90.55 / 110, 38 / 110, 37 / 110, 8, ART.TriSq, 0, Color3.fromHex("#d1d1d1"))
	for i, s in SQ_SPARKS do
		image("Sparkle" .. i, face, s[1] / 110, s[2] / 110, s[3] / 110, s[4] / 110, 9, ART.Sparkle, s[5])
	end
	face.Sheen.ZIndex, face.Flash.ZIndex = 10, 11
	local htex = held.Texture
	htex.Image, htex.ImageTransparency, htex.ImageColor3, htex.ZIndex = ART.TexHd, 0.75, WHITE, 6
	image("TextureShade", held, htex.Position.X.Scale, htex.Position.Y.Scale, htex.Size.X.Scale, htex.Size.Y.Scale, 7, ART.ShadeHd, 0.75).Visible = false
	image("CornerBand", held, 85.95 / 120, 86.75 / 120, 67 / 120, 64 / 120, 8, ART.BandHd, 0, Color3.fromHex("#f2d4a9"))
	image("CornerTri", held, 98.15 / 120, 98.85 / 120, 42 / 120, 40 / 120, 9, ART.TriHd, 0, Color3.fromHex("#f1d6b1"))
	for i, s in HD_SPARKS do
		image("Sparkle" .. i, held, s[1] / 120, s[2] / 120, s[3] / 120, s[4] / 120, 10, ART.Sparkle, s[5])
	end
	held.BandFill.ZIndex, held.Sheen.ZIndex, held.Flash.ZIndex = 11, 12, 13
end
S.GunSlots:SetAttribute("FigmaNode", "Weapon Cards 1905:136 + Rarities 1791:706 (GameplayShowcase 1785:38), 2026-11-09; WeaponSlots 1098:2766 before")
-- 2. the key hints' press splat
for _, name in { "SettingsBtn", "BoardBtn", "GrenadeBtn", "LobbyBtn" } do
	local splat = image("Splat", S.KeyBar[name], 0.04, 0.5, 0.68, 3.15, 0, ART.Splat, 0, Color3.fromHex("#050507"))
	splat.Visible = false
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio, aspect.AspectType, aspect.DominantAxis = 1, Enum.AspectType.FitWithinMaxSize, Enum.DominantAxis.Height
	aspect.Parent = splat
	splat:SetAttribute("Note", "2026-11-09: lands behind the pill's left end on a press (Trythis H8)")
end
-- 3. the kill counter moves under the status row (the frame's spot: y 94..167)
local tag = S.TagCounter
tag:SetAttribute("PrevPosition", tag.Position)
tag.Position = UDim2.fromScale(tag.Position.X.Scale, 130.5 / 1080)
-- (on touch the kill feed sits right under the kill counter: it moves down with it)
local touchFeed = S.KillFeed:GetAttribute("TouchPosition")
S.KillFeed:SetAttribute("TouchPositionV3", touchFeed)
S.KillFeed:SetAttribute("TouchPosition", UDim2.fromScale(touchFeed.X.Scale, touchFeed.Y.Scale + 45 / 1080))
-- 4. Server Status
local status = Instance.new("Frame")
status.Name = "ServerStatus"
status.AnchorPoint = Vector2.new(0.5, 0.5)
status.Position = UDim2.fromScale(tag.Position.X.Scale, 59 / 1080)
status.Size = UDim2.fromScale(241 / 1920, 26 / 1080)
status.BackgroundTransparency = 1
status.BorderSizePixel = 0
status.ZIndex = 3
status:SetAttribute("DesignW", 241)
status:SetAttribute("DesignH", 26)
status:SetAttribute("FigmaNode", "Server Status 1903:156 (GameplayShowcase 1785:38), 2026-11-09")
status:SetAttribute("VersionSuffix", " (BETA)")
status:SetAttribute("Note", "2026-11-09: GameplayHUDNew.ServerStatus measures and places these (right to left from this box's right edge, above the kill counter). VersionSuffix follows the version number; PhoneCompact = false shows the whole row on phones too")
local aspect = Instance.new("UIAspectRatioConstraint")
aspect.AspectRatio, aspect.AspectType, aspect.DominantAxis = 241 / 26, Enum.AspectType.FitWithinMaxSize, Enum.DominantAxis.Width
aspect.Parent = status
local FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.ExtraBold)
local x = 241
for _, row in { { "Version", "Version 0", 22.9, 14.4, 120, 0.45, "#c9cbcf" }, { "FPS", "60 FPS", 25.7, 12.8, 78, 0.25, "#1fb24a" }, { "Ping", "62ms", 25.7, 12.8, 60, 0.45, "#c9cbcf" }, { "Region", "United States", 19.9, 11.9, 130, 0.45, "#c9cbcf" } } do
	local l = Instance.new("TextLabel")
	l.Name = row[1]
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.fromScale((x - row[5] / 2) / 241, row[4] / 26)
	l.Size = UDim2.fromScale(row[5] / 241, row[3] / 26)
	l.BackgroundTransparency, l.BorderSizePixel = 1, 0
	l.FontFace, l.Text, l.TextColor3, l.TextTransparency, l.TextScaled, l.ZIndex = FONT, row[2], Color3.fromHex(row[7]), row[6], true, 1
	l:SetAttribute("FitLine", true)
	l.Parent = status
	Instance.new("UIScale", l).Name = "Pop"
	x -= row[5] + 12
end
Instance.new("UIScale", image("Pin", status, -60 / 241, 14.5 / 26, 17 / 241, 23 / 26, 1, ART.Pin, 0.45)).Name = "Pop"
Instance.new("UIScale", status).Name = "DeviceScale"
status.Parent = S
S.Version.Visible = false
S.Version:SetAttribute("Note", "2026-11-09: replaced by ServerStatus on this template (kept hidden; GameplayHUDNew hides it at bind too)")
-- 5. the announcement band
local lane = Announce.bakeSplat(S)
lane.Parent:SetAttribute("Note", tostring(lane.Parent:GetAttribute("Note")) .. " | 2026-11-09 GameplayShowcase: Look = Splat, LaneA baked by Announce.bakeSplat (the lime band + splats); Announce.bake(screen, \"LaneA\") and Look = nil bring the slash back")
local rec = CHS:TryBeginRecording("GameplayShowcase template")
local placed, err = pcall(function() new.Parent = Drafts end)
if rec then CHS:FinishRecording(rec, placed and Enum.FinishRecordingOperation.Commit or Enum.FinishRecordingOperation.Cancel) end
assert(placed, tostring(err))
return "built " .. new:GetFullName() .. " desc " .. #new:GetDescendants()
