--!nocheck
--[[
	Figma "DeathScreen" becomes the live StarterGui.UI.SplattedScreen (WIP place, 2026-10-06, user request:
	"Make the deathscreen that you just imported live. Then remove the current one within the gameplay").
	Run in Studio Edit mode after the scripts are pushed. It:
	  1. parks the current SplattedScreen (Figma Group 310) as Drafts.SplattedScreen_Group310: out of the game,
	     kept as a backup (the binder still drives it if it is ever swapped back);
	  2. moves Drafts.SplattedScreen_Deathscreen up as StarterGui.UI.SplattedScreen (the registered name: Keys,
	     ScreenPolicy and the specs stay valid);
	  3. makes its ink take the killer's colour: the border tiles, the splat and the droplet become WHITE art (the
	     binder paints them with ImageColor3 = the killer's ink) with untinted "Shine" children for the white
	     highlights; the template keeps the design's magenta as ImageColor3 so it looks as designed in Studio;
	  4. the card and the hint sit above the flood panels the binder adds (ZIndex), and the avatar well gets a
	     "Photo" for the killer's headshot.
	Refuses to run twice. Every GuiObject stays anchored at 0.5, 0.5.
]]

local CHS = game:GetService("ChangeHistoryService")
local UI = game:GetService("StarterGui"):FindFirstChild("UI")
assert(UI ~= nil, "StarterGui.UI is missing")
local drafts = UI:FindFirstChild("Drafts")
assert(drafts ~= nil, "StarterGui.UI.Drafts is missing")
local old = UI:FindFirstChild("SplattedScreen")
assert(old ~= nil and old:IsA("ScreenGui"), "StarterGui.UI.SplattedScreen is missing")
assert(old:FindFirstChild("Screen") and old.Screen:FindFirstChild("InkBorder"), "the live SplattedScreen is not Group 310 (already made live?)")
local draft = drafts:FindFirstChild("SplattedScreen_Deathscreen")
assert(draft ~= nil and draft:IsA("ScreenGui"), "Drafts.SplattedScreen_Deathscreen is missing")
assert(drafts:FindFirstChild("SplattedScreen_Group310") == nil, "Drafts.SplattedScreen_Group310 already exists")

local INK = Color3.fromRGB(224, 0, 208) -- the design's magenta (the template's look; the game paints the killer's ink)
local BORDER_TINT = {
	r0c0 = "rbxassetid://136878670331133", r0c1 = "rbxassetid://135903511375676", r0c2 = "rbxassetid://117833095051554",
	r1c0 = "rbxassetid://140169663893507", r1c2 = "rbxassetid://80232260237758",
	r2c0 = "rbxassetid://77467090568621", r2c1 = "rbxassetid://125818436839248", r2c2 = "rbxassetid://98986484513418",
}
local BORDER_SHINE = {
	r0c0 = "rbxassetid://120505159147048", r0c1 = "rbxassetid://131968188606283", r0c2 = "rbxassetid://135871549323122",
	r1c0 = "rbxassetid://73519620237331", r1c2 = "rbxassetid://102005520115009",
	r2c0 = "rbxassetid://100543914529717", r2c1 = "rbxassetid://74890917454226", r2c2 = "rbxassetid://77093464494207",
}
local SPLAT = { Tint = "rbxassetid://112711447809673", Shine = "rbxassetid://105984343343329" }
local DROPLET = { Tint = "rbxassetid://84428461470346", Shine = "rbxassetid://93631142647517" }
local BASE_SHADE = 0.851 -- the white border's outer tone (the flood panels' colour = ink x this)
local CENTER = Vector2.new(0.5, 0.5)

local function shineOn(image: ImageLabel, asset: string)
	local shine = Instance.new("ImageLabel")
	shine.Name = "Shine"
	shine.BackgroundTransparency = 1
	shine.BorderSizePixel = 0
	shine.Image = asset
	shine.ScaleType = Enum.ScaleType.Stretch
	shine.AnchorPoint = CENTER
	shine.Position = UDim2.fromScale(0.5, 0.5)
	shine.Size = UDim2.fromScale(1, 1)
	shine.ZIndex = image.ZIndex
	shine:SetAttribute("NoTint", true)
	shine:SetAttribute("Note", "The white highlights: never painted with the killer's ink")
	shine.Parent = image
	return shine
end

