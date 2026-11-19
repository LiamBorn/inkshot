--[[
	template_v2.lua — builds StarterGui.UI.Drafts.PassScreen_V2, the lobby's Pass screen (LobbyHUDNew plan D2: until a
	Season Pass is designed, the lobby's Pass button opens THIS WEEK'S QUESTS). Pass session, 2026-10-19;
	reference/lobby_hud_new/build/CONTRACT.md §3.1, record reference/pass_quests/build/CHANGES.md.

	Run in Edit mode (served from the build folder, checksum-checked, loadstring). It returns a one-screen report.

	  * The main panel is a CLONE of StarterGui.UI.LeaderboardQuestsScreen.Screen.Quests (the TAB board's quests half,
	    Figma "Leaderbord&Quests" 668:146; the original is never changed), centred and scaled up K times: its Size grows
	    in Scale (the aspect lock stays), and every pixel attribute UiScale reads below it (BaseThickness, BaseBlur,
	    BaseOffset, BaseSpread) is multiplied by K, so outlines and shadows keep the panel's proportions.
	    QuestController.QuestPanel binds it unchanged (PassController).
	  * Screen.Heading: "PASS" (a Figma-style text frame: Shadow + Text, FitLine) and a small "This week's quests" line.
	  * Screen.BackBtn: the InkShot red BACK button (Figma Gamemodes 962:26: 180 x 68 at 94-274 x 952-1020). It reuses
	    Drafts.GamemodesScreen_Import's BackBtn when that import exists, else it is built natively in that look
	    (red gradient, rounded corners, white "BACK" with a dark red outline, Hover / Pressed layers for UiFx).
	  * Screen.Version: the version line (PassController fills it: "v12544 (BETA) • United States • 31ms").
	  * Screen.Backdrop: a dim over the 3D lobby, never Active (the lobby's free mouse turns the camera through it).
	  * Runtime "Pose" UIScales on Quests and Heading (the entrance; UiFx owns the BackBtn's UIScale, UiScreens owns
	    Screen's).
	Every GuiObject is anchored 0.5, 0.5, sized and placed in Scale (phone, tablet, console, PC); no Active frame.
	ScreenGui settings as the other Figma screens, including the standard Scaler LocalScript (copied from a live screen,
	4123 bytes / 4277262801, CONTRACT.md §3.1 as updated 2026-10-19; UiScreens strips it from its clones and UiScale
	does its job at runtime).
	Rebuilding: an existing PassScreen_V2 is renamed PassScreen_V2_old, the new one is built and checked, then the old
	one is destroyed (or put back if the check fails).
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local StarterGui = game:GetService("StarterGui")

local DESIGN_W, DESIGN_H = 1920, 1080
local NAME = "PassScreen_V2"
local OLD_NAME = NAME .. "_old"
local K = 1.55 -- the panel against the TAB board's 300 x 472 design: 465 x 732
local SCALER_BYTES, SCALER_SUM = 4123, 4277262801 -- the standard Scaler every live screen carries

local INK_DARK = Color3.fromRGB(10, 7, 18)
local LIME = Color3.fromRGB(178, 240, 44)
local WHITE = Color3.new(1, 1, 1)
local BACK_TOP = Color3.fromRGB(236, 80, 87) -- sampled from the Gamemodes render (reference/gamemodes_figma_export)
local BACK_BOTTOM = Color3.fromRGB(125, 7, 17)
local BACK_INK = Color3.fromRGB(64, 5, 8)

local FREDOKA = Font.new("rbxasset://fonts/families/FredokaOne.json")

local UI = StarterGui:FindFirstChild("UI")
assert(UI ~= nil, "no StarterGui.UI")
local DRAFTS = UI:FindFirstChild("Drafts")
assert(DRAFTS ~= nil, "no StarterGui.UI.Drafts")
local BOARD = UI:FindFirstChild("LeaderboardQuestsScreen")
local SOURCE = if BOARD ~= nil then BOARD:FindFirstChild("Screen") else nil
SOURCE = if SOURCE ~= nil then SOURCE:FindFirstChild("Quests") else nil
assert(SOURCE ~= nil and SOURCE:IsA("GuiObject"), "no StarterGui.UI.LeaderboardQuestsScreen.Screen.Quests")
assert((SOURCE :: Instance):FindFirstChild("Panel") ~= nil, "the board's Quests has no Panel")

local function scale(cx: number, cy: number, w: number, h: number): (UDim2, UDim2)
	return UDim2.fromScale(cx / DESIGN_W, cy / DESIGN_H), UDim2.fromScale(w / DESIGN_W, h / DESIGN_H)
end

local function new(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(className)
	for key, value in props do
		(instance :: any)[key] = value
	end
	if parent ~= nil then
		instance.Parent = parent
	end
	return instance
end

local function frame(name: string, position: UDim2, size: UDim2, z: number, parent: Instance): Frame
	return new("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = size,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Active = false,
		ZIndex = z,
	}, parent)
end

local function stroke(parent: Instance, color: Color3, thickness: number)
	new("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, -- text outline, never a box (gotchas)
		Color = color,
		Thickness = thickness,
		LineJoinMode = Enum.LineJoinMode.Round,
	}, parent):SetAttribute("BaseThickness", thickness)
end

local function label(name: string, text: string, color: Color3, position: UDim2, size: UDim2, z: number, parent: Instance): TextLabel
	local l: TextLabel = new("TextLabel", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = size,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = FREDOKA,
		Text = text,
		TextColor3 = color,
		TextWrapped = false, -- before TextScaled (TextWrapped after it switches scaling off: gotchas)
		ZIndex = z,
	}, parent)
	l.TextScaled = true
	new("UITextSizeConstraint", { MinTextSize = 1, MaxTextSize = 100 }, l)
	return l
end

-- A Figma-style text frame: Shadow (dark, dropped) + Text, both one-line FitLine labels with an outline.
local function textFrame(
	name: string,
	text: string,
	color: Color3,
	ink: Color3,
	outline: number,
	drop: number,
	position: UDim2,
	size: UDim2,
	z: number,
	parent: Instance
): Frame
	local holder = frame(name, position, size, z, parent)
	for index, part in { "Shadow", "Text" } do
		local at = if part == "Shadow" then UDim2.fromScale(0.5, 0.5 + drop) else UDim2.fromScale(0.5, 0.5)
		local l = label(part, text, if part == "Shadow" then ink else color, at, UDim2.fromScale(1, 1), index, holder)
		l:SetAttribute("FitLine", true)
		stroke(l, ink, outline)
	end
	return holder
end

-- Every pixel attribute UiScale reads below `root`, times k (and the drawn value at the design size).
local function scalePixels(root: Instance, k: number): number
	local n = 0
	for _, item in root:GetDescendants() do
		if item:IsA("UIStroke") then
			local base = item:GetAttribute("BaseThickness")
			if type(base) == "number" then
				item:SetAttribute("BaseThickness", base * k)
				item.Thickness = base * k
				n += 1
			end
		elseif item.ClassName == "UIShadow" then
			local shadow = item :: any
			local blur = item:GetAttribute("BaseBlur")
			if type(blur) == "number" then
				item:SetAttribute("BaseBlur", blur * k)
				pcall(function()
					shadow.BlurRadius = UDim.new(0, math.round(blur * k))
				end)
			end
			local offset = item:GetAttribute("BaseOffset")
			if typeof(offset) == "Vector2" then
				local scaled = offset * k
				item:SetAttribute("BaseOffset", scaled)
				pcall(function()
					shadow.Offset = UDim2.fromOffset(math.round(scaled.X), math.round(scaled.Y))
				end)
			end
			local spread = item:GetAttribute("BaseSpread")
			if type(spread) == "number" then
				item:SetAttribute("BaseSpread", spread * k)
				pcall(function()
					local px = math.round(spread * k)
					shadow.Spread = UDim2.fromOffset(px, px)
				end)
			end
			n += 1
		end
	end
	return n
end

-- The Gamemodes import's red BACK button, when that session's import is in Drafts.
local function importedBack(): GuiButton?
	local import = DRAFTS:FindFirstChild("GamemodesScreen_Import")
	if import == nil then
		return nil
	end
	for _, item in import:GetDescendants() do
		if item:IsA("GuiButton") and string.lower(item.Name) == "backbtn" then
			return item
		end
	end
	return nil
end

local function nativeBack(parent: Instance): ImageButton
	local position, size = scale(184, 986, 180, 68)
	local back: ImageButton = new("ImageButton", {
		Name = "BackBtn",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = size,
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Image = "",
		AutoButtonColor = false,
		Selectable = true,
		ZIndex = 5,
	})
	new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, BACK_TOP),
			ColorSequenceKeypoint.new(1, BACK_BOTTOM),
		}),
	}, back)
	new("UICorner", { CornerRadius = UDim.new(0.075, 0) }, back)
	new("UIAspectRatioConstraint", { AspectRatio = 180 / 68 }, back)
	-- UiFx shows these on hover / press (hidden at rest)
	for _, layer in { { "Hover", WHITE, 0.84 }, { "Pressed", INK_DARK, 0.7 } } do
		local f = frame(layer[1], UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), 1, back)
		f.BackgroundColor3 = layer[2]
		f.BackgroundTransparency = layer[3]
		f.Visible = false
		new("UICorner", { CornerRadius = UDim.new(0.075, 0) }, f)
	end
	textFrame("Label", "BACK", WHITE, BACK_INK, 2.2, 0.07, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.62, 0.5), 2, back)
	back.Parent = parent
	return back
