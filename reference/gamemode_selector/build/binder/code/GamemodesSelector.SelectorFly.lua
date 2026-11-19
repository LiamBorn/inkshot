--!strict
--[[
	GamemodesController.GamemodesSelector.SelectorFly - E7 (PLAN S5a, D10 *): when the selector closes during a search or
	after Match found, a copy of the searched card flies into the Matching Bar's card (Gamemode Selector build, gs-binder,
	2026-11-13; record build/binder/CHANGES.md). The copy is a CanvasGroup in its own runtime ScreenGui one DisplayOrder
	above the Matching Bar (54), so the selector's hide never cuts it and it lands ON the bar, not under it.

	  Fly.target(gui, controllers?, setting?) -> (centre: Vector2, width: number)
	      the bar's card at rest (no dock, no land pose), absolute px (the AbsolutePosition space): the bar's own pure
	      MatchingBar.layout + the card's box in the bar (its template's scale values; the 11-02 numbers if they look
	      wrong); without the bar (Edit previews, specs) the same numbers on the selector's gui
	  Fly.start(card, gui, opts) -> Fly?    opts { Order: number?, Ring: fader template (the card's SearchGlow fader)?,
	                                        Writer }; a copy of `card` as it looks now, at its place on screen
	  fly:Set(u, alpha, ring)               u 0..1 along the path (already eased), alpha 0..1, ring 0..1 (the lime ring)
	  fly:Destroy()
	Owner: Gamemode Selector build, gs-binder, 2026-11-13.
]]

local GuiService = game:GetService("GuiService")

local Kit = require(script.Parent.SelectorKit) :: any

local Fly = {}

-- the Matching Bar's section (board px of its 1920 x 1080 design) and its card's box in it (template 11-02: Pose.Card)
local SEC = { X = 661, Y = 77, W = 582, H = 167 }
local CARD = { X = 0.230163231, Y = 0.548383236, W = 0.308402061, H = 0.701197624 }
local PAD = 22 -- design px around the copy (its lime ring and Selected look reach 16 px past the card)

local function cardBox(bar: Instance?): { [string]: number }
	local card = Kit.find(bar, "Screen.Bar.Pose.Card")
	if card ~= nil and card:IsA("GuiObject") then
		local p, s = card.Position, card.Size
		local live = { X = p.X.Scale, Y = p.Y.Scale, W = s.X.Scale, H = s.Y.Scale }
		if math.abs(live.X - CARD.X) < 0.08 and math.abs(live.Y - CARD.Y) < 0.08 and math.abs(live.W - CARD.W) < 0.08 then
			return live
		end
	end
	return CARD
end

function Fly.target(gui: ScreenGui, controllers: Instance?, setting: number?): (Vector2, number)
	local parent = gui.Parent
	local bar = if parent ~= nil then parent:FindFirstChild("MatchmakingScreen") else nil
	local screen = if bar ~= nil then bar:FindFirstChild("Screen") else nil
	local barModule = if controllers ~= nil then Kit.load(Kit.find(controllers, "MatchmakingController.Banner.MatchingBar")) else nil
	if bar ~= nil and screen ~= nil and screen:IsA("GuiObject") and barModule ~= nil and type(barModule.layout) == "function" then
		local ok, centre, width = pcall(function(): (Vector2, number)
			local size = screen.AbsoluteSize
			local inset = 0
			local okInset, topLeft = pcall(function(): Vector2
				return (GuiService:GetGuiInset())
			end)
			if okInset then
				inset = topLeft.Y
			end
			local device = if type(barModule.device) == "function" then barModule.device(bar, size.Y) else "PC"
			local layout = barModule.layout(size, screen.AbsolutePosition.Y + inset, inset, 0, device, {
				PhoneScale = bar:GetAttribute("PhoneScale"),
				TvScale = bar:GetAttribute("TvScale"),
				TvSafe = bar:GetAttribute("TvSafe"),
				UiScale = setting,
				SelfScale = true,
			})
			if layout == nil then
				error("no layout")
			end
			local box = cardBox(bar)
			local k = layout.Unit * layout.Drawn
			local c = Vector2.new(size.X / 2 + layout.CentreX, layout.CentreY)
				+ Vector2.new((box.X - 0.5) * SEC.W, (box.Y - 0.5) * SEC.H) * k
			return screen.AbsolutePosition + c, box.W * SEC.W * k
		end)
		if ok then
			return centre, width
		end
	end
	-- no bar here: its 1920 x 1080 numbers on the selector's own gui (PC, from the top centre)
	local size = gui.AbsoluteSize
	local k = size.Y / 1080 * (setting or 1)
	local cx = size.X / 2 + (SEC.X + CARD.X * SEC.W - 960) * k
	local cy = (SEC.Y + CARD.Y * SEC.H) * k
	return gui.AbsolutePosition + Vector2.new(cx, cy), CARD.W * SEC.W * k
