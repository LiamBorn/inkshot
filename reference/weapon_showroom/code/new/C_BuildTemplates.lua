--!nocheck
--[[
	C_BuildTemplates — weapon showroom, stream C (2026-10-08). Promotes the two designer drafts to live screens and
	adds the template parts the plan asks for (PLAN §§2, 6; decisions S14-S17). Idempotent: every step checks
	whether it already ran. Run in Studio Edit mode (execute_luau: loadstring this file, then call it).

	  StarterGui.UI.Drafts.MonetizationPackScreen -> StarterGui.UI.MonetizationPackScreen   (the bundle card)
	  StarterGui.UI.Drafts.GunPreviewScreen       -> StarterGui.UI.GunPreviewScreen         (the showcase HUD)
	Untouched copies stay in Drafts as MonetizationPackScreen_Import / GunPreviewScreen_Import (rollback).

	Card (Screen.Bundle, the aspect-locked 650 x 450 card section):
	  ChestSingle.Sparkle -> Sparkle1
	  InspectBtn { Icon, Label }   a transparent button around the magnifier and "Click here to Inspect"
	  CloseBtn                     the shop's close-button art (Group 317), on the card's top-right corner (S15)
	  ChestSingle.PriceBtn.Content.Robux { Outline, Icon }   the Robux icon before the price (S14)
	  Screen.Backdrop              a full-screen dim (40 %) under the card; a click on it closes the card
	HUD:
	  StatsCard 60 px taller (701 -> 761 at 1080p); the Panel's header gets Rarity { Star1-5, Gap, Tier },
	  Weapon (the weapon's name next to the kills chip) and Description (S16); the rows and the chart move down
	  Offer { GiftBtn, PriceBtn, ViewBtn, Item1Btn, Item2Btn }   one aspect-locked section (the bottom group keeps
	  its layout on every screen); Owned2Btn -> Item1Btn (the selected look), Passive2Btn -> Item2Btn (the normal
	  look); ViewBtn { Shine, Outline, Icon, Label } the view tile in the tiles' style (S17)
	  PriceBtn.Content.Robux { Outline, Icon }
	  Touch { FireBtn, ReloadBtn, InspectBtn }   touch-only buttons (hidden in the template; the binder shows them)
	Every new GuiObject is anchored 0.5, 0.5, sized in scale units; outlines carry BaseThickness, shadows BaseOffset.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local StarterGui = game:GetService("StarterGui")

local DESIGN_W, DESIGN_H = 1920, 1080
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json")
local OUTLINE = Color3.fromRGB(10, 7, 18)
local ROBUX_IMAGE = "rbxasset://textures/ui/common/robux@3x.png"
local MAGNIFIER = "rbxassetid://92372084656505" -- the card's InspectIcon art

local log = {}
local function note(text: string)
	table.insert(log, text)
end

local function center(gui: GuiObject)
	gui.AnchorPoint = Vector2.new(0.5, 0.5)
end

local function stroke(parent: Instance, thickness: number, color: Color3?, transparency: number?, border: boolean?): UIStroke
	local s = Instance.new("UIStroke")
	s.Thickness = thickness
	s.Color = color or OUTLINE
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = if border then Enum.ApplyStrokeMode.Border else Enum.ApplyStrokeMode.Contextual
	s.LineJoinMode = Enum.LineJoinMode.Round
	s:SetAttribute("BaseThickness", thickness)
	s.Parent = parent
	return s
end

local function corner(parent: Instance, scale: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale, 0)
	c.Parent = parent
	return c
end

local function aspect(parent: Instance, ratio: number)
	local a = Instance.new("UIAspectRatioConstraint")
	a.AspectRatio = ratio
	a.Parent = parent
	return a
end

-- A designer text pair: Frame { Shadow, Text } FitLine labels (the import's style).
local function textPair(name: string, text: string, position: UDim2, size: UDim2, z: number, strokeBase: number, color: Color3?, align: Enum.TextXAlignment?): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	center(frame)
	frame.Position = position
	frame.Size = size
	frame.ZIndex = z
	for index, part in { "Shadow", "Text" } do
		local label = Instance.new("TextLabel")
		label.Name = part
		label.BackgroundTransparency = 1
		label.BorderSizePixel = 0
		center(label)
		label.Position = if part == "Shadow" then UDim2.fromScale(0.5, 0.55) else UDim2.fromScale(0.5, 0.5)
		label.Size = UDim2.fromScale(1, 1)
		label.ZIndex = index
		label.FontFace = FONT
		label.Text = text
		label.TextScaled = true
		label.TextColor3 = if part == "Shadow" then OUTLINE else (color or Color3.new(1, 1, 1))
		label.TextXAlignment = align or Enum.TextXAlignment.Center
		label:SetAttribute("FitLine", true)
		local constraint = Instance.new("UITextSizeConstraint")
		constraint.MaxTextSize = 100
		constraint.MinTextSize = 1
		constraint.Parent = label
		stroke(label, strokeBase)
		label.Parent = frame
	end
	return frame
end

-- The design-space rect (1080p px) of a GuiObject whose ancestors up to the screen use scale units only.
local function designRect(gui: GuiObject): (Vector2, Vector2)
	local chain = {}
	local current: Instance? = gui
	while current ~= nil and current:IsA("GuiObject") do
		table.insert(chain, 1, current)
		current = current.Parent
	end
	local pos, size = Vector2.zero, Vector2.new(DESIGN_W, DESIGN_H)
	for _, item in chain do
		local w = item.Size.X.Scale * size.X + item.Size.X.Offset
		local h = item.Size.Y.Scale * size.Y + item.Size.Y.Offset
		local a = item:FindFirstChildOfClass("UIAspectRatioConstraint")
		if a ~= nil and h > 0 then
			if w / h > a.AspectRatio then
				w = h * a.AspectRatio
			else
				h = w / a.AspectRatio
			end
		end
		local cx = pos.X + item.Position.X.Scale * size.X + item.Position.X.Offset + (0.5 - item.AnchorPoint.X) * w
		local cy = pos.Y + item.Position.Y.Scale * size.Y + item.Position.Y.Offset + (0.5 - item.AnchorPoint.Y) * h
		pos = Vector2.new(cx - w / 2, cy - h / 2)
		size = Vector2.new(w, h)
	end
	return pos + size / 2, size -- centre, size
end

-- Re-parents `gui` into `section` keeping its design rect (centre anchor, scale units).
local function moveInto(gui: GuiObject, section: GuiObject, sectionCenter: Vector2, sectionSize: Vector2)
	local c, s = designRect(gui)
	gui.Parent = section
	center(gui)
	gui.Position = UDim2.fromScale((c.X - (sectionCenter.X - sectionSize.X / 2)) / sectionSize.X, (c.Y - (sectionCenter.Y - sectionSize.Y / 2)) / sectionSize.Y)
	gui.Size = UDim2.fromScale(s.X / sectionSize.X, s.Y / sectionSize.Y)
end

-- The Robux icon (S14) before the price: Content { Robux { Outline, Icon }, Price }. Content widens to hold both;
-- StoreButtons re-centres the pair for other prices at runtime.
local function addRobux(priceBtn: Instance)
	local content = priceBtn:FindFirstChild("Content")
	if content == nil or content:FindFirstChild("Robux") ~= nil then
		return
	end
	local price = content:FindFirstChild("Price")
	local button = priceBtn :: GuiObject
	local _, bsize = designRect(button)
	local _, psize = designRect(price :: GuiObject)
	local contentHeight = (content :: GuiObject).Size.Y.Scale * bsize.Y
	local icon = math.floor(contentHeight * 0.78 + 0.5) -- px at 1080p
	local gap = math.max(4, math.floor(bsize.Y * 0.08 + 0.5))
	local textW = psize.X
	local total = icon + gap + textW
	-- Content keeps its centre and height and holds [icon][gap][text]
	local contentGui = content :: GuiObject
	contentGui.Size = UDim2.new(total / bsize.X, 0, contentGui.Size.Y.Scale, 0)
	local priceGui = price :: GuiObject
	priceGui.Position = UDim2.fromScale((icon + gap + textW / 2) / total, priceGui.Position.Y.Scale)
	priceGui.Size = UDim2.fromScale(textW / total, priceGui.Size.Y.Scale)
	local robux = Instance.new("Frame")
	robux.Name = "Robux"
	robux.BackgroundTransparency = 1
	robux.BorderSizePixel = 0
	center(robux)
	robux.Position = UDim2.fromScale((icon / 2) / total, 0.5)
	robux.Size = UDim2.fromScale(icon / total, icon / contentHeight)
	robux.ZIndex = 1
	aspect(robux, 1)
	-- a dark copy a little larger behind the white icon reads as the text's outline; a second one lower down is the
	-- hard drop shadow the price text has
	for _, spec in {
		{ Name = "Drop", Position = UDim2.fromScale(0.5, 0.56), Size = UDim2.fromScale(1.24, 1.24), Color = OUTLINE, Z = 1 },
		{ Name = "Outline", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.24, 1.24), Color = OUTLINE, Z = 2 },
		{ Name = "Icon", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Color = Color3.new(1, 1, 1), Z = 3 },
	} do
		local image = Instance.new("ImageLabel")
		image.Name = spec.Name
		image.BackgroundTransparency = 1
		image.BorderSizePixel = 0
		center(image)
		image.Position = spec.Position
		image.Size = spec.Size
		image.Image = ROBUX_IMAGE
		image.ImageColor3 = spec.Color
		image.ScaleType = Enum.ScaleType.Fit
		image.ZIndex = spec.Z
		image.Parent = robux
	end
	robux.Parent = content
	note("Robux icon on " .. priceBtn:GetFullName())
end

------------------------------------------------------------------------------------------------
-- Card
------------------------------------------------------------------------------------------------

local function buildCard(gui: ScreenGui)
	local screen = gui:FindFirstChild("Screen") :: Frame
	local bundle = screen:FindFirstChild("Bundle") :: Frame
	local chest = bundle:FindFirstChild("ChestSingle") :: Frame
	local sparkle = chest:FindFirstChild("Sparkle")
	if sparkle ~= nil then
		sparkle.Name = "Sparkle1"
		note("Sparkle -> Sparkle1")
	end
	-- InspectBtn { Icon, Label }
	if bundle:FindFirstChild("InspectBtn") == nil then
		local label = bundle:FindFirstChild("InspectLabel") :: Frame
		local icon = bundle:FindFirstChild("InspectIcon") :: ImageLabel
		local bc, bs = designRect(bundle)
		local lc, ls = designRect(label)
		local ic, is = designRect(icon)
		local pad = 6
		local left = math.min(lc.X - ls.X / 2, ic.X - is.X / 2) - pad
		local right = math.max(lc.X + ls.X / 2, ic.X + is.X / 2) + pad
		local top = math.min(lc.Y - ls.Y / 2, ic.Y - is.Y / 2) - pad
		local bottom = math.max(lc.Y + ls.Y / 2, ic.Y + is.Y / 2) + pad
		local button = Instance.new("ImageButton")
		button.Name = "InspectBtn"
		button.BackgroundTransparency = 1
		button.BorderSizePixel = 0
		button.Image = ""
		button.AutoButtonColor = false
		center(button)
		local origin = bc - bs / 2
		button.Position = UDim2.fromScale(((left + right) / 2 - origin.X) / bs.X, ((top + bottom) / 2 - origin.Y) / bs.Y)
		button.Size = UDim2.fromScale((right - left) / bs.X, (bottom - top) / bs.Y)
		button.ZIndex = 3
		button.Parent = bundle
		local btnCenter, btnSize = Vector2.new((left + right) / 2, (top + bottom) / 2), Vector2.new(right - left, bottom - top)
		moveInto(label, button, btnCenter, btnSize)
		label.Name = "Label"
		label.ZIndex = 1
		moveInto(icon, button, btnCenter, btnSize)
		icon.Name = "Icon"
		icon.ZIndex = 2
		note("InspectBtn { Icon, Label }")
	end
	-- CloseBtn (S15): the shop's close-button art (Group 317), anchors 0.5 like the lobby's LobbySettingsBtn
	if bundle:FindFirstChild("CloseBtn") == nil then
		local source = StarterGui.UI.Drafts.WeaponShopScreen_Group317.Screen.CloseBtn
		local button = source:Clone()
		for _, child in button:GetChildren() do
			if child:IsA("GuiObject") then
				local a = child.AnchorPoint
				child.Position = UDim2.new(
					child.Position.X.Scale + (0.5 - a.X) * child.Size.X.Scale,
					0,
					child.Position.Y.Scale + (0.5 - a.Y) * child.Size.Y.Scale,
					0
				)
				center(child)
			end
		end
		center(button)
		local _, bs = designRect(bundle)
		local w = 60
		local ratio = (button:FindFirstChildOfClass("UIAspectRatioConstraint") :: UIAspectRatioConstraint).AspectRatio
		local h = w / ratio
		-- on the card's top-right corner, a little outside (the title runs close to the right edge)
		button.Position = UDim2.fromScale((bs.X + 20) / bs.X, -16 / bs.Y)
		button.Size = UDim2.fromScale(w / bs.X, h / bs.Y)
		button.ZIndex = 6
		button.Parent = bundle
		note("CloseBtn (Group 317 art)")
	end
	addRobux(chest:FindFirstChild("PriceBtn"))
	-- Backdrop: the dim under the card (fades with the screen; a click on it closes the card)
	if screen:FindFirstChild("Backdrop") == nil then
		local dim = Instance.new("Frame")
		dim.Name = "Backdrop"
		dim.BackgroundColor3 = Color3.new(0, 0, 0)
		dim.BackgroundTransparency = 0.6
		dim.BorderSizePixel = 0
		center(dim)
		dim.Position = UDim2.fromScale(0.5, 0.5)
		dim.Size = UDim2.new(1, 600, 1, 600) -- past the safe area (notches) on every side
		dim.ZIndex = 0
		dim.Active = true -- sinks clicks: the lobby underneath gets none
		dim.Parent = screen
		note("Backdrop")
	end
	gui.Enabled = false
	gui:SetAttribute("Note", "Live bundle card since 2026-10-08 (weapon showroom, stream C). Import kept as Drafts.MonetizationPackScreen_Import.")
end

------------------------------------------------------------------------------------------------
-- HUD
------------------------------------------------------------------------------------------------

local HEADER = 60 -- px the StatsCard grows (S16)
local PANEL_OLD = 610 -- the Panel's height at 1080p

local function buildHud(gui: ScreenGui)
	local screen = gui:FindFirstChild("Screen") :: Frame
	local card = screen:FindFirstChild("StatsCard") :: Frame
	local panel = card:FindFirstChild("Panel") :: Frame
	-- 1. StatsCard + 60 px; the Panel's existing rows keep their pixel sizes and move down
	if panel:FindFirstChild("Rarity") == nil then
		local _, cardSize = designRect(card)
		local oldH = cardSize.Y
		local newH = oldH + HEADER
		local cardAspect = card:FindFirstChildOfClass("UIAspectRatioConstraint") :: UIAspectRatioConstraint
		cardAspect.AspectRatio = cardSize.X / newH
		card.Size = UDim2.fromScale(card.Size.X.Scale, card.Size.Y.Scale * newH / oldH)
		local panelTop = (panel.Position.Y.Scale - panel.Size.Y.Scale / 2) * oldH
		local panelH = panel.Size.Y.Scale * oldH
		local panelNew = panelH + HEADER
		panel.Size = UDim2.fromScale(panel.Size.X.Scale, panelNew / newH)
		panel.Position = UDim2.fromScale(panel.Position.X.Scale, (panelTop + panelNew / 2) / newH)
		for _, child in panel:GetChildren() do
			if not child:IsA("GuiObject") then
				continue
			end
			if child.Size.Y.Scale >= 0.95 then
				continue -- Halftone, Splatter, Shine, Outline: the whole panel
			end
			local y = child.Position.Y.Scale * panelH
			local h = child.Size.Y.Scale * panelH
			if child.Name == "Title" then
				-- stays where it is
			elseif child.Name == "KillsChip" then
				y = 124 -- the weapon name's row
			else
				y += HEADER
			end
			child.Position = UDim2.new(child.Position.X.Scale, child.Position.X.Offset, y / panelNew, 0)
			child.Size = UDim2.new(child.Size.X.Scale, child.Size.X.Offset, h / panelNew, 0)
		end
		local rowWidth = (panel:FindFirstChild("Stat1") :: GuiObject).Size.X.Scale
		-- Rarity: stars + tier, centred by a UIListLayout (hidden stars drop out)
		local rarity = Instance.new("Frame")
		rarity.Name = "Rarity"
		rarity.BackgroundTransparency = 1
		rarity.BorderSizePixel = 0
		center(rarity)
		rarity.Position = UDim2.fromScale(0.5, 93 / panelNew)
		rarity.Size = UDim2.fromScale(rowWidth, 24 / panelNew)
		rarity.ZIndex = 5
		local list = Instance.new("UIListLayout")
		list.FillDirection = Enum.FillDirection.Horizontal
		list.HorizontalAlignment = Enum.HorizontalAlignment.Center
		list.VerticalAlignment = Enum.VerticalAlignment.Center
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Padding = UDim.new(0.006, 0)
		list.Parent = rarity
		for i = 1, 5 do
			-- a square holder in the row; the glyph overflows it a little (the fallback font's star is small)
			local holder = Instance.new("Frame")
			holder.Name = "Star" .. i
			holder.BackgroundTransparency = 1
			holder.BorderSizePixel = 0
			center(holder)
			holder.Size = UDim2.fromScale(1, 1)
			holder.LayoutOrder = i
			holder.ZIndex = 1
			aspect(holder, 1)
			local star = Instance.new("TextLabel")
			star.Name = "Glyph"
			star.BackgroundTransparency = 1
			star.BorderSizePixel = 0
			center(star)
			star.Position = UDim2.fromScale(0.5, 0.52)
			star.Size = UDim2.fromScale(1.55, 1.55)
			star.ZIndex = 1
			star.FontFace = FONT
			star.Text = "★"
			star.TextScaled = true
			star.TextColor3 = Color3.fromRGB(232, 96, 104) -- Legendary (Rarity.Tiers); the binder paints the tier's colour
			stroke(star, 2)
			star.Parent = holder
			holder.Parent = rarity
		end
		local gap = Instance.new("Frame")
		gap.Name = "Gap"
		gap.BackgroundTransparency = 1
		gap.BorderSizePixel = 0
		center(gap)
		gap.Size = UDim2.fromScale(0.02, 1)
		gap.LayoutOrder = 6
		gap.Parent = rarity
		local tier = textPair("Tier", "LEGENDARY", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.36, 1), 2, 2, Color3.fromRGB(232, 96, 104))
		tier.LayoutOrder = 7
		tier.Parent = rarity
		rarity.Parent = panel
		-- Weapon: the weapon's name beside the kills chip (the binder centres the pair)
		local weapon = textPair("Weapon", "INK AK", UDim2.fromScale(0.3, 124 / panelNew), UDim2.fromScale(0.34, 22 / panelNew), 5, 2)
		weapon.Parent = panel
		local chip = panel:FindFirstChild("KillsChip") :: GuiObject
		chip.Position = UDim2.fromScale(0.68, chip.Position.Y.Scale)
		-- Description: one short line (two at most), the chart caption's colour
		local description = Instance.new("TextLabel")
		description.Name = "Description"
		description.BackgroundTransparency = 1
		description.BorderSizePixel = 0
		center(description)
		description.Position = UDim2.fromScale(0.5, 166 / panelNew)
		description.Size = UDim2.fromScale(rowWidth, 36 / panelNew)
		description.ZIndex = 5
		description.FontFace = FONT
		description.Text = "Steady full-auto rifle: keep your aim on target and strafe."
		description.TextScaled = true
		description.TextWrapped = true
		description.TextColor3 = Color3.fromRGB(182, 174, 214)
		local sizeLimit = Instance.new("UITextSizeConstraint")
		sizeLimit.MaxTextSize = 17
		sizeLimit.MinTextSize = 1
		sizeLimit:SetAttribute("BaseMaxTextSize", 17)
		sizeLimit.Parent = description
		description.Parent = panel
		note(string.format("StatsCard %d -> %d px, header Rarity / Weapon / Description", math.round(oldH), math.round(newH)))
	end
	-- 2. Item tiles: the authored selected / normal looks
	local owned = screen:FindFirstChild("Owned2Btn") or (screen:FindFirstChild("Offer") and screen.Offer:FindFirstChild("Owned2Btn"))
	if owned ~= nil then
		owned.Name = "Item1Btn"
		note("Owned2Btn -> Item1Btn")
	end
	local passive = screen:FindFirstChild("Passive2Btn") or (screen:FindFirstChild("Offer") and screen.Offer:FindFirstChild("Passive2Btn"))
	if passive ~= nil then
		passive.Name = "Item2Btn"
		note("Passive2Btn -> Item2Btn")
	end
	addRobux(screen:FindFirstChild("PriceBtn") or screen.Offer.PriceBtn)
	-- 3. Offer section { GiftBtn, PriceBtn, ViewBtn, Item1Btn, Item2Btn }
	if screen:FindFirstChild("Offer") == nil then
		local item1 = screen:FindFirstChild("Item1Btn") :: ImageButton
		local item2 = screen:FindFirstChild("Item2Btn") :: ImageButton
		local c1, s1 = designRect(item1)
		local c2 = designRect(item2)
		local pitch = c2.X - c1.X
		-- the view tile: the item tiles' style, left of the first item (the reference's "view | items" order)
		local view = item2:Clone()
		view.Name = "ViewBtn"
		local render = view:FindFirstChild("Render")
		if render ~= nil then
			render:Destroy()
		end
		local icon = Instance.new("ImageLabel")
		icon.Name = "Icon"
		icon.BackgroundTransparency = 1
		icon.BorderSizePixel = 0
		center(icon)
		icon.Position = UDim2.fromScale(0.5, 0.4)
		icon.Size = UDim2.fromScale(0.46, 0.46)
		icon.Image = MAGNIFIER
		icon.ScaleType = Enum.ScaleType.Fit
		icon.ZIndex = 3
		icon.Parent = view
		local label = textPair("Label", "SHOULDER", UDim2.fromScale(0.5, 0.79), UDim2.fromScale(0.8, 0.17), 4, 2)
		label.Parent = view
		view.Parent = screen
		view.Position = UDim2.fromScale((c1.X - pitch) / DESIGN_W, c1.Y / DESIGN_H)
		local members = {
			screen:FindFirstChild("GiftBtn") :: GuiObject,
			screen:FindFirstChild("PriceBtn") :: GuiObject,
			view,
			item1,
			item2,
		}
		local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
		local rects = {}
		for _, member in members do
			local c, s = designRect(member)
			rects[member] = { c, s }
			minX = math.min(minX, c.X - s.X / 2)
			maxX = math.max(maxX, c.X + s.X / 2)
			minY = math.min(minY, c.Y - s.Y / 2)
			maxY = math.max(maxY, c.Y + s.Y / 2)
		end
		local sectionCenter = Vector2.new((minX + maxX) / 2, (minY + maxY) / 2)
		local sectionSize = Vector2.new(maxX - minX, maxY - minY)
		local offer = Instance.new("Frame")
		offer.Name = "Offer"
		offer.BackgroundTransparency = 1
		offer.BorderSizePixel = 0
		center(offer)
		offer.Position = UDim2.fromScale(sectionCenter.X / DESIGN_W, sectionCenter.Y / DESIGN_H)
		offer.Size = UDim2.fromScale(sectionSize.X / DESIGN_W, sectionSize.Y / DESIGN_H)
		offer.ZIndex = 4
		aspect(offer, sectionSize.X / sectionSize.Y)
		offer.Parent = screen
		for _, member in members do
			local c, s = rects[member][1], rects[member][2]
			member.Parent = offer
			member.Position = UDim2.fromScale((c.X - minX) / sectionSize.X, (c.Y - minY) / sectionSize.Y)
			member.Size = UDim2.fromScale(s.X / sectionSize.X, s.Y / sectionSize.Y)
		end
		-- the tiles keep their authored z order inside the section
		note(string.format("Offer section %dx%d at (%d, %d) with ViewBtn", math.round(sectionSize.X), math.round(sectionSize.Y), math.round(sectionCenter.X), math.round(sectionCenter.Y)))
	end
	-- 4. Touch { FireBtn, ReloadBtn, InspectBtn }: touch devices only (S9 / §7)
	if screen:FindFirstChild("Touch") == nil then
		local box = { Left = 1504, Right = 1874, Top = 926, Bottom = 1062 }
		local w, h = box.Right - box.Left, box.Bottom - box.Top
		local touch = Instance.new("Frame")
		touch.Name = "Touch"
		touch.BackgroundTransparency = 1
		touch.BorderSizePixel = 0
		center(touch)
		touch.Position = UDim2.fromScale((box.Left + w / 2) / DESIGN_W, (box.Top + h / 2) / DESIGN_H)
		touch.Size = UDim2.fromScale(w / DESIGN_W, h / DESIGN_H)
		touch.ZIndex = 6
		touch.Visible = false
		aspect(touch, w / h)
		local offer = screen:FindFirstChild("Offer")
		local priceSource = offer:FindFirstChild("PriceBtn")
		local tileSource = offer:FindFirstChild("Item2Btn")
		local function circle(name: string, text: string, cx: number, cy: number, d: number, lime: boolean, z: number)
			local button = Instance.new("ImageButton")
			button.Name = name
			button.BackgroundColor3 = Color3.new(1, 1, 1)
			button.BackgroundTransparency = 0
			button.BorderSizePixel = 0
			button.Image = ""
			button.AutoButtonColor = false
			center(button)
			button.Position = UDim2.fromScale((cx - box.Left) / w, (cy - box.Top) / h)
			button.Size = UDim2.fromScale(d / w, d / h)
			button.ZIndex = z
			aspect(button, 1)
			corner(button, 0.5)
			local source = if lime then priceSource else tileSource
			local gradient = (source :: Instance):FindFirstChildOfClass("UIGradient"):Clone()
			gradient.Parent = button
			stroke(button, 4, OUTLINE, 0, true)
			for _, child in (source :: Instance):GetChildren() do
				if child.ClassName == "UIShadow" then
					child:Clone().Parent = button
					break
				end
			end
			local inner = Instance.new("Frame")
			inner.Name = "Outline"
			inner.BackgroundTransparency = 1
			inner.BorderSizePixel = 0
			center(inner)
			inner.Position = UDim2.fromScale(0.5, 0.5)
			inner.Size = UDim2.fromScale(0.92, 0.92)
			inner.ZIndex = 2
			corner(inner, 0.5)
			stroke(inner, 2, if lime then Color3.fromRGB(234, 255, 166) else Color3.new(1, 1, 1), if lime then 0.15 else 0.88, true)
			inner.Parent = button
			local label = textPair("Label", text, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(if lime then 0.62 else 0.8, if lime then 0.26 else 0.2), 3, if lime then 3 else 2)
			label.Parent = button
			button.Parent = touch
			return button
		end
		circle("FireBtn", "FIRE", 1800, 994, 128, true, 3)
		circle("ReloadBtn", "RELOAD", 1670, 1012, 92, false, 2)
		circle("InspectBtn", "INSPECT", 1560, 1012, 92, false, 1)
		touch.Parent = screen
		note("Touch { FireBtn, ReloadBtn, InspectBtn } (hidden)")
	end
	gui.Enabled = false
	gui:SetAttribute("Note", "Live showcase HUD since 2026-10-08 (weapon showroom, stream C). Import kept as Drafts.GunPreviewScreen_Import.")
end

------------------------------------------------------------------------------------------------
-- Run
------------------------------------------------------------------------------------------------

return function(): string
	local UI = StarterGui:FindFirstChild("UI")
	local drafts = UI:FindFirstChild("Drafts")
	local recording = ChangeHistoryService:TryBeginRecording("Weapon showroom C: live bundle card + showcase HUD")
	local ok, err = pcall(function()
		for _, name in { "MonetizationPackScreen", "GunPreviewScreen" } do
			local live = UI:FindFirstChild(name)
			local draft = drafts:FindFirstChild(name)
			if drafts:FindFirstChild(name .. "_Import") == nil and draft ~= nil then
				local copy = draft:Clone()
				copy.Name = name .. "_Import"
				copy.Enabled = false
				copy:SetAttribute("Note", "The untouched import (2026-10-08). The live screen is StarterGui.UI." .. name .. " (weapon showroom, stream C).")
				copy.Parent = drafts
				note("backup Drafts." .. name .. "_Import")
			end
			if live == nil and draft ~= nil then
				draft.Parent = UI
				live = draft
				note("moved " .. name .. " out of Drafts")
			end
			assert(live ~= nil, "no " .. name)
			live.Enabled = false
		end
		buildCard(UI.MonetizationPackScreen)
		buildHud(UI.GunPreviewScreen)
	end)
	if recording ~= nil then
		ChangeHistoryService:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
	end
	if not ok then
		error(err, 0)
	end
	return table.concat(log, "\n")
end