end

local function adoptBack(source: GuiButton, parent: Instance): GuiButton
	local back = source:Clone()
	back.Name = "BackBtn"
	back.AnchorPoint = Vector2.new(0.5, 0.5)
	local position, size = scale(184, 986, 180, 68)
	back.Position = position
	back.Size = size
	back.ZIndex = 5
	back.Selectable = true
	back.Parent = parent
	return back
end

-- The look of the live lobby's version lines (the InkShot Loadout has one), else Fredoka One.
local function versionFont(): Font
	for _, screenName in { "LobbyScreen", "WeaponsScreen", "EquipScreen" } do
		local screen = UI:FindFirstChild(screenName)
		local found = if screen ~= nil then screen:FindFirstChild("Version", true) else nil
		if found ~= nil and found:IsA("TextLabel") then
			return found.FontFace
		end
	end
	return FREDOKA
end

local function sum(text: string): number
	local h = 0
	for i = 1, #text do
		h = (h * 31 + string.byte(text, i)) % 4294967296
	end
	return h
end

local function isStandardScaler(item: Instance?): boolean
	if item == nil or not item:IsA("LocalScript") or item.Name ~= "Scaler" then
		return false
	end
	local source = (item :: LocalScript).Source
	return #source == SCALER_BYTES and sum(source) == SCALER_SUM
