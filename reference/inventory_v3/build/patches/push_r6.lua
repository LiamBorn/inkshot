local SES = game:GetService("ScriptEditorService")
local function ck(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function apply(m, hunks, baseLen, baseCk, wantLen, wantCk)
	local src = m.Source
	if not (#src == baseLen and ck(src) == baseCk) then return m.Name .. ": base " .. #src .. " " .. ck(src) end
	for i, h in hunks do
		local a, e = string.find(src, h[1], 1, true)
		if a == nil then return m.Name .. ": hunk " .. i .. " not found" end
		if string.find(src, h[1], e + 1, true) ~= nil then return m.Name .. ": hunk " .. i .. " not unique" end
		src = string.sub(src, 1, a - 1) .. h[2] .. string.sub(src, e + 1)
	end
	if not (#src == wantLen and ck(src) == wantCk) then return m.Name .. ": result " .. #src .. " " .. ck(src) end
	local fn, err = loadstring(src)
	if fn == nil then return m.Name .. ": compile " .. tostring(err) end
	SES:UpdateSourceAsync(m, function() return src end)
	return m.Name .. ": pushed " .. #m.Source .. " " .. ck(m.Source)
end
local out = {}
table.insert(out, apply(game.StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController.InventoryScreenTabs, {
{ [==[	  binder:Throw(id) -> 0   :PunchCount(idOrKey)   :Refit()   :SetDevice(device?)   :SetViewport(size?)
]==], [==[	  binder:Throw(id) -> 0   :PunchCount(idOrKey)   :Refit()   :SetDevice(device?)   :SetViewport(size?)
	  (r6, 2026-11-18 phone + console playtest) the board fits the ScreenGui's AbsoluteSize, its DeviceSafeInsets safe
	  area (InventoryScreenTabs.screenSize); small buttons get 44 pt touch Hits; the pad's focus follows the grid.
]==] },
{ [==[InventoryScreenTabs.Camera = table.freeze({ Fov = 30, Height = 2.95, Distance = 12.6, Margin = 1.15, MaxDistance = 20, Ease = 8, Reach = 9 })
]==], [==[InventoryScreenTabs.Camera = table.freeze({ Fov = 30, Height = 2.95, Distance = 12.6, Margin = 1.15, MaxDistance = 20, Ease = 8, Reach = 9 })
InventoryScreenTabs.TouchPt = 44 -- (2026-11-18) the smallest touch target on a phone / tablet, in screen pt
]==] },
{ [==[	self:_buildRefs()
	self:_wireAll()
]==], [==[	self:_buildRefs()
	self:_makeHits()
	self:_wireAll()
]==] },
{ [==[			elseif command == "Tab" then
				self:SetTab(argument)
				return true
]==], [==[			elseif command == "Tab" then
				self:SetTab(argument)
				return true
			elseif command == "Device" then -- (2026-11-18) phone / console playtests in Studio
				self:SetDevice(argument)
				return self:Inspect().Mode
			elseif command == "Viewport" then
				self:SetViewport(argument)
				return self:Inspect().Mode
]==] },
{ [==[function Binder._wireAll(self: any)
]==], [==[-- (2026-11-18 phone playtest) touch hit frames: the tabs have theirs in the template; the small buttons (the X,
-- CONTENTS, INSPECT, the x N chips, the wallet's "+": 13-40 pt on a phone) get one here, before _wireAll (_wire
-- connects a button's Hit). _layout shows them on touch layouts and sizes them to at least TouchPt on screen.
function Binder._makeHits(self: any)
	local R = self.R
	self.hits = {}
	for _, tb in R.tabs do
		local hit = tb:FindFirstChild("Hit")
		if hit ~= nil and hit:IsA("GuiObject") then
			table.insert(self.hits, { btn = tb, hit = hit, w = hit.Size.X.Offset, h = hit.Size.Y.Offset })
		end
	end
	local small = {}
	local function add(b: Instance?)
		if b ~= nil and b:IsA("GuiButton") then
			table.insert(small, b)
		end
	end
	add(R.close)
	add(R.contents)
	add(R.inspect)
	for k = 1, 3 do
		add(R.chips[k])
	end
	for _, w in { R.coins, R.gems } do
		add(w:FindFirstChild("PlusBtn"))
	end
	for _, btn in small do
		if btn:FindFirstChild("Hit") == nil then
			local hit = Instance.new("TextButton")
			hit.Name = "Hit"
			hit.Text = ""
			hit.BackgroundTransparency = 1
			hit.BorderSizePixel = 0
			hit.AutoButtonColor = false
			hit.Selectable = false
			hit.AnchorPoint = Vector2.new(0.5, 0.5)
			hit.Position = UDim2.fromScale(0.5, 0.5)
			hit.Size = btn.Size
			hit.ZIndex = 10
			hit.Visible = false
			mark(hit)
			hit.Parent = btn
			table.insert(self.hits, { btn = btn, hit = hit, w = btn.Size.X.Offset, h = btn.Size.Y.Offset })
		end
	end
end

-- screen pt per local px of a board part: every UIScale from it up to the board (the board's Fit included)
function Binder._screenK(self: any, obj: Instance): number
	local k = 1
	local x: Instance? = obj
	local stop = self.board.Parent
	while x ~= nil and x ~= stop do
		for _, c in x:GetChildren() do
			if c:IsA("UIScale") then
				k *= c.Scale
			end
		end
		x = x.Parent
	end
	return k
end

function Binder._wireAll(self: any)
]==] },
{ [==[	self.device = self.forcedDevice or device
	local cam = workspace.CurrentCamera
	self.viewport = self.forcedViewport or (if cam ~= nil then cam.ViewportSize else Vector2.new(1920, 1080))
end
]==], [==[	self.device = self.forcedDevice or device
	self.viewport = self.forcedViewport or InventoryScreenTabs.screenSize(self.gui, workspace.CurrentCamera)
end

-- (2026-11-18 phone playtest) the board fits the ScreenGui's own area: with ScreenInsets DeviceSafeInsets that is the
-- device safe area, so a phone's notch and home bar stay outside it. The camera's ViewportSize is the whole screen: an
-- iPhone's 844 x 390 board lost 47 pt a side to the safe-area clip. The camera only until the gui has a size.
function InventoryScreenTabs.screenSize(gui: any, cam: any): Vector2
	local s = if gui ~= nil then gui.AbsoluteSize else nil
	if typeof(s) == "Vector2" and s.X > 1 and s.Y > 1 then
		return s
	end
	return if cam ~= nil then cam.ViewportSize else Vector2.new(1920, 1080)
end
]==] },
{ [==[			if g.place ~= nil then
				g.place.Scale = xf.S
			end
		end
	end
	local R = self.R
]==], [==[			if g.place ~= nil then
				g.place.Scale = xf.S
			end
		end
	end
	-- (2026-11-18 phone playtest) the Info group is also a motion node (it slides in): its base follows the layout, or
	-- every frame put it back at the PC spot and phones lost the item name, description and CONTENTS (off screen)
	if self.N ~= nil and self.N.info ~= nil and self.groups.Info ~= nil then
		self.N.info.base = self.groups.Info.frame.Position
	end
	local R = self.R
]==] },
{ [==[	-- 44 pt touch hit frames on the tabs (tablet / phone)
	for _, tb in R.tabs do
		local hit = tb:FindFirstChild("Hit")
		if hit ~= nil then
			hit.Visible = geo.Touch
		end
	end
]==], [==[	-- touch hit frames (tablet / phone): the tabs' (template) and the small buttons' (_makeHits), each at least TouchPt
	-- on screen (2026-11-18 phone playtest: the safe-area board made the tabs' own 40 pt)
	for _, h in self.hits or {} do
		h.hit.Visible = geo.Touch
		if geo.Touch then
			local need = InventoryScreenTabs.TouchPt / math.max(self:_screenK(h.btn), 1e-3)
			h.hit.Size = UDim2.fromOffset(math.max(h.w, need), math.max(h.h, need))
		end
	end
]==] },
{ [==[		local sel = self:_recOf(self.selKey)
		if sel ~= nil then
			sel.e:set(0.7)
			sel.e:to(1, T.Select.Grow, 0.06)
		end
	end)
end
]==], [==[		local sel = self:_recOf(self.selKey)
		if sel ~= nil then
			sel.e:set(0.7)
			sel.e:to(1, T.Select.Grow, 0.06)
		end
		-- (2026-11-18 console playtest) LB / RB: the pad's focus moves to the new tab's selected card (it stayed on a
		-- removed card of the old tab: no ring, A did nothing)
		self:_padFocus()
	end)
end
]==] },
{ [==[		table.insert(self.connections, cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			self:Refit()
		end))
	end
end
]==], [==[		table.insert(self.connections, cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			self:Refit()
		end))
	end
	-- (2026-11-18) the board fits the gui's safe area (screenSize): refit when it changes
	table.insert(self.connections, self.gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:Refit()
	end))
end
]==] },
{ [==[function Binder._ringStep(self: any)
	local ring = self.R.ring
	local r = self.N.ring
	if ring == nil then
		return
	end
	local obj = GuiService.SelectedObject
	local on = self.shown and self.device == "Gamepad" and obj ~= nil and obj:IsDescendantOf(self.root)
	if on then
]==], [==[-- the pad's focus: the selected card (else the open tab). PlayEntrance, a tab switch, a lost focus (2026-11-18)
function Binder._padFocus(self: any)
	if not self.shown or self.device ~= "Gamepad" then
		return
	end
	local rec = self:_recOf(self.selKey)
	local target = if rec ~= nil and rec.inst.Parent ~= nil then rec.inst else self.R.tabs[self.tab]
	if target == nil then
		return
	end
	self.padFocus = target
	self.ownFocus = target
	pcall(function()
		GuiService.SelectedObject = target
	end)
end

-- what the ring frames for a focused object: a card's visible look (selected: SelLook, else RestLook), else the object
function Binder._ringTarget(self: any, obj: GuiObject): GuiObject
	for _, rec in self.cards do
		if rec.inst == obj then
			if rec.e.v >= 0.5 and rec.selFrame ~= nil then
				return rec.selFrame
			end
			return rec.rest or obj
		end
	end
	return obj
end

function Binder._ringStep(self: any)
	local ring = self.R.ring
	local r = self.N.ring
	if ring == nil then
		return
	end
	local obj = GuiService.SelectedObject
	-- (2026-11-18 console playtest) a rebuilt grid (a tab switch, a crate used up) destroys the focused card: the pad
	-- kept a removed card (no ring, A did nothing), so focus the selected card again
	local own = self.ownFocus
	if self.shown and self.device == "Gamepad" and own ~= nil and own.Parent == nil and (obj == nil or obj == own) then
		self:_padFocus()
		obj = GuiService.SelectedObject
	end
	local on = self.shown and self.device == "Gamepad" and obj ~= nil and obj:IsDescendantOf(self.root)
	if on then
		self.ownFocus = obj
]==] },
{ [==[		local p = (obj.AbsolutePosition - bAbs) / fit
		local s = obj.AbsoluteSize / fit
]==], [==[		-- (2026-11-18 console playtest) frame the card you see: the selected look is 1.27x and moved up-left (SEL_K,
		-- SEL_DX / DY), so a ring around the button's own box cut through the enlarged card
		local look = self:_ringTarget(obj)
		local p = (look.AbsolutePosition - bAbs) / fit
		local s = look.AbsoluteSize / fit
]==] },
{ [==[	-- the pad's first focus: the selected card
	if self.device == "Gamepad" then
		local rec = self:_recOf(self.selKey)
		if rec ~= nil then
			pcall(function()
				GuiService.SelectedObject = rec.inst
			end)
		end
	end
]==], [==[	-- the pad's first focus: the selected card
	self:_padFocus()
]==] },
{ [==[	self:_dropCards()
	for f, vis in self.hidden do
]==], [==[	self:_dropCards()
	for _, h in self.hits or {} do
		if h.hit:GetAttribute(RUNTIME) == true then
			h.hit:Destroy()
		end
	end
	self.hits = {}
	for f, vis in self.hidden do
]==] },
{ [==[		Mode = if self.geo then self.geo.Mode else nil,
		Device = self.device,
]==], [==[		Mode = if self.geo then self.geo.Mode else nil,
		Device = self.device,
		Viewport = self.viewport,
		PadFocus = if self.padFocus ~= nil then self.padFocus.Name else nil,
]==] }
}, 86991, 1497707451, 92706, 4279581546))
table.insert(out, apply(game.ServerStorage.Tests.Inventory["InventoryTabs.spec"], {
{ [==[	    the X closes; every device; a clean Destroy.
]==], [==[	    the X closes; every device; a clean Destroy.
	  * (2026-11-18 phone + console playtest, r6) the board fits the gui's safe area; a phone keeps the item info where its
	    layout puts it; every touch target is at least 44 pt; the pad's focus follows LB / RB; the ring frames the card
	    you see.
]==] },
{ [==[		it("the X closes (Back); every device lays out; Destroy cleans up", function()
]==], [==[		it("the board fits the gui's safe area, not the whole screen (2026-11-18 phone playtest)", function()
			local Binder = require(BinderModule :: ModuleScript) :: any
			local safe = Binder.screenSize({ AbsoluteSize = Vector2.new(750, 369) }, { ViewportSize = Vector2.new(844, 390) })
			want("an iPhone's safe area, not its 844 x 390 screen", safe, Vector2.new(750, 369))
			local early = Binder.screenSize({ AbsoluteSize = Vector2.zero }, { ViewportSize = Vector2.new(844, 390) })
			want("the camera until the gui has a size", early, Vector2.new(844, 390))
			local phone = Layout.of("Phone", safe)
			want("the phone board fits the safe width", phone.Canvas.X * phone.Fit <= 750 + 1e-6, true)
			want("the phone board fits the safe height", phone.Canvas.Y * phone.Fit <= 369 + 1e-6, true)
		end)
		it("a phone keeps the item info where its layout puts it (2026-11-18 phone playtest)", function()
			local r = rig()
			open(r)
			local b = r.Binder
			local vp = Vector2.new(750, 369)
			b:SetViewport(vp)
			b:SetDevice("Touch")
			steps(r, 0.5)
			local spot = Layout.of("Phone", vp).Groups.Info
			local pos = b.groups.Info.frame.Position
			want("Info x on a phone", pos.X.Offset, spot.X, 0.5)
			want("Info y on a phone", pos.Y.Offset, spot.Y, 0.5)
			b:SetViewport(Vector2.new(1920, 1080))
			b:SetDevice("Mouse")
			steps(r, 0.5)
			local pc = b.groups.Info.frame.Position
			want("Info back at the PC spot x", pc.X.Offset, 960, 0.5)
			want("Info back at the PC spot y", pc.Y.Offset, 540, 0.5)
			done(r)
		end)
		it("every touch target is at least 44 pt on a phone; hidden with a mouse (2026-11-18 phone playtest)", function()
			local r = rig()
			open(r)
			local b = r.Binder
			b:SetViewport(Vector2.new(750, 369))
			b:SetDevice("Touch")
			local small = {}
			local count = 0
			for _, h in b.hits do
				count += 1
				local k = b:_screenK(h.btn)
				local w, hh = h.hit.Size.X.Offset * k, h.hit.Size.Y.Offset * k
				want(h.btn.Name .. " hit shown", h.hit.Visible, true)
				if w < 44 - 1e-3 or hh < 44 - 1e-3 then
					table.insert(small, string.format("%s %.1fx%.1f", h.btn:GetFullName(), w, hh))
				end
			end
			want("hits (5 tabs + X, CONTENTS, INSPECT, 3 chips, 2 plus)", count, 13)
			want("under 44 pt", table.concat(small, "; "), "")
			b:SetViewport(Vector2.new(1920, 1080))
			b:SetDevice("Mouse")
			for _, h in b.hits do
				want(h.btn.Name .. " hit hidden with a mouse", h.hit.Visible, false)
			end
			done(r)
		end)
		it("the pad's focus follows LB / RB to the new tab's card (2026-11-18 console playtest)", function()
			local r = rig()
			local b = r.Binder
			b:SetDevice("Gamepad")
			open(r)
			want("first focus: the selected card", b:Inspect().PadFocus, "Card_Crate:CosmicVault")
			b:CycleTab(1)
			steps(r, 1)
			want("CRATES", b:Inspect().Tab, "Crates")
			want("focus on CRATES' selected card", b:Inspect().PadFocus, "Card_" .. tostring(b:Inspect().Selected))
			b:SetTab("Effects")
			steps(r, 1)
			want("focus on EFFECTS' card", b:Inspect().PadFocus, "Card_" .. tostring(b:Inspect().Selected))
			local rec = b:_recOf(b:Inspect().Selected)
			want("the focus is a live card", rec ~= nil and rec.inst.Parent ~= nil and b.padFocus == rec.inst, true)
			done(r)
		end)
		it("the focus ring frames the card you see (2026-11-18 console playtest)", function()
			local r = rig()
			open(r)
			local b = r.Binder
			local sel = b:_recOf(b:Inspect().Selected)
			want("the selected card: its SelLook", sel ~= nil and b:_ringTarget(sel.inst) == sel.selFrame, true)
			local other = nil
			for _, rec in b.cards do
				if not rec.empty and rec ~= sel then
					other = rec
					break
				end
			end
			want("another card: its RestLook", other ~= nil and b:_ringTarget(other.inst) == other.rest, true)
			want("a tab: itself", b:_ringTarget(b.R.tabs[2]), b.R.tabs[2])
			done(r)
		end)
		it("the X closes (Back); every device lays out; Destroy cleans up", function()
]==] }
}, 17074, 303353508, 21152, 1639922300))
return table.concat(out, "\n")
