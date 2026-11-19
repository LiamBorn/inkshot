--!strict
--[[
	Banner: the admin announcement banner, shown to EVERY player (admin or not) in the lobby and in matches.
	Owner: client helper, admin panel 2026-10-08. CONTRACT.md §4.4 (AdminAnnouncement) and §7, PLAN.md §6 announce.

	The panel's dark style: a black, 40 % see-through rounded box (12 px corners) with "Announcement from <name>"
	in small grey Builder Sans and the (server-filtered) text in white below it, wrapped. It sits first in the
	AdminPanel column (above the command bar and the result feed), drops 6 px and fades in, holds Hold seconds
	(+ PerChar per character, at most MaxHold) and fades out. A newer announcement replaces the shown one.

	  Banner.new(column, options?) -> Banner      column = PanelView:GetColumn()
	  banner:Show(text, from?)   banner:Hide(instant?)   banner:IsShowing()   banner:Inspect()   banner:Destroy()
	  Banner.holdTime(text, cfg?) -> number       pure
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local AdminUiConfig = require(ReplicatedStorage.Shared.Config.AdminUiConfig)
local UiFx = require(script.Parent.Parent.Parent.UI.UiFx)

type Config = typeof(AdminUiConfig)

export type Options = { Config: Config? }

export type Banner = {
	Show: (self: Banner, text: string, from: string?) -> (),
	Hide: (self: Banner, instant: boolean?) -> (),
	IsShowing: (self: Banner) -> boolean,
	Inspect: (self: Banner) -> { [string]: any },
	Destroy: (self: Banner) -> (),
}

local Banner = {}

function Banner.holdTime(text: string, cfg: Config?): number
	local b = (cfg or AdminUiConfig).Banner
	local chars = utf8.len(text) or #text
	return math.min(b.Hold + chars * b.PerChar, b.MaxHold)
end

local function textSize(text: string, size: number, bold: boolean, width: number): Vector2
	local ok, bounds = pcall(function(): Vector2
		return TextService:GetTextSize(
			text,
			size,
			if bold then Enum.Font.BuilderSansBold else Enum.Font.BuilderSansMedium,
			Vector2.new(width, 4096)
		)
	end)
	if ok then
		return Vector2.new(math.ceil(bounds.X), math.ceil(bounds.Y))
	end
	local chars = utf8.len(text) or #text
	local perLine = math.max(1, math.floor(width / (size * 0.55)))
	return Vector2.new(math.min(width, chars * size * 0.55), size * math.ceil(chars / perLine))
end

function Banner.new(column: Instance, options: Options?): Banner
	local cfg: Config = if options ~= nil and options.Config ~= nil then options.Config else AdminUiConfig
	local b = cfg.Banner
	local T = cfg.Tweens
	local holder: Frame? = nil
	local token = 0
	local showing = false
	local lastText = ""
	local lastFrom: string? = nil
	local self = {} :: Banner

	local function clear()
		if holder ~= nil then
			(holder :: Frame):Destroy()
			holder = nil
		end
	end

	function self.Show(_self: Banner, text: string, from: string?)
		if type(text) ~= "string" or text == "" then
			return
		end
		token += 1
		local mine = token
		clear()
		showing = true
		lastText, lastFrom = text, from
		local fromText = if type(from) == "string" and from ~= "" then string.format(b.FromFormat, from) else "Announcement"
		local inner = b.MaxWidth - 2 * b.PaddingX
		local body = textSize(text, b.TextSize, true, inner)
		local head = textSize(fromText, b.FromTextSize, false, inner)
		local width = math.clamp(math.max(body.X, head.X) + 2 * b.PaddingX + 4, b.MinWidth, b.MaxWidth)
		local height = b.PaddingY * 2 + head.Y + 4 + body.Y
		local frame = Instance.new("Frame")
		frame.Name = "Banner"
		frame.LayoutOrder = 1
		frame.BackgroundTransparency = 1
		frame.BorderSizePixel = 0
		frame.Size = UDim2.fromOffset(width, height)
		local box = Instance.new("Frame")
		box.Name = "Box"
		box.BackgroundColor3 = b.Color
		box.BackgroundTransparency = b.Transparency
		box.BorderSizePixel = 0
		box.Size = UDim2.fromScale(1, 1)
		box.Parent = frame
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0, b.Corner)
		round.Parent = box
		local fromLabel = Instance.new("TextLabel")
		fromLabel.Name = "From"
		fromLabel.BackgroundTransparency = 1
		fromLabel.Position = UDim2.fromOffset(b.PaddingX, b.PaddingY)
		fromLabel.Size = UDim2.new(1, -2 * b.PaddingX, 0, head.Y)
		fromLabel.FontFace = Font.new(cfg.Font.Family, cfg.Font.Regular)
		fromLabel.TextSize = b.FromTextSize
		fromLabel.TextColor3 = b.TextColor
		fromLabel.TextTransparency = b.FromTransparency
		fromLabel.Text = fromText
		fromLabel.TextTruncate = Enum.TextTruncate.AtEnd
		fromLabel.Parent = box
		local textLabel = Instance.new("TextLabel")
		textLabel.Name = "Text"
		textLabel.BackgroundTransparency = 1
		textLabel.Position = UDim2.fromOffset(b.PaddingX, b.PaddingY + head.Y + 4)
		textLabel.Size = UDim2.new(1, -2 * b.PaddingX, 0, body.Y)
		textLabel.FontFace = Font.new(cfg.Font.Family, cfg.Font.Selected)
		textLabel.TextSize = b.TextSize
		textLabel.TextColor3 = b.TextColor
		textLabel.TextWrapped = true
		textLabel.Text = text
		textLabel.Parent = box
		frame.Parent = column
		holder = frame
		if not UiFx.IsReducedMotion() then
			box.Position = UDim2.fromOffset(0, -cfg.Tweens.ResultDrop)
			box.BackgroundTransparency = 1
			fromLabel.TextTransparency = 1
			textLabel.TextTransparency = 1
			local info = TweenInfo.new(T.BannerIn, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			UiFx.Tween(box, info, { Position = UDim2.fromOffset(0, 0), BackgroundTransparency = b.Transparency })
			UiFx.Tween(fromLabel, info, { TextTransparency = b.FromTransparency })
			UiFx.Tween(textLabel, info, { TextTransparency = 0 })
		end
		task.delay(Banner.holdTime(text, cfg), function()
			if token == mine then
				self:Hide(false)
			end
		end)
	end

	function self.Hide(_self: Banner, instant: boolean?)
		token += 1
		local mine = token
		showing = false
		local frame = holder
		if frame == nil then
			return
		end
		if instant or UiFx.IsReducedMotion() then
			clear()
			return
		end
		local info = TweenInfo.new(T.BannerOut, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		for _, child in frame:GetDescendants() do
			if child:IsA("TextLabel") then
				UiFx.Tween(child, info, { TextTransparency = 1 })
			elseif child:IsA("Frame") then
				UiFx.Tween(child, info, { BackgroundTransparency = 1 })
			end
		end
		task.delay(T.BannerOut + 0.02, function()
			if token == mine and holder == frame then
				clear()
			end
		end)
	end

	function self.IsShowing(_self: Banner): boolean
		return showing
	end

	function self.Inspect(_self: Banner): { [string]: any }
		local frame = holder
		return {
			Showing = showing,
			Text = lastText,
			From = lastFrom,
			Width = if frame ~= nil then frame.Size.X.Offset else 0,
			Height = if frame ~= nil then frame.Size.Y.Offset else 0,
		}
	end

	function self.Destroy(_self: Banner)
		token += 1
		showing = false
		clear()
	end

	return self
end

return Banner