end

-- The standard Scaler, from the board this panel comes from, else any live screen.
local function standardScaler(): LocalScript
	local candidates = { BOARD }
	for _, child in UI:GetChildren() do
		if child:IsA("ScreenGui") and child ~= BOARD then
			table.insert(candidates, child)
		end
	end
	for _, screen in candidates do
		local scaler = if screen ~= nil then screen:FindFirstChild("Scaler") else nil
		if isStandardScaler(scaler) then
			return scaler :: LocalScript
		end
	end
	error("no live screen has the standard Scaler (" .. SCALER_BYTES .. " bytes, " .. SCALER_SUM .. ")", 0)
end

local function build(): ScreenGui
	local gui: ScreenGui = new("ScreenGui", {
		Name = NAME,
		Enabled = false,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ResetOnSpawn = false,
		DisplayOrder = 0, -- UiScreens sets it from ScreenPolicy (Menu, Order 6)
	})
	gui:SetAttribute("Version", "QuestsPass")
	gui:SetAttribute("DesignWidth", DESIGN_W)
	gui:SetAttribute("DesignHeight", DESIGN_H)
	gui:SetAttribute("Source", "LeaderboardQuestsScreen.Screen.Quests (Figma Splatoon UI › Gameplay HUD › Leaderbord&Quests 668:146), scaled x" .. K)
	gui:SetAttribute(
		"Note",
		"2026-10-19 LobbyHUDNew D2: the lobby's Pass button opens this week's quests until a Season Pass is designed. "
			.. "PassController binds QuestController.QuestPanel on Screen.Quests. Built by reference/pass_quests/build/template_v2.lua"
	)

	standardScaler():Clone().Parent = gui

	local screen = frame("Screen", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), 1, gui)

	local backdrop = frame("Backdrop", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), 1, screen)
	backdrop.BackgroundColor3 = INK_DARK
	backdrop.BackgroundTransparency = 0.45
	backdrop.Active = false
	backdrop:SetAttribute("Note", "dims the 3D lobby; never Active (the lobby's free mouse turns the camera through it)")

	-- Heading: 600 x 140 at (960, 150)
	local hp, hs = scale(960, 150, 600, 140)
	local heading = frame("Heading", hp, hs, 3, screen)
	new("UIAspectRatioConstraint", { AspectRatio = 600 / 140 }, heading)
	new("UIScale", { Name = "Pose", Scale = 1 }, heading)
	textFrame("Title", "PASS", WHITE, INK_DARK, 4.5, 0.045, UDim2.fromScale(0.5, 48 / 140), UDim2.fromScale(1, 84 / 140), 1, heading)
	local sub = label("Subtitle", "This week's quests", LIME, UDim2.fromScale(0.5, 112 / 140), UDim2.fromScale(1, 34 / 140), 2, heading)
	sub:SetAttribute("FitLine", true)
	stroke(sub, INK_DARK, 2.5)

	-- The panel: the board's Quests, 465 x 732 at (960, 598)
	local quests = (SOURCE :: GuiObject):Clone()
	quests.Name = "Quests"
	quests.AnchorPoint = Vector2.new(0.5, 0.5)
	local qp, qs = scale(960, 598, 300 * K, 472 * K)
	quests.Position = qp
	quests.Size = qs
	quests.ZIndex = 4
	quests.Visible = true
	scalePixels(quests, K)
	local subtitle = quests:FindFirstChild("Panel") and quests.Panel:FindFirstChild("Subtitle")
	if subtitle ~= nil and subtitle:IsA("TextLabel") then
		subtitle.Text = "New quests every week" -- QuestPanel.Subtitle (bind writes it too); the preview reads right
	end
	if quests:FindFirstChild("Pose") == nil then
		new("UIScale", { Name = "Pose", Scale = 1 }, quests)
	end
	quests.Parent = screen

	-- BACK
	local source = importedBack()
	local back = if source ~= nil then adoptBack(source, screen) else nativeBack(screen)
	back:SetAttribute("Art", if source ~= nil then "GamemodesScreen_Import" else "Native (Figma Gamemodes 962:26 look)")

	-- the version line: 960 x 24 at (960, 1055)
	local vp, vs = scale(960, 1055, 960, 24)
	local version = label("Version", "v12544 (BETA) • United States • 31ms", WHITE, vp, vs, 3, screen)
	version.FontFace = versionFont()
	version.TextTransparency = 0.5 -- the design's black 38 % reads on the lobby sky, not on the dim: light grey here

	return gui
