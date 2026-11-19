--!strict
--[[
	Credits — who made Inkwave and the credit for INKWAVE (MIT License, (c) 2026 Jayden Davis), the
	open-source game used as our gameplay specification, with its full license notice. No INKWAVE
	code or art ships in this project; fonts are Roblox built-ins.
]]

local Create = require(script.Parent.Parent.Parent.UI.Create)
local Common = require(script.Parent.Common)
local Kit = require(script.Parent.Parent.Kit)
local MenuTheme = require(script.Parent.Parent.MenuTheme)
local MenuTypes = require(script.Parent.Parent.MenuTypes)

type App = MenuTypes.App

local COLOR = MenuTheme.Color
local FONT = MenuTheme.Font

local SECTIONS: { { Title: string, Lines: { string } } } = {
	{
		Title = "INKWAVE ON ROBLOX",
		Lines = {
			"A Roblox-native ink shooter: turf painting, squid swimming and team battles.",
			"Built in Roblox Studio by the Inkwave team.",
		},
	},
	{
		Title = "INSPIRED BY INKWAVE",
		Lines = {
			"Gameplay reference: INKWAVE by Jayden Davis (github.com/jaydendavisnc/inkwave).",
			"Its rules, numbers and feel were rebuilt from scratch as a specification; no INKWAVE code or art is included.",
			"INKWAVE is released under the MIT License, Copyright (c) 2026 Jayden Davis.",
		},
	},
	{
		Title = "THANKS",
		Lines = {
			"Fonts: Fredoka One and Builder Sans (Roblox built-in fonts).",
			"Inkwave and INKWAVE are not affiliated with Nintendo.",
		},
	},
}

local MIT_NOTICE = table.concat({
	"MIT License",
	"",
	"Copyright (c) 2026 Jayden Davis",
	"",
	"Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the \"Software\"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:",
	"",
	"The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.",
	"",
	"THE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.",
}, "\n")

export type Credits = MenuTypes.Screen & {
	_app: App,
	_header: Common.Header,
	_left: Frame,
	_license: ScrollingFrame,
	_licenseButton: Kit.Button,
	_hints: Common.HintRow,
}

local Credits = {}

function Credits.new(app: App, parent: Frame): Credits
	local root = Create.frame({ Name = "Credits", Size = UDim2.fromScale(1, 1), Visible = false, Parent = parent })
	local header = Common.header(app, root, "CREDITS")
	local left = Create.frame({ Name = "Sections", Size = UDim2.fromOffset(900, 700), Parent = root })
	local y = 0
	for index, section in SECTIONS do
		local accent = if index == 2 then COLOR.Accent else COLOR.Accent2
		local bar = Create.box(accent, { Position = UDim2.fromOffset(0, y + 6), Size = UDim2.fromOffset(10, 34), Parent = left })
		Create.corner().Parent = bar
		Kit.display({
			Position = UDim2.fromOffset(26, y),
			Size = UDim2.fromOffset(860, 46),
			TextSize = 38,
			Text = section.Title,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = left,
		})
		y += 58
		for _, line in section.Lines do
			Kit.body({
				Position = UDim2.fromOffset(26, y),
				Size = UDim2.fromOffset(860, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				TextSize = 24,
				TextWrapped = true,
				Text = line,
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = left,
			})
			y += if #line > 80 then 64 else 34
		end
		y += 30
	end

	local license: ScrollingFrame = Create.new("ScrollingFrame", {
		Name = "License",
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(700, 620),
		BackgroundColor3 = COLOR.Ink,
		BackgroundTransparency = 0.06,
		BorderSizePixel = 0,
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = COLOR.Muted,
		Selectable = false,
		Parent = root,
	})
	Create.corner(MenuTheme.Size.Corner).Parent = license
	Create.stroke(3, COLOR.InkLine, 0.2).Parent = license
	Create.new("UIPadding", {
		PaddingTop = UDim.new(0, 24),
		PaddingBottom = UDim.new(0, 24),
		PaddingLeft = UDim.new(0, 28),
		PaddingRight = UDim.new(0, 28),
		Parent = license,
	})
	-- An explicit width: inside a ScrollingFrame a scale width ignores the right padding and the
	-- scroll bar, which clipped the text at the panel's edge.
	Create.label({
		Name = "Notice",
		Size = UDim2.fromOffset(700 - 28 * 2 - 16, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		FontFace = FONT.BodyMedium,
		TextSize = 19,
		TextColor3 = COLOR.Muted,
		TextWrapped = true,
		Text = MIT_NOTICE,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = license,
	})
	-- Selecting the license panel lets a controller scroll it with the stick.
	local licenseButton = Kit.button({
		Name = "LicenseButton",
		Text = "MIT LICENSE",
		Icon = "Info",
		Variant = "Ghost",
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(300, 64),
		TextSize = 26,
		Parent = root,
		OnActivate = function()
			app.Cue("Select")
			license.CanvasPosition = Vector2.new(0, if license.CanvasPosition.Y > 10 then 0 else 400)
		end,
	})
	licenseButton.Root.NextSelectionUp = header.Back.Root
	header.Back.Root.NextSelectionDown = licenseButton.Root

	local self: Credits = {
		Id = "Credits",
		Root = root,
		Show = function(self: Credits)
			self.Root.Visible = true
			Common.enter(self._left, Vector2.new(-60, 0))
		end,
		Hide = function(self: Credits)
			self.Root.Visible = false
		end,
		Layout = Credits.Layout,
		Step = function() end,
		DefaultFocus = function(self: Credits): GuiObject?
			return self._licenseButton.Root
		end,
		HandleBack = nil,
		HandleAdjust = nil,
		HandleTab = nil,
		Destroy = function(self: Credits)
			self._hints:Destroy()
			self.Root:Destroy()
		end,
		_app = app,
		_header = header,
		_left = left,
		_license = license,
		_licenseButton = licenseButton,
		_hints = Common.hintRow(app, root, { { Action = "Back", Text = "Back" } }),
	}
	return self
end

function Credits.Layout(self: Credits, size: Vector2, compact: boolean)
	local margin = Common.margin(compact)
	self._header:Layout(size, compact)
	local top = if compact then margin * 0.6 + 80 else margin * 0.7 + 130
	local scale = math.min(1, (size.Y - top - margin) / 700, (size.X - 2 * margin - 40) / 1640)
	local objects: { GuiObject } = { self._left, self._license }
	for _, object in objects do
		local found = object:FindFirstChildOfClass("UIScale")
		local uiScale: UIScale = if found ~= nil then found else Create.new("UIScale", { Parent = object })
		uiScale.Scale = scale
	end
	Common.place(self._left, UDim2.fromOffset(margin, top))
	Common.place(self._license, UDim2.fromOffset(size.X - margin, top + 80 * scale))
	Common.place(self._licenseButton.Root, UDim2.fromOffset(size.X - margin, top - 6))
	self._hints:Layout(size, compact)
end

return Credits
