-- I15 (11-11): a gift square is pressed: a purple burst from its middle (a small square button), 7 droplets
function Ink.Gift(self: Ink, button: GuiObject)
	if not self:_inkOn() or not isGui(button, "Gift") then
		return
	end
	self:_note("Gift")
	local spec = self:_spec("Gift", "Press") or FALLBACK.GiftPress
	self:_burst(button, self:_color("Gift"), num(spec.Drops, 7), num(spec.Size, 1.7), false)
end

-- I16 (11-11): a gift was sent: a bigger purple burst and a yellow dot on the gift square
function Ink.GiftSent(self: Ink, button: GuiObject)
	if not self:_inkOn() or not isGui(button, "GiftSent") then
		return
	end
	self:_note("GiftSent")
	local burst = self:_spec("Gift", "SentBurst") or FALLBACK.GiftSentBurst
	local dot = self:_spec("Gift", "SentDot") or FALLBACK.GiftSentDot
	self:_burst(button, self:_color("Gift"), num(burst.Drops, 10), num(burst.Size, 2.0), false)
	self:_dot(button, self:_color("InkYellow"), num(dot.Drops, 4), num(dot.Size, 1.2), false)
end

-- I17 (11-11): the spent gems land in the item: a blue dot, 4 droplets
function Ink.Land(self: Ink, item: GuiObject)
	if not self:_inkOn() or not isGui(item, "Land") then
		return
	end
	self:_note("Land")
	local spec = self:_spec("GemSpend", "Dot") or FALLBACK.Land
	self:_dot(item, self:_color("Blue"), num(spec.Drops, 4), num(spec.Size, 1.0), false)
end

-- I18 (11-11): not enough gems: a grey flick of 3 droplets from the price's left end (the binder shakes it itself)
function Ink.Flick(self: Ink, button: GuiObject)
	if not self:_inkOn() or not isGui(button, "Flick") then
		return
	end
	local centre, extent = restBox(button)
	if extent.X <= 0 or extent.Y <= 0 then
		self:_note("Flick")
		return
	end
	self:_note("Flick")
	local left = self:_leftSide()
	local at = centre
	local r = math.max(extent.X, extent.Y) / 2
	if left then
		local inset = num(dig(self:_spec("Press", "Splat"), "Inset"), FALLBACK.PressSplat.Inset)
		at = Vector2.new(centre.X - extent.X / 2 + inset * extent.Y, centre.Y)
		r = extent.Y / 2
	end
	local reach = math.min(r, FLICK_REACH * self:_pixelNow()) * 0.9
	local drops = num(dig(self:_spec("Deny", "Flick"), "Drops"), FALLBACK.FlickDrops)
	self:_spray(at, reach, drops, self:_color("Deny"), { Size = FLICK_SIZE, Spread = FLICK_SPREAD })
	self._last = { Kind = "Flick", Target = button:GetFullName(), X = at.X, Y = at.Y, Side = reach, Left = left, Drops = drops }
end

