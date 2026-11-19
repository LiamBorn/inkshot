------------------------------------------------------------------------------------------------
-- Plain stand-ins for the ink and the effects (used only while InventoryInk / InventoryFx are missing)
------------------------------------------------------------------------------------------------

local LocalInk = {}
LocalInk.__index = LocalInk
function LocalInk.new(): any
	return setmetatable({ t = 0, items = {} }, LocalInk)
end
function LocalInk.Press(self: any, button: GuiObject, color: Color3?, opts: any?)
	local splat = button:FindFirstChild("Splat")
	if splat == nil or not splat:IsA("ImageLabel") then
		return
	end
	local held = type(opts) == "table" and opts.Held == true
	local rec = self.items[splat] or { Base = splat.ImageTransparency, Color = splat.ImageColor3 }
	rec.At, rec.Held, rec.Dry = self.t, held, nil
	self.items[splat] = rec
	if color ~= nil then
		splat.ImageColor3 = color
	end
	splat.Visible = true
	splat.ImageTransparency = rec.Base
end
function LocalInk.Release(self: any, button: GuiObject, opts: any?)
	local splat = button:FindFirstChild("Splat")
	local rec = if splat ~= nil then self.items[splat] else nil
	if rec == nil then
		return
	end
	if type(opts) == "table" and opts.Now then
		self:_finish(splat, rec)
	else
		rec.Held, rec.Dry = false, self.t
	end
end
function LocalInk._finish(self: any, splat: any, rec: any)
	splat.Visible = false
	splat.ImageTransparency = rec.Base
	splat.ImageColor3 = rec.Color
	self.items[splat] = nil
end
function LocalInk.Stamp(self: any, splat: GuiObject, opts: any?)
	local delay = if type(opts) == "table" and type(opts.Delay) == "number" then opts.Delay else 0
	if delay <= 0 then
		splat.Visible = true
	else
		self.items[splat] = { Show = self.t + delay, Stamp = true }
	end
end
function LocalInk.Dry(self: any, splat: GuiObject, _opts: any?)
	if splat:IsA("ImageLabel") then
		self.items[splat] = { Base = splat.ImageTransparency, Color = splat.ImageColor3, Dry = self.t, Hide = true }
	end
end
function LocalInk.OpenFlash(_self: any) end
function LocalInk.Dot(_self: any) end
function LocalInk.Close(self: any)
	self:Clear()
end
function LocalInk.Clear(self: any)
	for splat, rec in self.items do
		if not rec.Stamp then
			self:_finish(splat, rec)
		end
	end
	table.clear(self.items)
end
function LocalInk.Step(self: any, dt: number)
	self.t += dt
	for splat, rec in self.items do
		if rec.Stamp then
			if self.t >= rec.Show then
				splat.Visible = true
				self.items[splat] = nil
			end
		elseif rec.Dry ~= nil then
			local u = (self.t - rec.Dry) / T.Press.Dry.Time
			if u >= 1 then
				if rec.Hide then
					splat.Visible = false
					splat.ImageTransparency = rec.Base
					self.items[splat] = nil
				else
					self:_finish(splat, rec)
				end
			else
				splat.ImageTransparency = 1 - (1 - rec.Base) * (1 - ease("Quad", "In", u))
			end
		elseif not rec.Held and self.t - rec.At >= T.Press.Hold then
			rec.Dry = self.t
		end
	end
end
function LocalInk.Count(self: any): number
	local n = 0
	for _ in self.items do
		n += 1
	end
	return n
end
function LocalInk.Destroy(self: any)
	self:Clear()
end

local LocalFx = {}
LocalFx.__index = LocalFx
function LocalFx.new(): any
	return setmetatable({ t = 0, counts = {}, spins = {}, gains = {} }, LocalFx)
end
function LocalFx.Roll(_self: any, holder: Instance, _from: string, to: string)
	local label = if holder:IsA("TextLabel") then holder else holder:FindFirstChild("Label")
	setText(label, to)
end
function LocalFx.CountUp(self: any, label: TextLabel, from: number, to: number, _opts: any?)
	self.counts[label] = { From = from, To = to, At = self.t }
end
function LocalFx.Gain(self: any, label: TextLabel, text: string)
	label.Text = text
	label.Visible = true
	self.gains[label] = self.t
end
function LocalFx.Deny(_self: any) end
function LocalFx.Soon(_self: any) end
function LocalFx.Bump(_self: any) end
function LocalFx.Spin(self: any, spinner: GuiObject, on: boolean)
	spinner.Visible = on
	local label = if spinner.Parent ~= nil then spinner.Parent:FindFirstChild("Label") else nil
	if label ~= nil and label:IsA("TextLabel") then
		label.Visible = not on
	end
	self.spins[spinner] = if on then true else nil
end
function LocalFx.Step(self: any, dt: number)
	self.t += dt
	for label, c in self.counts do
		local sp = T.Coins.CountUp
		local u = (self.t - c.At) / sp.Time
		local v = lerp(c.From, c.To, ease(sp.Style, sp.Dir, u))
		label.Text = commas(v)
		if u >= 1 then
			self.counts[label] = nil
		end
	end
	for spinner in self.spins do
		spinner.Rotation = (spinner.Rotation + T.OpenN.SpinRate * dt) % 360
	end
	for label, at in self.gains do
		if self.t - at >= T.Coins.Gain.Time then
			label.Visible = false
			self.gains[label] = nil
		end
	end
end
function LocalFx.Clear(self: any)
	for label, c in self.counts do
		label.Text = commas(c.To)
	end
	table.clear(self.counts)
	for spinner in self.spins do
		self:Spin(spinner, false)
	end
	for label in self.gains do
		label.Visible = false
	end
	table.clear(self.gains)
end
function LocalFx.Count(self: any): number
	local n = 0
	for _ in self.counts do
		n += 1
	end
	for _ in self.spins do
		n += 1
	end
	return n
end
function LocalFx.Destroy(self: any)
	self:Clear()
end
