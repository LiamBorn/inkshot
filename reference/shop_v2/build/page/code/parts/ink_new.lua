-- E6 (+ I6): gems fly from `fromGui` to `toGui`; onEach(i, count) as each lands (the counter adds its share)
function Ink.Gems(self: Ink, fromGui: GuiObject, toGui: GuiObject, count: number?, onEach: ((number, number) -> ())?)
	if self._destroyed then
		return
	end
	self:_note("Gems")
	self:_flight(fromGui, toGui, count, onEach, self:_spec("Buy", "Gems") or FALLBACK.Gems, "Gem", false, self:_color("Blue"), "Gems")
end

-- E15 (11-11): coins fly from a coin pack to the coin counter (E6 with Templates.Coin); a gold dot with the last
function Ink.Coins(self: Ink, fromGui: GuiObject, toGui: GuiObject, count: number?, onEach: ((number, number) -> ())?)
	if self._destroyed then
		return
	end
	self:_note("Coins")
	self:_flight(fromGui, toGui, count, onEach, self:_spec("Buy", "Coins") or FALLBACK.Coins, "Coin", false, self:_color("Gold"), "Coins")
end

-- E16 (11-11): gems leave the gem counter for the item, shrinking to 60 % (no dot: the item's landing is Land, I17)
function Ink.Spend(self: Ink, fromGui: GuiObject, toGui: GuiObject, count: number?, onEach: ((number, number) -> ())?)
	if self._destroyed then
		return
	end
	self:_note("Spend")
	self:_flight(fromGui, toGui, count, onEach, self:_spec("GemSpend", "Fly") or FALLBACK.Spend, "Gem", true, nil, "Spend")
end

-- one flight of `count` pictures (Templates.<template>) on quadratic curves through the fly layer: E6 / E15 leave from
-- 35 % down `fromGui` and swell x Peak mid-flight over a high arc; E16 (`spend`) leaves from its middle, arcs Lift px
-- over the higher end and shrinks to EndScale
function Ink._flight(self: Ink, fromGui: GuiObject, toGui: GuiObject, count: number?, onEach: ((number, number) -> ())?, spec: any, template: string, spend: boolean, dot: Color3?, name: string)
	local n = math.max(0, math.floor(if count ~= nil then count else num(spec.Count, 5)))
	if n <= 0 then
		return
	end
	local fromOk, toOk = isGui(fromGui, name), isGui(toGui, name)
	local flight: Flight = { OnEach = onEach, Target = if toOk then toGui else nil, Count = n, Landed = 0, Dot = dot }
	local style, dir = easing(spec, "Cubic", "InOut")
	local time = math.max(num(spec.Time, 0.52), 1e-3)
	local stagger = num(spec.Stagger, 0.04)
	local peak = if spend then 1 else num(spec.Peak, 1.35)
	local endScale = if spend then num(spec.EndScale, 0.6) else 1
	local fly = self._fly
	local origin, area = fly.AbsolutePosition, fly.AbsoluteSize
	local fromCentre, fromSize = Vector2.zero, Vector2.zero
	local toCentre, toSize = Vector2.zero, Vector2.zero
	if fromOk and toOk then
		fromCentre, fromSize = restBox(fromGui)
		toCentre, toSize = restBox(toGui)
	end
	local drawn = area.X > 0 and area.Y > 0 and fromSize.X > 0 and fromSize.Y > 0 and toSize.X > 0 and toSize.Y > 0
	local pixel = self:_pixelNow()
	local a = if spend then fromCentre else Vector2.new(fromCentre.X, fromCentre.Y - fromSize.Y / 2 + fromSize.Y * GEM_FROM_Y)
	local lift = num(spec.Lift, if spend then 90 else 120)
	local spread = num(spec.Spread, if spend then 26 else 30)
	local sizeFraction = if drawn then num(spec.Size, if spend then 30 else 34) * pixel / area.Y else 0
	local safe = Vector2.new(math.max(area.X, 1), math.max(area.Y, 1))
	for k = 0, n - 1 do
		local image: GuiObject? = if drawn then self:_takeFly(template, toGui) else nil
		local ox = (k - (n - 1) / 2) * spread * pixel
		local b = if spend then toCentre + Vector2.new(ox * SPEND_TO_X, 0) else toCentre
		local up = if spend then lift * pixel else (GEM_LIFT_BASE + GEM_LIFT_ALT * (k % 2) + lift) * pixel
		local via = Vector2.new((a.X + b.X) / 2 + ox, math.min(a.Y, b.Y) - up)
		table.insert(self._gems, {
			Image = image,
			Flight = flight,
			Index = k + 1,
			Start = self._t + k * stagger,
			Time = time,
			Peak = peak,
			Style = style,
			Dir = dir,
			From = (a - origin) / safe,
			Via = (via - origin) / safe,
			To = (b - origin) / safe,
			Size = sizeFraction,
			EndScale = endScale,
			Template = template,
		})
	end
end

-- a pooled flight picture: a clone of Templates.<template> (Gem, Coin), else the counter's own icon
function Ink._takeFly(self: Ink, template: string, toGui: GuiObject): GuiObject?
	local pool = self._flyPools[template]
	if pool == nil then
		pool = {}
		self._flyPools[template] = pool
	end
	local pooled = table.remove(pool :: { GuiObject })
	if pooled ~= nil then
		return pooled
	end
	local templates = self._root:FindFirstChild("Templates")
	local source = if templates ~= nil then templates:FindFirstChild(template) else nil
	local made: GuiObject
	if source ~= nil and source:IsA("GuiObject") then
		made = source:Clone()
		for _, item in made:GetDescendants() do
			if item:IsA("UIAspectRatioConstraint") or item:IsA("UISizeConstraint") then
				item:Destroy() -- the flight sets the size
			end
		end
	elseif toGui:IsA("ImageLabel") then
		-- no template: the counter's own icon is the picture
		local image = Instance.new("ImageLabel")
		image.BackgroundTransparency = 1
		image.Image = toGui.Image
		image.ImageColor3 = toGui.ImageColor3
		image.ScaleType = Enum.ScaleType.Fit
		image.Rotation = toGui.Rotation -- the icon's own tilt
		made = image
	else
		return nil
	end
	made.Name = if template == "Coin" then ShopInk.CoinName else ShopInk.GemName
	made.Archivable = false
	made.AnchorPoint = Vector2.new(0.5, 0.5) -- it keeps its own Rotation (the template's gem is tilted like the icon)
	made.ZIndex = 3 -- over the droplets
	made.Visible = false
	made:SetAttribute("FlyKind", template)
	if made:IsA("GuiButton") then
		made.Active = false
	end
	made.Parent = self._fly
	return made
end

-- (the 11-05 name, kept for anyone calling it) a gem picture from Templates.Gem
function Ink._takeGem(self: Ink, toGui: GuiObject): GuiObject?
	return self:_takeFly("Gem", toGui)
end

function Ink._recycleGem(self: Ink, image: GuiObject)
	image.Visible = false
	local kind = image:GetAttribute("FlyKind")
	local name = if type(kind) == "string" then kind else "Gem"
	local pool = self._flyPools[name]
	if pool == nil then
		pool = {}
		self._flyPools[name] = pool
	end
	table.insert(pool :: { GuiObject }, image)
end