end

-- The checks (also the spec's template contract).
local function check(gui: ScreenGui): (boolean, { string })
	local problems: { string } = {}
	local function need(ok: boolean, what: string)
		if not ok then
			table.insert(problems, what)
		end
	end
	need(gui.Enabled == false, "Enabled")
	need(gui.IgnoreGuiInset == true, "IgnoreGuiInset")
	need(gui.ScreenInsets == Enum.ScreenInsets.DeviceSafeInsets, "ScreenInsets")
	need(gui.ZIndexBehavior == Enum.ZIndexBehavior.Sibling, "ZIndexBehavior")
	need(gui.ResetOnSpawn == false, "ResetOnSpawn")
	need(gui:GetAttribute("Version") == "QuestsPass", "Version attribute")
	need(gui:GetAttribute("DesignWidth") == DESIGN_W and gui:GetAttribute("DesignHeight") == DESIGN_H, "Design size")
	local screen = gui:FindFirstChild("Screen")
	need(screen ~= nil, "Screen")
	local back = screen and screen:FindFirstChild("BackBtn")
	need(back ~= nil and back:IsA("GuiButton"), "Screen.BackBtn (GuiButton)")
	local version = screen and screen:FindFirstChild("Version")
	need(version ~= nil and version:IsA("TextLabel"), "Screen.Version (TextLabel)")
	local panel = screen and screen:FindFirstChild("Quests") and screen.Quests:FindFirstChild("Panel")
	need(panel ~= nil, "Screen.Quests.Panel")
	for i = 1, 3 do
		need(panel ~= nil and panel:FindFirstChild("Quest" .. i) ~= nil, "Quest" .. i)
	end
	local backdrop = screen and screen:FindFirstChild("Backdrop")
	need(backdrop ~= nil and backdrop:IsA("GuiObject") and not backdrop.Active, "Screen.Backdrop (not Active)")
	need(isStandardScaler(gui:FindFirstChild("Scaler")), "the standard Scaler LocalScript")
	for _, item in gui:GetDescendants() do
		if item:IsA("LuaSourceContainer") then
			if item.Parent ~= gui or not isStandardScaler(item) then
				table.insert(problems, "script " .. item:GetFullName())
			end
		elseif item:IsA("GuiObject") then
			if item.AnchorPoint ~= Vector2.new(0.5, 0.5) then
				table.insert(problems, "anchor " .. item:GetFullName())
			end
			if item.Position.X.Offset ~= 0 or item.Position.Y.Offset ~= 0 or item.Size.X.Offset ~= 0 or item.Size.Y.Offset ~= 0 then
				table.insert(problems, "offset " .. item:GetFullName())
			end
			if item.Active and not item:IsA("GuiButton") then
				table.insert(problems, "Active " .. item:GetFullName())
			end
		end
	end
	return #problems == 0, problems
end

local function count(gui: Instance): (number, number)
	local guiObjects, all = 0, 0
	for _, item in gui:GetDescendants() do
		all += 1
		if item:IsA("GuiObject") then
			guiObjects += 1
		end
	end
	return guiObjects, all
end

local recording = ChangeHistoryService:TryBeginRecording("PassScreen_V2 template (Pass session)")
local ok, result = pcall(function(): string
	local existing = DRAFTS:FindFirstChild(NAME)
	if existing ~= nil then
		local stale = DRAFTS:FindFirstChild(OLD_NAME)
		if stale ~= nil then
			stale:Destroy()
		end
		existing.Name = OLD_NAME
	end
	local gui = build()
	local fine, problems = check(gui)
	if not fine then
		gui:Destroy()
		local old = DRAFTS:FindFirstChild(OLD_NAME)
		if old ~= nil then
			old.Name = NAME
		end
		return "REFUSED: " .. table.concat(problems, "; ")
	end
	gui.Parent = DRAFTS
	local old = DRAFTS:FindFirstChild(OLD_NAME)
	if old ~= nil then
		old:Destroy()
	end
	local guiObjects, all = count(gui)
	return string.format(
		"built %s: %d GuiObjects / %d instances, anchors off 0, offsets 0, Active frames 0, scripts = the standard Scaler only; BackBtn art = %s; source %s unchanged",
		gui:GetFullName(),
		guiObjects,
		all,
		tostring(gui.Screen.BackBtn:GetAttribute("Art")),
		(SOURCE :: Instance):GetFullName()
	)
end)
if recording ~= nil then
	pcall(function()
		ChangeHistoryService:FinishRecording(
			recording,
			if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel
		)
	end)
end
if not ok then
	error(result, 0)
end
return result