end

function Fly.start(card: GuiObject, gui: ScreenGui, opts: { [string]: any }): any
	local parent = gui.Parent
	if parent == nil then
		return nil
	end
	local w = card.Size.X.Offset
	local h = card.Size.Y.Offset
	if w <= 0 or h <= 0 then
		w, h = 393, 210
	end
	local abs = card.AbsoluteSize
	local s0 = if abs.X > 0 then abs.X / w else 1
	local c0 = card.AbsolutePosition + abs / 2
	local host = Instance.new("ScreenGui")
	host.Name = "GamemodesFlyIn"
	host.ResetOnSpawn = false
	host.IgnoreGuiInset = gui.IgnoreGuiInset
	host.ScreenInsets = gui.ScreenInsets
	host.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	host.DisplayOrder = opts.Order or 55
	Kit.mark(host)
	local group = Instance.new("CanvasGroup")
	group.Name = "Card"
	group.BackgroundTransparency = 1
	group.BorderSizePixel = 0
	group.AnchorPoint = Vector2.new(0.5, 0.5)
	group.Size = UDim2.fromOffset(w + 2 * PAD, h + 2 * PAD)
	group.Parent = host
	local scale = Instance.new("UIScale")
	scale.Scale = s0
	scale.Parent = group
	local copy = card:Clone()
	-- the copy's own scale is folded into the group's: it starts at the card's drawn size
	for _, d in copy:GetDescendants() do
		if d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy()
		end
	end
	for _, child in copy:GetChildren() do
		if child:IsA("UIScale") then
			child.Scale = 1
		elseif child.Name == "UiFxHitArea" then
			child:Destroy()
		end
	end
	copy.AnchorPoint = Vector2.new(0.5, 0.5)
	copy.Position = UDim2.fromScale(0.5, 0.5)
	copy.Rotation = 0
	if copy:IsA("GuiButton") then
		copy.Active = false
		copy.Selectable = false
		copy.AutoButtonColor = false
	end
	copy.Parent = group
	local ring: any = nil
	if opts.Ring ~= nil and opts.Writer ~= nil then
		local glow = copy:FindFirstChild("SearchGlow")
		if glow ~= nil then
			ring = opts.Ring:Like(card, copy)
		end
	end
	local origin = gui.AbsolutePosition
	local c1, width = Fly.target(gui, opts.Controllers, opts.Setting)
	local s1 = width / w
	host.Parent = parent
	local self: any = { Host = host, Group = group, Copy = copy, C0 = c0, C1 = c1, S0 = s0, S1 = s1 }
	function self.Set(_: any, u: number, alpha: number, ringAlpha: number)
		local c = c0:Lerp(c1, u)
		group.Position = UDim2.fromOffset(c.X - origin.X, c.Y - origin.Y)
		scale.Scale = s0 + (s1 - s0) * u
		group.GroupTransparency = 1 - math.clamp(alpha, 0, 1)
		if ring ~= nil then
			ring:Apply(ringAlpha)
		end
	end
	function self.Destroy(_: any)
		host:Destroy()
	end
	self:Set(0, 1, 1)
	return self
end

return table.freeze(Fly)
