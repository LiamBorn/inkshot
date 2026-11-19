		end
		local sq = squareNamed(name)
		if sq ~= nil then
			lightSquare(sq, on)
		end
	end
	local function focusAllowed(): boolean
		return self.Phase == "Open" or (self.Phase == "Opening" and self.FocusReady == true)
	end
	local function relight()
		local want = self.HoverName
		if want == nil and focusAllowed() then
			want = self.FocusName
		end
		if self.Phase ~= "Open" and self.Phase ~= "Opening" then
			want = nil
		elseif self.Phase == "Opening" and not self.Revealed then
			want = nil
		end
		if want == self.Lit then
			return
		end
		light(self.Lit, false)
		self.Lit = want
		light(want, true)
		if want ~= nil and cards[want] ~= nil then
			self.LastCard = want
			relink()
		end
	end
	hoverSet = function(name: string?, on: boolean)
		if on then
			-- touch: no hover (a tap presses on touch-down)
			local fit = self.Fit
			if (fit ~= nil and fit.Touch) or UserInputService:GetLastInputType() == Enum.UserInputType.Touch then
				return
			end
			self.HoverName = name
		elseif self.HoverName == name then
			self.HoverName = nil
		end
		relight()
	end
	local function selectable(name: string?): GuiObject?
		if name == nil then
			return nil
		end
		local c = cards[name]
		if c ~= nil then
			return c.Inst
		end
		local sq = squareNamed(name)
		return if sq ~= nil then sq.Hit else nil
	end
	local function setFocus(name: string?, select: boolean)
		self.FocusName = name
		if select and running then
			local target = selectable(name)
			if target ~= nil and GuiService.SelectedObject ~= target then
				pcall(function()
					GuiService.SelectedObject = target
				end)
			end
		end
		relight()
	end
	if running then
		table.insert(conns, GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
			local obj = GuiService.SelectedObject
			if obj == nil or not obj:IsDescendantOf(gui) then
				if self.FocusName ~= nil then
					setFocus(nil, false)
				end
				return
			end
			for _, c in cardList do
				if c.Inst == obj then
					setFocus(c.Name, false)
					return
				end
			end
			local sq = squareOf(obj)
			if sq ~= nil then
				setFocus(sq.Name, false)
			end
		end))
	end

	-- ============================================================ ink (E6: a click splat at the LEFT end, the card's colour)
	local inks: { any } = {}
	local function splat(parent: GuiObject?, at: Vector2, size: number, color: Color3, which: number, z: number)
		if parent == nil or switch("ClickSplat") == false then
			return
		end
		local img = Instance.new("ImageLabel")
		img.Name = "ClickSplat"
		img.BackgroundTransparency = 1
		img.Image = SPLATS[((which - 1) % #SPLATS) + 1]
		img.ImageColor3 = color
		img.ImageTransparency = 1
		img.AnchorPoint = Vector2.new(0.5, 0.5)
		-- (UDim offsets are whole px: rounded, not truncated)
		img.Position = UDim2.fromOffset(math.floor(at.X + 0.5), math.floor(at.Y + 0.5))
		local px0 = math.floor(size + 0.5)
		img.Size = UDim2.fromOffset(px0, px0)
		img.ZIndex = z
		Kit.mark(img)
		local sc = Instance.new("UIScale")
		sc.Scale = T.Ink.Land.From
		sc.Parent = img
		img.Parent = parent
		local ink = { Inst = img, Scale = sc, A = clock:val(0), S = clock:val(T.Ink.Land.From) }
		ink.A:to(1, T.Ink.FadeIn)
		ink.S:to(1, T.Ink.Land)
		local dryAt = T.Ink.Land.T + T.Ink.Hold
		ink.A:to(0, T.Ink.Dry, dryAt)
		ink.S:to(T.Ink.Dry.To, T.Ink.Dry, dryAt)
		table.insert(inks, ink)
		clock:after(dryAt + T.Ink.Dry.T + 0.02, function()
			local i = table.find(inks, ink)
			if i ~= nil then
				table.remove(inks, i)
			end
			img:Destroy()
		end)
	end
	local function clearInks()
		for _, ink in inks do
			ink.Inst:Destroy()
		end
		table.clear(inks)
	end

	-- ============================================================ presses (M3, M4, M5, M11)
	local function interactive(): boolean
		return self.Phase == "Open" or (self.Phase == "Opening" and self.Revealed)
	end
	local function bubble(target: GuiObject, text: string, shake: boolean)
		log(self.Bubbles, text)
		local soon: any = nil
		if type(E.Soon) == "function" then
			local ok, m = pcall(E.Soon)
			soon = if ok then m else nil
		else
			soon = Kit.load(if UiFolder ~= nil then UiFolder:FindFirstChild("SoonBubble") else nil)
		end
		if soon ~= nil and type(soon.show) == "function" then
			pcall(soon.show, target, { Text = text, Shake = shake })
		end
	end
	local function matchmakingOff(): boolean
		return switch("Matchmaking") == false or (type(self.Flags) == "table" and self.Flags.Off == true)
	end
	-- D7 / M11: a party member who isn't the leader (PartyController:LeaderStartsMatch; env.Party in specs)
	local function leaderOnly(): boolean
		if type(E.Party) == "function" then
			local state = partyState()
			return state ~= nil and state.InParty == true and state.IsLeader ~= true
		end
		if PartyController == nil or type(PartyController.LeaderStartsMatch) ~= "function" then
			return false
		end
		local ok, starts = pcall(PartyController.LeaderStartsMatch, PartyController)
		return ok and starts == true
	end
	local function pick(c: any)
		if self.Phase ~= "Open" and self.Phase ~= "Opening" then
			return
		end
		if matchmakingOff() then
			log(self.Queued, "soon:" .. c.Name)
			pcall(actions.Soon, c.Inst)
			return
		end
		if self.SearchCard == c.Name then
			if self.IsFound then
				return -- a match was found: the screen closes on its own (G5)
			end
			-- M6c: the searched card again stops the search (any party member may: PartyUI D6)
			log(self.Queued, "cancel:" .. c.Name)
			if type(actions.Cancel) == "function" then
				pcall(actions.Cancel)
			end
			return
		end
		if self.IsFound then
			return
		end
		if leaderOnly() then
			-- M11: only your party leader starts a search
			bubble(c.Inst, T.LeaderBubble.Text, false)
			return
		end
		log(self.Queued, "queue:" .. tostring(c.QueueId))
		self.LastPressedCard = c.Name
		self.PressedAt = os.clock()
		pcall(actions.Queue, c.Inst, c.QueueId)
	end
	local function pressCard(name: string, via: string): boolean
		local c = cards[name]
		if c == nil or not interactive() then
			return false
		end
		local now = os.clock()
		if via == "activate" and now - (c.PointerAt or -math.huge) < DEDUPE then
			return false
		end
		if via == "pointer" then
			c.PointerAt = now
		end
		log(self.Pressed, name .. ":" .. via)
		for _, step in T.Press.Steps do
			c.Ps:to(step.To, step)
		end
		-- E6 at the card's LEFT end: 10 % of its height in, mid-height, 1.45 x its height, behind the cards
		local centre: Vector2
		local p = c.RestPos
		local fw, fh = cardsFrame.Size.X.Offset, cardsFrame.Size.Y.Offset
		if fw > 0 and fh > 0 then
			-- the card's left end and middle in Cards px (= ClickInk px: both are Content's size), Scale or Offset placed
			local cx, cy = p.X.Scale * fw + p.X.Offset, p.Y.Scale * fh + p.Y.Offset
			centre = Vector2.new(cx - c.Inst.AnchorPoint.X * c.W, cy - c.Inst.AnchorPoint.Y * c.Hgt + c.Hgt / 2)
		else
			centre = Vector2.new(c.Spec.X - (Layout.CONTENT.CX - Layout.CONTENT.W / 2), c.Spec.Y + c.Spec.H / 2 - (Layout.CONTENT.CY - Layout.CONTENT.H / 2))
		end
		centre += Vector2.new(T.Ink.InOfHeight * c.Hgt, 0)
		splat(clickInk, centre, T.Ink.SizeOfHeight * c.Hgt, c.Ink, 1 + (c.Order - 1) % 5, 1)
		clock:after(T.Press.PickAfter, function()
			pick(c)
		end)
		return true
	end
	function self._openParty(_: any, sq: any)
		if self.Phase ~= "Open" and self.Phase ~= "Opening" then
			return
		end
		local now = os.clock()
		if sq == nil then
			-- PartyRow's own PartyHit (a head): the press already ran from its pointer / A; else play it on the lit square
			if now - (self.SquarePressAt or -math.huge) < DEDUPE then
				return
			end
			local target = squareNamed(self.Lit) or squareNamed(self.FocusName) or squares[1]
			if target ~= nil then
				pressSquare(target, "activate")
			end
			return
		end
		local opened = false
		if type(E.OpenParty) == "function" then
			local ok, result = pcall(E.OpenParty)
			opened = ok and result ~= false
		elseif PartyController ~= nil and type(PartyController.Open) == "function" then
			local ok, result = pcall(PartyController.Open, PartyController)
			opened = ok and result ~= false
		end
		log(self.Queued, "party:" .. tostring(opened))
		if not opened and sq.Kind == "Plus" and type(actions.Soon) == "function" then
			pcall(actions.Soon, sq.Inst)
		end
	end
	pressSquare = function(sq: any, via: string): boolean
		if sq == nil or not interactive() then
			return false
		end
		local now = os.clock()
		if via == "activate" and now - (sq.PointerAt or -math.huge) < DEDUPE then
			return false
		end
		if via == "pointer" then
			sq.PointerAt = now
		end
		self.SquarePressAt = now
		log(self.Pressed, sq.Name .. ":" .. via)
		for _, step in T.Squares.Press do
			sq.Press:to(step.To, step)
		end
		-- a centred splat in the square's colour, behind it
		if party ~= nil then
			local pos = sq.Inst.Position
			local pw = party.Size.X.Offset
			local x = pos.X.Scale * pw + pos.X.Offset
			local y = pos.Y.Scale * party.Size.Y.Offset + pos.Y.Offset
			local size = Layout.SQUARES.Size
			splat(party, Vector2.new(x, y), T.Ink.SquareSizeOfSize * size, T.Ink.SquareColor, 3, sq.Inst.ZIndex - 1)
		end
		clock:after(T.Press.PickAfter, function()
			self:_openParty(sq)
		end)
		return true
	end

	-- ============================================================ open (M1, E1, E2, E4) and rest
	local fly: any = nil
	local tail: RBXScriptConnection? = nil
	local function stopTail()
		if tail ~= nil then
			tail:Disconnect()
			tail = nil
		end
	end
	local function dropFly()
		if fly ~= nil then
			fly.Handle:Destroy()
			fly = nil
		end
	end
	local function setLeaving(on: boolean)
		gui:SetAttribute("Leaving", if on then true else nil)
	end
	-- everything as drawn (the end of the open), no hover / press; the search on its card
	local function applyRest()
		clock:clear()
		stopTail()
		dropFly()
		clearInks()
		setLeaving(false)
		self.HoverName, self.Lit = nil, nil
		self.ResetPending = false
		BD.A:set(1)
		BD.Glow:set(1)
		for _, s in splats do
			s.A:set(1)
			s.S:set(1)
		end
		VH.A:set(1)
		VH.LabelA:set(1)
		VH.LabelDy:set(0)
		VH.StarS:set(1)
		VH.StarR:set(0)
		VH.Lines:set(1)
		for _, c in cardList do
			c.A:set(1)
			c.Dy:set(0)
			c.Os:set(1)
			c.Hs:set(1)
			c.Ps:set(1)
			c.SelA:set(0)
			c.SelS:set(T.Hover.SelectedFrom)
			c.BodyHide:set(0)
			c.TitleA:set(1)
			c.TitleS:set(1)
			c.SubA:set(1)
			c.ChipOpen:set(1)
			c.Aside:set(0)
			c.ShineX:set(-200)
			for _, v in { c.Rays, c.Gun, c.GunR, c.P1, c.P2, c.P1R, c.P2R, c.Lift, c.Deep } do
				v:set(0)
			end
			c.Spin = 0
			for _, s in c.ArtSplats do
				s.S:set(1)
				s.R:set(0)
			end
			for _, p in c.Players do
				p.Dy:set(0)
			end
		end
		squaresA:set(1)
		for _, sq in sqByInst do
			sq.A:set(1)
			sq.Dy:set(0)
			sq.Grow:set(1)
			sq.Press:set(1)
			sq.SelA:set(0)
			sq.SelS:set(T.Hover.SelectedFrom)
			sq.Rot:set(0)
		end
		CX.A:set(1)
		CX.Dx:set(0)
		CX.S:set(1)
		searchAtRest()
		W.Force = true
		self.Dirty = true
	end

	-- ============================================================ close (M7, M8, E7)
	local finishClose: () -> ()
	local function startClose(via: string): boolean
		if self.Phase == "Closing" then
			return true
		end
		if self.Phase ~= "Open" and self.Phase ~= "Opening" then
			return false
		end
		self.Phase = "Closing"
		self.Closes += 1
		self.CloseVia = via
		self.HoverName = nil
		light(self.Lit, false)
		self.Lit = nil
		local C = T.Close
		if via == "x" then
			for _, step in T.CloseXPress.Steps do
				CX.S:to(step.To, step)
			end
		end
		local searched = if self.SearchCard ~= nil then cards[self.SearchCard] else nil
		local flying = false
		if searched ~= nil and switch("FlyIn") ~= false and switch("SearchChip") ~= false then
			local barGui = if gui.Parent ~= nil then gui.Parent:FindFirstChild("MatchmakingScreen") else nil
			local order = if barGui ~= nil and barGui:IsA("ScreenGui") then barGui.DisplayOrder + 1 else 55
			local ok, handle = pcall(Fly.start, searched.Inst, gui, { Order = order, Ring = searched.RingFader, Writer = W,
				Controllers = Controllers, Setting = uiScale() })
			if ok and handle ~= nil then
				flying = true
				fly = { Handle = handle, U = clock:val(0), A = clock:val(1), Ring = clock:val(searched.RingA.v * (1 - searched.Aside.v)), Card = searched.Name }
				fly.U:to(1, C.Fly)
				fly.A:to(0, C.FlyFade)
				fly.Ring:to(0, C.FlyRingOut)
				searched.A:set(0) -- the copy flies; the card itself is gone
			end
		end
		if flying then
			local j = 0
			for _, c in cardList do
				if c ~= searched then
					c.Dy:to(C.OthersDrop.To, C.OthersDrop, C.OthersDrop.Stagger * j)
					c.A:to(0, C.OthersDrop, C.OthersDrop.Stagger * j)
					j += 1
				end
			end
			clock:after(C.BarLandAt, function()
				setLeaving(true) -- E7: MatchmakingController lands the bar now, undocked (its env skips a Leaving gui)
			end)
		else
			for j = #cardList, 1, -1 do
				local c = cardList[j]
				local d = C.CardDrop.Stagger * (#cardList - j)
				c.Dy:to(C.CardDrop.To, C.CardDrop, d)
				c.A:to(0, C.CardDrop, d)
			end
		end
		VH.A:to(0, C.Header)
		squaresA:to(0, C.Squares)
		CX.A:to(0, C.CloseX)
		for _, ink in inks do
			ink.A:to(0, C.Inks)
		end
		BD.A:to(0, C.Backdrop)
		local backAt = if flying then C.FlyLobbyBackAt else C.LobbyBackAt
		local total = if flying then C.FlyTotal else C.Total
		clock:after(backAt, function()
			if self.Phase == "Closing" and type(actions.Back) == "function" then
				pcall(actions.Back)
			end
		end)
		clock:after(total, function()
			finishClose()
		end)
		local serial = self.Closes
		task.delay(total + 0.6, function()
			-- a screen that stopped drawing still finishes its close (no stuck selector)
			if self.Phase == "Closing" and self.Closes == serial and not self.Destroyed then
				finishClose()
			end
		end)
		self.Dirty = true
		return true
	end
	finishClose = function()
		if self.Phase ~= "Closing" then
			return
		end
		self.Phase = "Hidden"
		dropFly()
		clearInks()
		setLeaving(false)
		stopTail()
		if self.ResetPending then
			applyRest()
			return
		end
		if running then
			-- the Back did not hide the screen (the flow refused it): bring it back rather than leave an empty modal
			local serial = self.Closes
			task.delay(0.5, function()
				if self.Phase == "Hidden" and self.Closes == serial and not self.ResetPending and not self.Destroyed and gui.Enabled then
					applyRest()
					self.Phase = "Open"
					self.Revealed = true
					self.FocusReady = true
				end
			end)
		end
	end
	local frame: (dt: number) -> ()
	local function startTail()
		if tail ~= nil or not running then
			return
		end
		tail = RunService.RenderStepped:Connect(function(dt: number)
			if self.Phase ~= "Closing" then
				stopTail()
				return
			end
			frame(dt)
		end)
	end

	-- ============================================================ the frame
	local function px(v: number): number
		return math.floor(v * 1000 + 0.5) / 1000
	end
	local function render()
		local fit = self.Fit
		-- the backdrop (D1 purple, E1, E2)
		local bd = BD.A.v
		local mode = switch("Backdrop")
		if backdrop ~= nil then
			local base = if mode == "Figma" then 1 elseif mode == "Dim" then 0.2 else bdBase
			W:put(backdrop, "BackgroundTransparency", px(1 - (1 - base) * bd))
		end
		if mode == "Figma" then
			figmaFader:Apply(bd)
		end
		if mode == "Purple" then
			glowFader:Apply(bd * BD.Glow.v)
			for _, s in splats do
				s.Fader:Apply(bd * s.A.v)
				W:put(s.Scale, "Scale", px(s.S.v))
			end
		end
		if blur ~= nil then
			W:put(blur, "Size", if mode == "Dim" and self.Phase ~= "Hidden" then px(12 * bd) else 0)
		end
		-- the header (M1c-e)
		if header ~= nil then
			local h = VH.A.v
			if H.Label ~= nil and H.LabelRest ~= nil then
				H.LabelFader:Apply(h * VH.LabelA.v)
				W:put(H.Label, "Position", H.LabelRest + UDim2.fromOffset(0, px(VH.LabelDy.v)))
			end
			for _, s in H.Stars do
				s.Fader:Apply(h)
				W:put(s.Scale, "Scale", px(VH.StarS.v))
				W:put(s.Inst, "Rotation", px(s.Rot + VH.StarR.v))
				W:put(s.Inst, "Position", s.Base or s.Rest)
			end
			local f = math.clamp(VH.Lines.v, 0, 1)
			for _, l in H.Lines do
				l.Fader:Apply(h)
				local left = l.FitLeft or l.Left
				local fullW = l.FitW or l.W
				local w = fullW * f
				local x = if l.Inner then left + fullW - w else left
				W:put(l.Inst, "Size", UDim2.new(0, px(w), l.Size.Y.Scale, l.Size.Y.Offset))
				W:put(l.Inst, "Position", UDim2.new(0, px(x + l.Inst.AnchorPoint.X * w), l.Rest.Y.Scale, l.Rest.Y.Offset))
				W:put(l.Inst, "Visible", w > 0.05)
			end
		end
		-- the cards
		local showSub = fit == nil or fit.Subtitles
		for _, c in cardList do
			local a = c.A.v
			-- (a card stays Visible at alpha 0: UiScreens selects the pad's default under the wipe)
			W:put(c.Inst, "Position", c.RestPos + UDim2.fromOffset(0, px(c.Dy.v + c.Lift.v)))
			W:put(c.Scale, "Scale", px(c.Os.v * c.Hs.v * c.Ps.v))
			local bodyVis = a * (1 - c.BodyHide.v)
			if c.Body ~= nil then
				W:put(c.Body, "GroupTransparency", px(1 - (1 - c.BodyBase) * bodyVis))
			end
			c.ShadowFader:Apply(bodyVis)
			if c.Shadow ~= nil and c.ShadowRest ~= nil then
				W:put(c.Shadow, "Position", c.ShadowRest + UDim2.fromOffset(0, px(9 * c.Deep.v)))
			end
			local sel = a * c.SelA.v
			if c.Selected ~= nil then
				c.SelFader:Apply(sel)
				W:put(c.Selected, "Visible", sel > 0.002)
				W:put(c.SelScale, "Scale", px(c.SelS.v))
			end
			c.TitleFader:Apply(a * c.TitleA.v)
			W:put(c.TitleScale, "Scale", px(c.TitleS.v))
			c.SubFader:Apply(if showSub then a * c.SubA.v else 0)
			for _, chip in c.Chips do
				local ca = a * chip.A.v
				local s = c.ChipOpen.v * chip.S.v
				chip.Fader:Apply(ca)
				W:put(chip.Inst, "Visible", ca > 0.002 and s > 0.002)
				W:put(chip.Scale, "Scale", px(s))
				-- it grows from its right corner (M6a): the right edge stays where it is at rest
				W:put(chip.Inst, "Position", chip.Rest + UDim2.fromOffset(px((1 - chip.Anchor.X) * chip.W * (1 - s)), 0))
			end
			local ra = a * c.RingA.v * (1 - c.Aside.v)
			if c.Ring ~= nil then
				c.RingFader:Apply(ra)
				W:put(c.Ring, "Visible", ra > 0.002)
			end
			if c.Shine ~= nil then
				local x = c.ShineX.v
				local on = x > -c.ShineW - 60 and x < c.W + 40
				W:put(c.Shine, "Visible", on)
				if on then
					W:put(c.Shine, "Position", UDim2.new(0, px(x + c.Shine.AnchorPoint.X * c.ShineW), c.ShineRest.Y.Scale, c.ShineRest.Y.Offset))
				end
			end
			local rays = c.Layers.Rays
			if rays ~= nil then
				W:put(rays.Inst, "Rotation", px(rays.Rot + c.Rays.v))
			end
			local gun = c.Layers.LongGun
			if gun ~= nil then
				W:put(gun.Inst, "Position", gun.Rest + UDim2.fromOffset(px(c.Gun.v), 0))
				W:put(gun.Inst, "Rotation", px(gun.Rot + c.GunR.v))
			end
			for _, pair in c.Pistols do
				W:put(pair.Layer.Inst, "Position", pair.Layer.Rest + UDim2.fromOffset(0, px(pair.Y.v)))
				W:put(pair.Layer.Inst, "Rotation", px(pair.Layer.Rot + pair.R.v))
			end
			for _, s in c.ArtSplats do
				W:put(s.Scale, "Scale", px(s.S.v))
				W:put(s.Inst, "Rotation", px(s.Rot + s.R.v))
			end
			for _, p in c.Players do
				W:put(p.Inst, "Position", p.Rest + UDim2.fromOffset(0, px(p.Dy.v)))
			end
		end
		-- the squares (M1k, M5, M10) and the row's centring
		if party ~= nil and partyRest ~= nil then
			W:put(party, "Position", partyRest + UDim2.fromOffset(px(partyDx.v), 0))
		end
		local sa = squaresA.v
		for _, sq in sqByInst do
			local a = sa * sq.A.v
			sq.Fader:Apply(a)
			local pos = sq.Inst.Position
			local y = UDim.new(sq.RestY.Scale, sq.RestY.Offset + px(sq.Dy.v))
			if pos.Y ~= y then
				sq.Inst.Position = UDim2.new(pos.X, y)
			end
			if sq.Scale ~= nil then
				W:put(sq.Scale, "Scale", px(sq.Grow.v * sq.Press.v))
			end
			if sq.Selected ~= nil then
				local sel = a * sq.SelA.v
				sq.SelFader:Apply(sel)
				W:put(sq.Selected, "Visible", sel > 0.002)
				W:put(sq.SelScale, "Scale", px(sq.SelS.v))
			end
			if sq.PlusIcon ~= nil then
				W:put(sq.PlusIcon, "Rotation", px((sq.PlusRot or 0) + sq.Rot.v))
			end
		end
		-- the X (M1l, M8)
		if closeX ~= nil and CX.Rest ~= nil then
			local a = if CX.Shown then CX.A.v else 0
			W:put(closeX, "Visible", CX.Shown and a > 0.002)
			if CX.Fader == nil then
				CX.Fader = Kit.fader(W, closeX, { Skip = { [closeScale or blank] = true } })
			end
			CX.Fader:Apply(a)
			W:put(closeX, "Position", CX.Rest + UDim2.fromOffset(px(CX.Dx.v), 0))
			W:put(closeScale, "Scale", px(CX.S.v))
		end
		-- the ink
		for _, ink in inks do
			W:put(ink.Inst, "ImageTransparency", px(1 - ink.A.v))
			W:put(ink.Scale, "Scale", px(ink.S.v))
		end
		-- E7's copy
		if fly ~= nil then
			fly.Handle:Set(Motion.ease("Linear", "In", fly.U.v), fly.A.v, fly.Ring.v)
		end
	end

	-- the SEARCHING clock (m:ss from the search's start, server time): the only thing that changes at rest
	local function tickClock()
		local c = if self.SearchCard ~= nil and not self.IsFound then cards[self.SearchCard] else nil
		if c == nil then
			return
		end
		local chip = c.Chips.Searching
		if chip == nil or chip.Clock == nil then
			return
		end
		local started = self.StartedAt
		local now = self.ServerNow
		local text = if type(started) == "number" and type(now) == "number" then Kit.elapsed(now - started) else "0:00"
		W:put(chip.Clock, "Text", text)
	end

	local transWas = false
	frame = function(dt: number)
		local wasBusy = clock:busy()
		clock:step(math.max(0, dt))
		-- the rollback hover's rays turn while lit (E5)
		for _, c in cardList do
			if c.Spin ~= 0 then
				c.Rays:set(c.Rays.v + c.Spin * dt)
				wasBusy = true
			end
		end
		local trans = Transitions ~= nil and type(Transitions.IsRunning) == "function" and Transitions.IsRunning(gui) == true
		-- (UiScreens' Pop / Fade write the screen's transparencies on Heartbeat while they run: ours are written every
		-- frame then, and once more after, so what is drawn is ours; reference/.../memory "Screen transitions gotcha")
		if trans or transWas then
			W.Force = true
		end
		transWas = trans
		if wasBusy or clock:busy() or W.Force or self.Dirty then
			render()
		end
		W.Force = false
		self.Dirty = false
		tickClock()
	end

	-- ============================================================ input
	for _, c in cardList do
		local inst = c.Inst
		table.insert(conns, inst.MouseEnter:Connect(function()
			hoverSet(c.Name, true)
		end))
		table.insert(conns, inst.MouseLeave:Connect(function()
			hoverSet(c.Name, false)
		end))
		table.insert(conns, inst.InputBegan:Connect(function(input: InputObject)
			local t = input.UserInputType
			if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
				pressCard(c.Name, "pointer")
			end
		end))
		local handle = if UiFx ~= nil then UiFx.Get(inst) else nil
		local signal = if handle ~= nil then handle.Activated else (inst :: any).Activated
		table.insert(conns, signal:Connect(function()
			pressCard(c.Name, "activate")
		end))
	end
	if closeX ~= nil then
		local function hit()
			if interactive() then
				startClose("x")
			end
		end
		table.insert(conns, closeX.InputBegan:Connect(function(input: InputObject)
			local t = input.UserInputType
			if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
				hit()
			end
		end))
		local handle = if UiFx ~= nil then UiFx.Get(closeX) else nil
		table.insert(conns, (if handle ~= nil then handle.Activated else (closeX :: any).Activated):Connect(hit))
	end
	if running then
		-- D3: a MOUSE click on the empty backdrop closes (a tap does nothing); empty = outside the content block
		table.insert(conns, UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if processed or input.UserInputType ~= Enum.UserInputType.MouseButton1 or not gui.Enabled or not interactive() then
				return
			end
			-- (an input's Position and AbsolutePosition share one space: both leave Roblox's top bar out)
			local q = Vector2.new(input.Position.X, input.Position.Y)
			local pos, size = content.AbsolutePosition, content.AbsoluteSize
			if q.X >= pos.X and q.X <= pos.X + size.X and q.Y >= pos.Y and q.Y <= pos.Y + size.Y then
				return
			end
			log(self.Pressed, "Backdrop:pointer")
			startClose("backdrop")
		end))
		table.insert(conns, UserInputService.LastInputTypeChanged:Connect(function()
			local before = self.Device
			if detect() ~= before then
				refit()
			end
		end))
	end
	table.insert(conns, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit))
	for _, name in { "Backdrop", "HoverStyle", "CloseX", "Copy", "ForceDevice", "UiScale", "SearchChip", "PreviewSize" } do
		table.insert(conns, gui:GetAttributeChangedSignal(name):Connect(function()
			applySwitches()
			refit()
			searchAtRest()
		end))
	end
	local Settings = if running then Kit.load(Controllers:FindFirstChild("SettingsController")) else nil
	if Settings ~= nil and Settings.Changed ~= nil then
		pcall(function()
			table.insert(conns, Settings.Changed:Connect(function(key: string)
				if key == "UiScale" then
					task.defer(refit)
				end
			end))
		end)
	end

	-- ============================================================ the controller's API
	function self.SetHeadshot(_: any, image: string)
		local shot = find(me, "Headshot")
		if shot ~= nil and shot:IsA("ImageLabel") and type(image) == "string" and image ~= "" then
			shot.Image = image
		end
	end
	function self.SetRotation(_: any, _state: any, _now: number?) end
	function self.SetVersion(_: any, _text: string) end
	function self.SetProfile(_: any, _coins: number?, _gems: number?, _level: number?) end
	function self.SetPreferred(_: any, card: string?)
		self.Preferred = if type(card) == "string" and cards[card] ~= nil then card else nil
	end

	local function feed(state: any)
		local s = if type(state) == "table" then state.State else nil
		local card = if type(state) == "table" then cardOfQueue(state.QueueId) else nil
		self.StartedAt = if type(state) == "table" and type(state.StartedAt) == "number" then state.StartedAt else nil
		if card ~= nil and SEARCHING[s] then
			applySearch(card, false)
		elseif card ~= nil and FOUND[s] then
			applySearch(card, true)
		else
			applySearch(nil, false)
		end
	end
	function self.SetMatchmaking(_: any, state: any, serverNow: number?, flags: any)
		self.Fed = true
		self.State = if type(state) == "table" then table.clone(state) else nil
		if type(serverNow) == "number" then
			self.ServerNow = serverNow
		end
		self.Flags = if type(flags) == "table" then table.clone(flags) else {}
		feed(self.State)
		-- a refused search says why above the card that was pressed (the bar is down under this screen, G6)
		local refused = self.Flags.Refused
		if type(refused) == "string" and refused ~= self.LastRefused then
			self.LastRefused = refused
			local c = cards[self.LastPressedCard or ""]
			if c ~= nil and interactive() and os.clock() - (self.PressedAt or -math.huge) < 3 then
				bubble(c.Inst, refused, true)
			end
		elseif refused == nil then
			self.LastRefused = nil
		end
		self.Dirty = true
	end
	function self.SetSearching(_: any, queueId: string?, _text: string?)
		if self.Fed then
			return -- SetMatchmaking carries the whole search
		end
		local card = cardOfQueue(queueId)
		applySearch(card, false)
	end

	function self.Reset(_: any)
		if self.Phase == "Closing" then
			-- hidden while its close plays: the close finishes (stepped here: the controller stops stepping a hidden
			-- screen), then everything rests
			self.ResetPending = true
			startTail()
			return
		end
		if (self.Phase == "Open" or self.Phase == "Opening") and self.IsFound and self.FoundAt ~= nil
			and clock.now - self.FoundAt >= T.Found.CloseAfter - 0.1 and switch("FlyIn") ~= false then
			-- G5 without the controller asking HandleBack first: the fly-in still plays (UiScreens' Pop takes the rest)
			if startClose("found") then
				self.ResetPending = true
				startTail()
				return
			end
		end
		applyRest()
		self.Phase = "Hidden"
		self.Revealed = false
		self.FocusReady = false
	end

	function self.Prepare(_: any)
		applyRest()
		applySwitches()
		refit()
		refreshParty()
		self.Phase = "Opening"
		self.Revealed = false
		self.FocusReady = false
		-- the first pose (the wipe covers the screen; the backdrop is up under it)
		BD.A:set(1)
		BD.Glow:set(0)
		for _, s in splats do
			s.A:set(0)
			s.S:set(T.Open.SplatPop.From)
		end
		VH.LabelA:set(0)
		VH.LabelDy:set(T.Open.LabelDrop.From)
		VH.StarS:set(T.Open.StarPop.From)
		VH.StarR:set(T.Open.StarSpin.From)
		VH.Lines:set(T.Open.Lines.From)
		for _, c in cardList do
			c.A:set(0)
			c.Dy:set(T.Open.CardRise.From)
			c.Os:set(T.Open.CardScale.From)
			c.Rays:set(T.Open.Rays.From)
			c.Gun:set(T.Open.LongGun.From)
			c.P1:set(T.Open.Pistol.From)
			c.P2:set(T.Open.Pistol2.From)
			for _, s in c.ArtSplats do
				s.S:set(T.Open.ArtSplats.From)
			end
			for _, p in c.Players do
				p.Dy:set(T.Open.Players.From)
			end
			c.TitleA:set(0)
			c.TitleS:set(T.Open.TitleStamp.From)
			c.SubA:set(0)
			c.ChipOpen:set(T.Open.Chip.From)
		end
		for _, sq in sqByInst do
			sq.A:set(0)
			sq.Dy:set(T.Open.SquareRise.From)
		end
		CX.A:set(0)
		CX.Dx:set(T.Open.CloseXSlide.From)
		W.Force = true
		self.Dirty = true
		frame(0)
	end

	function self.PlayEntrance(_: any)
		if self.Phase ~= "Opening" then
			return
		end
		self.Entrances += 1
		self.Revealed = true
		local O = T.Open
		BD.Glow:to(1, O.Glow)
		for j, s in splats do
			s.A:to(1, O.SplatFade, O.SplatPop.Stagger * (j - 1))
			s.S:to(1, O.SplatPop, O.SplatPop.Stagger * (j - 1))
		end
		VH.LabelA:to(1, O.LabelFade)
		VH.LabelDy:to(0, O.LabelDrop)
		VH.StarS:to(1, O.StarPop)
		VH.StarR:to(0, O.StarSpin)
		VH.Lines:to(1, O.Lines)
		for _, c in cardList do
			local d = O.CardDelay + O.CardStagger * (c.Order - 1)
			c.A:to(1, O.CardFade, d)
			c.Dy:to(0, O.CardRise, d)
			c.Os:to(1, O.CardScale, d)
			c.Rays:to(0, O.Rays, d)
			c.Gun:to(0, O.LongGun, d)
			c.P1:to(0, O.Pistol, d)
			c.P2:to(0, O.Pistol2, d)
			for k, s in c.ArtSplats do
				s.S:to(1, O.ArtSplats, d + O.ArtSplats.Stagger * (k - 1))
			end
			for k, p in c.Players do
				p.Dy:to(0, O.Players, d + O.Players.Stagger * (k - 1))
			end
			c.TitleA:to(1, O.TitleFade, d)
			c.TitleS:to(1, O.TitleStamp, d)
			c.SubA:to(1, O.Subtitle, d)
			c.ChipOpen:to(1, O.Chip, d)
			if switch("OpenShine") ~= false then
				-- E4: one shine across the row once everything has landed
				clock:after(O.ShineDelay + O.ShineStagger * (c.Order - 1), function()
					c.ShineX:set(O.Shine.From)
					c.ShineX:to(c.W + O.Shine.ToPastRight, O.Shine)
				end)
			end
		end
		for j, sq in squares do
			local d = O.SquareDelay + O.SquareStagger * (j - 1)
			sq.A:to(1, O.SquareFade, d)
			sq.Dy:to(0, O.SquareRise, d)
		end
		CX.A:to(1, O.CloseXFade)
		CX.Dx:to(0, O.CloseXSlide)
		clock:after(O.FocusAfter, function()
			self.FocusReady = true
			-- G7 / D16: a pad's focus lands now on the default card (searched > last queued > TDM), whatever UiScreens
			-- managed to select under the wipe
			if running and self.Phase == "Opening" then
				local ok, isPad = pcall(function(): boolean
					local last = UserInputService:GetLastInputType()
					return string.sub(last.Name, 1, 7) == "Gamepad" or GuiService:IsTenFootInterface()
				end)
				if ok and isPad then
					setFocus(self:GetDefault().Name, true)
					return
				end
			end
			relight()
		end)
		clock:after(O.Total, function()
			if self.Phase == "Opening" then
				self.Phase = "Open"
				relight()
			end
		end)
		self.Dirty = true
		relight()
	end

	function self.Step(_: any, dt: number, serverNow: number?)
		if type(serverNow) == "number" then
			self.ServerNow = serverNow
		end
		frame(dt)
	end

	function self.GetDefault(_: any): GuiObject
		local card = self.SearchCard or self.Preferred or DEFAULT_CARD
		return (cards[card] or cards[DEFAULT_CARD]).Inst
	end

	function self.Key(_: any, name: string): boolean
		if name == "Play" then
			local target = self.Lit or self.HoverName or self.FocusName
			if target == nil then
				return false
			end
			if cards[target] ~= nil then
				return pressCard(target, "key")
			end
			return pressSquare(squareNamed(target), "key")
		elseif name == "Cancel" then
			if self.SearchCard == nil or self.IsFound or not interactive() or type(actions.Cancel) ~= "function" then
				return false
			end
			log(self.Queued, "cancel:key")
			pcall(actions.Cancel)
			return true
		end
		return false -- (Q / E / Up / Down: no sections or rows here)
	end

	function self.HandleBack(_: any): boolean
		return startClose("key")
	end

	-- kind (specs): the input that pressed, "Touch" or else a mouse / pad / key; only the backdrop cares (D3: a tap there
	-- does nothing, a mouse click closes)
	function self.Press(_: any, name: string, kind: string?): boolean
		if cards[name] ~= nil then
			return pressCard(name, "press")
		elseif name == "CloseX" then
			if not interactive() then
				return false
			end
			return startClose("x")
		elseif name == "Backdrop" then
			-- (no kind on a touch layout = a tap; kind "Mouse" closes anywhere, as the live mouse hook does)
			local fit = self.Fit
			local tap = kind == "Touch" or (kind == nil and fit ~= nil and fit.Touch == true)
			if not interactive() or tap then
				log(self.Pressed, "Backdrop:" .. (if tap then "touch" else "mouse") .. ":ignored")
				return false
			end
			return startClose("backdrop")
		end
		local sq = squareNamed(name)
		if sq ~= nil then
			return pressSquare(sq, "press")
		end
		return false
	end

	function self.Hover(_: any, name: string?)
		if name == nil then
			self.HoverName = nil
			relight()
			return
		end
		self.HoverName = name
		relight()
	end

	function self.Focus(_: any, name: string?): boolean
		if name ~= nil and cards[name] == nil and squareNamed(name) == nil then
			return false
		end
		setFocus(name, true)
		return true
	end

	function self.SetDevice(_: any, kind: string?): string
		self.Forced = kind
		refit()
		return self.Device
	end

	function self.Refit(_: any)
		refit()
	end

	-- Edit previews / specs: a party without PartyController (PartyRow reads LocalPlayer, which Edit lacks). members =
	-- { { UserId, Leader? } } with you first; your squares follow PartyRow's rules (heads, the crown, "+" until 4).
	function self.SetParty(_: any, members: { any }, mine: number?)
		self.Members = members
		if type(mine) == "number" then
			self.MyUserId = mine
		end
		setRow(members)
		for _, sq in sqByInst do
			sq.A:set(1)
			sq.Dy:set(0)
		end
		self.Dirty = true
	end

	function self.Inspect(_: any): { [string]: any }
		local fit = self.Fit or {}
		local list = {}
		for _, c in cardList do
			local kind = chipKind(c)
			local clockText = nil
			if kind == "Searching" and c.Chips.Searching ~= nil and c.Chips.Searching.Clock ~= nil then
				clockText = (c.Chips.Searching.Clock :: any).Text
			end
			list[c.Name] = {
				Selected = c.SelA.v,
				Chip = if kind == "Searching" then "SEARCHING" elseif kind == "Found" then "FOUND" else "ARCADE",
				Clock = clockText,
				Ring = c.RingA.v * (1 - c.Aside.v),
				Scale = c.Os.v * c.Hs.v * c.Ps.v,
				Alpha = c.A.v,
				Body = 1 - c.BodyHide.v,
				QueueId = c.QueueId,
			}
		end
		local names = {}
		local heads = 0
		for _, sq in squares do
			table.insert(names, sq.Name)
			if sq.Kind ~= "Plus" then
				heads += 1
			end
		end
		return {
			Design = GamemodesSelector.Design,
			Device = self.Device,
			Phase = self.Phase,
			Revealed = self.Revealed,
			Focus = self.FocusName,
			Hover = self.HoverName,
			Lit = self.Lit,
			Searching = if self.SearchCard ~= nil then cards[self.SearchCard].QueueId else nil,
			SearchCard = self.SearchCard,
			Found = self.IsFound,
			Board = fit.Board,
			Content = fit.Content,
			ContentCenter = if fit.ContentCenter ~= nil then { X = fit.ContentCenter.X, Y = fit.ContentCenter.Y } else nil,
			Total = fit.Total,
			Subtitles = fit.Subtitles,
			CloseX = CX.Shown,
			Party = { Heads = heads, Plus = plus ~= nil and plus.Visible, Squares = names, Shift = partyDx.v, Row = row ~= nil },
			Cards = list,
			Switches = {
				Backdrop = switch("Backdrop"), HoverStyle = switch("HoverStyle"), OpenShine = switch("OpenShine"),
				ClickSplat = switch("ClickSplat"), FlyIn = switch("FlyIn"), SearchChip = switch("SearchChip"),
				CloseX = switch("CloseX"), Copy = switch("Copy"), Matchmaking = switch("Matchmaking"),
			},
			Default = self:GetDefault().Name,
			Preferred = self.Preferred,
			Entrances = self.Entrances,
			Closes = self.Closes,
			CloseVia = self.CloseVia,
			Leaving = gui:GetAttribute("Leaving") == true,
			Flying = fly ~= nil,
			Inks = #inks,
			Pressed = table.clone(self.Pressed),
			Queued = table.clone(self.Queued),
			Bubbles = table.clone(self.Bubbles),
			Time = clock.now,
		}
	end

	function self.Destroy(_: any)
		self.Destroyed = true
		stopTail()
		dropFly()
		clearInks()
		for _, cn in conns do
			cn:Disconnect()
		end
		table.clear(conns)
		for _, sq in sqByInst do
			for _, cn in sq.Conns do
				cn:Disconnect()
			end
		end
		if row ~= nil then
			pcall(row.Destroy, row)
		end
		clock:clear()
		self.Phase = "Hidden"
		setLeaving(false)
		for _, inst in made do
			inst:Destroy()
		end
		for _, d in gui:GetDescendants() do
			if d:GetAttribute(Kit.RUNTIME) == true and (d:IsA("UIScale") or d.Name == "ClickSplat" or string.sub(d.Name, 1, 11) == "PartyMember") then
				d:Destroy()
			end
		end
	end

	-- ============================================================ first paint: at rest (the template's look)
	applySwitches()
	refit()
	refreshParty()
	applyRest()
	frame(0)
	return self
end

return table.freeze(GamemodesSelector)