-- every part is checked before anything moves (no half-done swap)
do
	local s = draft:FindFirstChild("Screen")
	assert(s, "the draft has no Screen")
	local b = s:FindFirstChild("Border")
	assert(b, "the draft has no Screen.Border")
	for key in BORDER_TINT do
		local name = string.format("TileR%sC%s", string.sub(key, 2, 2), string.sub(key, 4, 4))
		assert(b:FindFirstChild(name), "Screen.Border." .. name .. " is missing")
	end
	local c = s:FindFirstChild("SplatCard")
	assert(c, "the draft has no Screen.SplatCard")
	for _, path in { "Splat", "Droplet", "Countdown", "AvatarWell" } do
		assert(c:FindFirstChild(path), "Screen.SplatCard." .. path .. " is missing")
	end
	assert(c.AvatarWell:FindFirstChild("AvatarClip"), "Screen.SplatCard.AvatarWell.AvatarClip is missing")
	assert(c.AvatarWell.AvatarClip:FindFirstChild("Photo") == nil, "AvatarClip.Photo already exists")
	assert(s:FindFirstChild("SuperJumpHint"), "the draft has no Screen.SuperJumpHint")
end

local recording = CHS:TryBeginRecording("DeathScreen live as SplattedScreen")
local ok, result = pcall(function()
	local report = {}
	-- 1. park the current screen
	old.Enabled = false
	old.Name = "SplattedScreen_Group310"
	old.Parent = drafts
	table.insert(report, "parked: Drafts.SplattedScreen_Group310")

	-- 2. the draft becomes the live screen
	draft.Name = "SplattedScreen"
	draft.Enabled = false
	draft.Parent = UI
	draft:SetAttribute("FigmaNode", "Splatoon UI › Gameplay HUD › DeathScreen (486:474)")
	table.insert(report, "live: StarterGui.UI.SplattedScreen (was Drafts.SplattedScreen_Deathscreen)")
	local screen = draft:FindFirstChild("Screen")

	-- 3. the killer's ink: white art + untinted shines
	local border = screen:FindFirstChild("Border")
	border:SetAttribute("BaseShade", BASE_SHADE)
	border:SetAttribute("Note", "The slime border (3 x 3 tiles): white art painted with the killer's ink at runtime (ImageColor3 here = the design's magenta); each tile's Shine stays white")
	local tiles = 0
	for _, tile in border:GetChildren() do
		if tile:IsA("ImageLabel") then
			local r, c = string.match(tile.Name, "^TileR(%d)C(%d)$")
			local key = if r then string.format("r%sc%s", r, c) else nil
			if key and BORDER_TINT[key] then
				tile:SetAttribute("PinkImage", tile.Image)
				tile.Image = BORDER_TINT[key]
				tile.ImageColor3 = INK
				shineOn(tile, BORDER_SHINE[key])
				tiles += 1
			end
		end
	end
	table.insert(report, "border tiles: " .. tiles .. " white + shine")
	local card = screen:FindFirstChild("SplatCard")
	for name, art in { Splat = SPLAT, Droplet = DROPLET } do
		local image = card:FindFirstChild(name)
		assert(image and image:IsA("ImageLabel"), "SplatCard." .. name .. " is missing")
		image:SetAttribute("PinkImage", image.Image)
		image.Image = art.Tint
		image.ImageColor3 = INK
		image:SetAttribute("InkTint", true)
		image:SetAttribute("Note", "White art painted with the killer's ink at runtime; its Shine stays white")
		shineOn(image, art.Shine)
	end
	table.insert(report, "Splat and Droplet: white + shine, InkTint")

	-- 4. above the flood panels (the binder puts them at the border's ZIndex + 1); the killer's headshot
	border.ZIndex = 0
	card.ZIndex = 5
	screen:FindFirstChild("SuperJumpHint").ZIndex = 6
	local clip = card.AvatarWell:FindFirstChild("AvatarClip")
	assert(clip, "SplatCard.AvatarWell.AvatarClip is missing")
	local photo = Instance.new("ImageLabel")
	photo.Name = "Photo"
	photo.BackgroundTransparency = 1
	photo.BorderSizePixel = 0
	photo.Image = ""
	photo.ScaleType = Enum.ScaleType.Crop
	photo.AnchorPoint = CENTER
	photo.Position = UDim2.fromScale(0.5, 0.5)
	photo.Size = UDim2.fromScale(1, 1)
	photo.Visible = false
	local glyph = clip:FindFirstChild("Glyph")
	photo.ZIndex = (if glyph then glyph.ZIndex else 1) + 1
	photo:SetAttribute("Note", "The killer's avatar headshot (set by the game); the Glyph shows when there is none")
	photo.Parent = clip
	card.Countdown:SetAttribute("Note", "RESPAWN NOW: the countdown and the RespawnLabel under it (click / tap, or the Jump key once green)")
	table.insert(report, "ZIndex: Border 0, SplatCard 5, SuperJumpHint 6; AvatarClip.Photo added")
	return table.concat(report, "\n")
end)
if recording then
	CHS:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, result)

local off = 0
for _, d in UI.SplattedScreen:GetDescendants() do
	if d:IsA("GuiObject") and d.AnchorPoint ~= CENTER then
		off += 1
	end
end
return result .. "\nGuiObjects not anchored 0.5, 0.5: " .. off
