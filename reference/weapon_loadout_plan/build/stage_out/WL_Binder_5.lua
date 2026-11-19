local f = game.ServerStorage:FindFirstChild("ImportStage")
if not f then f = Instance.new("Folder"); f.Name = "ImportStage"; f.Archivable = true; f.Parent = game.ServerStorage end
local v = f:FindFirstChild("WL_Binder")
if not v then v = Instance.new("StringValue"); v.Name = "WL_Binder"; v.Archivable = true; v.Parent = f end
v.Value = v.Value .. [====[		wire(P.Slots[i].Button, pressers["Slot" .. i], { HoverScale = 1.05 })
	end

	------------------------------------------------------------------------------------------------
	-- the server line (ServerStatus' words and colours; live only)
	------------------------------------------------------------------------------------------------
	local statusClock, frames, frameTime = 0, 0, 0
	local regionAsked = false
	local function paintStatus(fps: number?, ping: number?)
		if ServerStatus == nil then
			return
		end
		local colors = ServerStatus.Colors
		local function level(value: number?, levelOf: (number) -> string, good: Color3): Color3
			if value == nil then
				return colors.Grey
			end
			local l = levelOf(value)
			return if l == "Good" then good elseif l == "Warn" then colors.Yellow else colors.Red
		end
		setText(P.StatusPing, ServerStatus.pingText(ping))
		edit(P.StatusPing, "TextColor3", level(ping, ServerStatus.pingLevel, colors.Grey))
		setText(P.StatusFps, ServerStatus.fpsText(fps))
		edit(P.StatusFps, "TextColor3", level(fps, ServerStatus.fpsLevel, colors.Green))
		local suffix = gui:GetAttribute("VersionSuffix")
		setText(P.StatusVersion, ServerStatus.versionText(game.PlaceVersion, if type(suffix) == "string" then suffix else nil))
	end
	local function askRegion()
		if regionAsked or ServerStatus == nil then
			return
		end
		regionAsked = true
		local region = ReplicatedStorage:GetAttribute("ServerRegion")
		if type(region) == "string" and region ~= "" then
			setText(P.StatusRegion, ServerStatus.regionText(region))
			return
		end
		local player = Players.LocalPlayer
		if player == nil then
			return
		end
		task.spawn(function()
			local ok, code = pcall(function()
				return LocalizationService:GetCountryRegionForPlayerAsync(player)
			end)
			if destroyed then
				return
			end
			setText(P.StatusRegion, if ok and type(code) == "string" then ServerStatus.regionText(code) else "")
		end)
	end
	local function stepStatus(dt: number)
		frames += 1
		frameTime += dt
		statusClock += dt
		if statusClock < 1 then
			return
		end
		statusClock = 0
		if not isLive() then
			frames, frameTime = 0, 0
			return
		end
		local fps = if frameTime > 0 then frames / frameTime else nil
		frames, frameTime = 0, 0
		local ping: number? = nil
		local player = Players.LocalPlayer
		if player ~= nil then
			local ok, value = pcall(function()
				return player:GetNetworkPing() * 1000
			end)
			if ok and type(value) == "number" then
				ping = value
			end
		end
		paintStatus(fps, ping)
		askRegion()
	end

	------------------------------------------------------------------------------------------------
	-- devices (WeaponLoadoutLayout)
	------------------------------------------------------------------------------------------------
	local function modeNow(): string
		if forcedMode ~= nil then
			return forcedMode
		end
		return LayoutModule.mode(P.Screen.AbsoluteSize, LayoutModule.input())
	end
	local function relayout()
		for _, n in nodes do
			if not n.Fixed then
				n.Obj.Position = n.BasePos
				n.Obj.Size = n.BaseSize
			end
		end
		local result = layout:apply(mode, P.Screen.AbsoluteSize)
		rowsSpec = result.Rows
		for _, n in nodes do
			if not n.Fixed then
				n.BasePos = n.Obj.Position
				n.BaseSize = n.Obj.Size
				n.PW, n.PH = boxSize(n.Obj.Parent)
			end
			n.Dirty = true
		end
		for _, r in rowPool do
			for _, part in { r.RestN, r.SelN, r.CheckN, r.LockN } do
				part.PW, part.PH = rowsSpec.RowW, rowsSpec.RowH
			end
		end
		layoutRows()
		scrollTo(sel)
		if actionState ~= nil then
			edit(P.Action, "Visible", actionState.State ~= "None")
		end
		applyAll()
	end
	local function checkMode()
		if destroyed then
			return
		end
		local now = modeNow()
		local viewport = P.Screen.AbsoluteSize
		if now ~= mode or (now == "Phone" and viewport ~= lastViewport) then
			mode = now
			lastViewport = viewport
			relayout()
		end
	end

	------------------------------------------------------------------------------------------------
	-- input: X = the action, Y = SKINS, LT / RT = loadouts, arrows = rows (nothing pad-selected)
	------------------------------------------------------------------------------------------------
	table.insert(connections, UserInputService.InputBegan:Connect(function(io: InputObject, processed: boolean)
		if destroyed or processed or not gui.Enabled or not P.Screen.Visible then
			return
		end
		if UserInputService:GetFocusedTextBox() ~= nil or openState == "Closing" or openState == "Closed" then
			return
		end
		local k = io.KeyCode
		if k == Enum.KeyCode.ButtonX then
			pressAction()
		elseif k == Enum.KeyCode.ButtonY then
			pressSkins()
		elseif k == Enum.KeyCode.ButtonL2 then
			pressLoadout(((loadoutIndex - 2) % 4) + 1)
		elseif k == Enum.KeyCode.ButtonR2 then
			pressLoadout((loadoutIndex % 4) + 1)
		elseif (k == Enum.KeyCode.Up or k == Enum.KeyCode.Down) and GuiService.SelectedObject == nil then
			if not interactive() or shownRows == 0 then
				return
			end
			local target = math.clamp(sel + (if k == Enum.KeyCode.Up then -1 else 1), 1, shownRows)
			if target ~= sel then
				selectIndex(target, "click")
			end
		end
	end))
	table.insert(connections, P.Screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(checkMode))
	table.insert(connections, UserInputService.LastInputTypeChanged:Connect(checkMode))
	table.insert(connections, gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if destroyed then
			return
		end
		if gui.Enabled then
			if openState == "Shown" or openState == "Opening" then
				blurTo(T.Open.BlurSize, T.Open.Blur)
			end
		else
			m:cancel("blur")
			setBlur(nil, 0)
		end
	end))

	local function focusDefault()
		local selected = GuiService.SelectedObject
		local target = self:GetDefault()
		if selected ~= nil and selected:IsDescendantOf(gui) and target ~= nil and selected ~= target then
			pcall(function()
				GuiService.SelectedObject = target
			end)
		end
	end

	------------------------------------------------------------------------------------------------
	-- API
	------------------------------------------------------------------------------------------------
	function self.Refresh(_self: any, newView: any)
		if destroyed then
			return
		end
		view = newView
		local d = data()
		for id, o in wornOverlay do
			local raw = if type(d.SkinByGun) == "table" then d.SkinByGun[id] else nil
			if o.Until <= m.t or raw == o.Skin or (raw == nil and o.Skin == Model.DefaultSkin) then
				wornOverlay[id] = nil
			end
		end
		for id, o in favOverlay do
			if o.Until <= m.t or FinalModel.isFavorite(id, d) == o.On then
				favOverlay[id] = nil
			end
		end
		if openState == "Closed" then
			restoreShown()
		end
		if not filled then
			-- the first real profile: PRIMARY, your loadout's gun selected
			filled = true
			fill()
			applyAll()
			return
		end
		local animate = openState == "Shown" or openState == "Opening"
		local index = loadoutOf(d)
		if index ~= loadoutIndex then
			switchLoadout(index, animate)
			return
		end
		if pendingSwap then
			return -- the rows land with the newest profile
		end
		refreshAll(animate)
	end

	-- M1: a fresh open at the SPAWN wipe's reveal: PRIMARY, your loadout's gun, then everything lands in order
	function self.PlayIntro(_self: any)
		if destroyed then
			return
		end
		m:clear()
		openState = "Opening"
		closedAt = nil
		screenAlpha = 1
		for _, n in nodes do
			resetNode(n)
		end
		hideToast()
		hideSoon()
		stageShown.Id, stageShown.Skin = nil, nil
		fill()
		local O = T.Open
		local s0 = O.Start
		enter(N.Scrim, { A = 0 }, O.Blur, s0)
		blurTo(O.BlurSize, O.Blur, s0)
		enter(N.Title, { Dy = O.TitleDy, A = 0 }, O.Title, s0 + O.TitleDelay)
		enter(N.Underline, { Sx = 0.6, A = 0 }, S.Underline, s0 + 0.08)
		enter(N.Close, { S = O.CloseFrom, A = 0 }, O.Close, s0 + O.CloseDelay, O.Fade)
		enter(N.Status, { A = 0 }, O.Status, s0 + O.StatusDelay)
		for i = 1, 4 do
			enter(N.Tabs[i], { Dx = O.TabsDx, A = 0 }, O.Tabs, s0 + O.TabsDelay + (i - 1) * O.TabsStagger)
		end
		for i = 1, 3 do
			local d = s0 + O.SlotsDelay + (i - 1) * O.SlotsStagger
			enter(N.Slots[i], { Dy = O.SlotsDy, A = 0 }, O.Slots, d)
			if i == slot then
				enter(N.SlotSels[i], { S = O.SlotPopFrom }, O.SlotPop, d + O.Slots.Time)
			end
		end
		enter(N.List, { Dx = O.ListDx, A = 0 }, O.List, s0 + O.ListDelay)
		enter(N.Header, { Dy = -10, A = 0 }, S.Header, s0 + 0.16)
		enter(N.Divider, { Sx = 0, A = 0 }, S.Divider, s0 + 0.18)
		for i = 1, shownRows do
			local r = rowPool[i]
			local d = s0 + O.RowsDelay + (i - 1) * O.RowsStagger
			enter(r.Node, { Dx = O.RowsDx, A = 0 }, O.Rows, d, O.Fade)
			if r.Locked and not r.Selected then
				enter(r.LockN, { S = 0.6 }, S.Pop, d + 0.04)
			end
			if r.Equipped then
				enter(r.CheckN, { S = 0 }, S.Check, d + 0.06)
			end
		end
		enter(N.Info, { Dx = O.InfoDx, A = 0 }, O.Info, s0 + O.InfoDelay)
		enter(N.Card, { Dy = -16, A = 0 }, S.Card, s0 + 0.16)
		enter(N.Mastery, { A = 0 }, S.Mastery, s0 + O.RingDelay)
		for _, n in N.Ring do
			enter(n, { S = O.RingFrom }, O.Ring, s0 + O.RingDelay)
		end
		local item = itemShown()
		showMastery(item, item ~= nil, s0 + O.ArcDelay, O.Arc, O.Count)
		showStats(item, item ~= nil, s0 + O.CountDelay, O.Count, false)
		for j = 1, 5 do
			enter(N.Stats[j], { Dx = O.StatsDx, A = 0 }, O.Stats, s0 + O.StatsDelay + (j - 1) * O.StatsStagger)
		end
		enter(N.Action, { S = O.ActionFrom, A = 0 }, O.Action, s0 + O.ActionDelay, O.Fade)
		enter(N.Bar, { Dy = O.BarDy, A = 0 }, O.Bar, s0 + O.BarDelay)
		for j = 1, 3 do
			if N.Icons[j] ~= nil then
				enter(N.Icons[j], { S = O.IconsFrom }, O.Icons, s0 + O.IconsDelay + (j - 1) * O.IconsStagger)
			end
		end
		edit(P.Stage, "Visible", false)
		m:at(s0 + O.GunDelay, function()
			edit(P.Stage, "Visible", true)
		end, "stageShow")
		enter(N.Stage, { S = O.GunFrom }, O.Gun, s0 + O.GunDelay)
		enter(N.Preview, { S = O.PreviewFrom, A = 0 }, O.Preview, s0 + O.PreviewDelay, O.Fade)
		m:at(s0 + 0.75, function()
			if openState == "Opening" then
				openState = "Shown"
			end
		end, "opened")
		applyAll()
		focusDefault()
	end

	function self.SetCategory(_self: any, name: string)
		local i = Model.slotIndex(name)
		if i ~= nil then
			openSlot(i, if openState == "Shown" or openState == "Opening" then "click" else "instant")
		end
	end

	-- LB / RB (Q / E): the slots, round
	function self.CycleTab(_self: any, direction: number)
		if not interactive() then
			return
		end
		local i = ((slot - 1 + (if direction < 0 then -1 else 1)) % 3) + 1
		openSlot(i, "click")
	end

	function self.Select(_self: any, itemId: string, skinId: string?)
		if destroyed then
			return
		end
		local s = Model.slotOf(itemId, data(), ctx, loadout())
		if s == nil then
			return
		end
		if s ~= slot or viewName ~= "Guns" then
			openSlot(s, "instant")
		end
		for i = 1, shownRows do
			if rowPool[i].Key == itemId then
				if i ~= sel then
					selectIndex(i, "instant")
				end
				break
			end
		end
		if skinId ~= nil and skinId ~= Model.DefaultSkin then
			local item = itemShown()
			if item ~= nil and item.Id == itemId and #skinsOf(itemId) > 1 then
				gun = item
				viewName = "Skins"
				stopRoll(N.Header)
				setText(P.HeaderLabel, Model.SkinsLabel)
				swapRows(skinId, "instant")
			end
		end
		applyAll()
	end

	-- (FiringRangeUI's EDIT) back here on that gun's skins
	function self.ShowSkins(_self: any, itemId: string)
		self:Select(itemId)
		local item = itemShown()
		if item ~= nil and item.Id == itemId then
			skinsView(true, "instant")
		end
		applyAll()
	end

	function self.GetSelection(_self: any): (string?, string?)
		local entry = current()
		if viewName == "Skins" and gun ~= nil then
			return gun.Id, if entry ~= nil then entry.SkinId else nil
		end
		return if entry ~= nil then entry.Id else nil, nil
	end

	function self.SetCurrency(_self: any, coinCount: number, gemCount: number?)
		coins = tonumber(coinCount) or 0
		gems = tonumber(gemCount) or 0
	end

	function self.Notice(_self: any, text: string?, kind: string?)
		if destroyed or type(text) ~= "string" or text == "" then
			return
		end
		local ok, msg, _, boughtName = pcall(FinalModel.notice, text, kind)
		if not ok then
			msg, boughtName = text, nil
		end
		if type(boughtName) == "string" then
			local words = string.upper(boughtName) .. " IS YOURS"
			if m.t - lastUnlockAt < 1 then
				m:at(T.Buy.ToastDelay, function()
					toast(words)
				end, "boughtToast")
			else
				pendingBought = { Words = words, At = m.t }
				-- the profile may already show it (no unlock left to play): the toast anyway, a moment later
				m:at(0.5, function()
					if pendingBought ~= nil and pendingBought.Words == words then
						pendingBought = nil
						toast(words)
					end
				end, "boughtFallback")
			end
			return
		end
		if kind == "Error" and actionState ~= nil and actionState.State == "Buy" then
			shakeNode(N.Action)
		end
		toast(msg)
	end

	function self.SetInkColor(_self: any, color: Color3)
		self._inkColor = color -- no ink on this screen (11-17)
	end

	-- Backspace / B / X in steps: SKINS -> the guns; else the close plays and calls actions.Back itself (true either way)
	function self.HandleBack(_self: any): boolean
		if destroyed then
			return false
		end
		if openState == "Closing" then
			return true
		end
		if openState == "Closed" then
			return false
		end
		if viewName == "Skins" then
			skinsView(false)
			return true
		end
		startClose()
		return true
	end

	function self.GetDefault(_self: any): GuiObject?
		local r = rowAt(sel)
		return if r ~= nil then r.Frame else P.Close
	end

	function self._press(_self: any, name: string): boolean
		local fn = pressers[name]
		if fn == nil then
			return false
		end
		if (name == "Action" and not P.Action.Visible) or (name == "Favorite" and not P.Favorite.Visible) then
			return false -- a hidden button can't be pressed by a click either
		end
		fn()
		return true
	end

	function self._pick(_self: any, key: string): boolean
		for i = 1, shownRows do
			if rowPool[i].Key == key then
				pickRow(rowPool[i])
				return true
			end
		end
		return false
	end

	function self._hover(_self: any, name: string, _on: boolean): boolean
		return pressers[name] ~= nil -- hover is UiFx's scale (no ink, PLAN M4)
	end

	function self._mode(_self: any, forced: string?)
		forcedMode = forced
		mode = modeNow()
		lastViewport = P.Screen.AbsoluteSize
		relayout()
	end

	function self.Step(_self: any, dt: number)
		if destroyed then
			return
		end
		local d = if dt ~= dt then 0 else math.clamp(dt, 0, 0.25)
		m:step(d)
		local ok, problem = pcall(stage.Step, stage, d)
		if not ok then
			warnOnce(tostring(problem))
		end
		self.Preview = stage.Preview
		-- a close whose Back didn't take the screen away: back to the screen as it was
		if openState == "Closed" and closedAt ~= nil and m.t - closedAt > 0.6 then
			restoreShown()
		end
		-- overlays that ran out without the profile agreeing: the profile wins again
		local changed = false
		for id, o in wornOverlay do
			if o.Until <= m.t then
				wornOverlay[id] = nil
				changed = true
			end
		end
		for id, o in favOverlay do
			if o.Until <= m.t then
				favOverlay[id] = nil
				changed = true
			end
		end
		if changed and view ~= nil and not pendingSwap and openState ~= "Closing" then
			refreshAll(false)
		end
		if equipPending ~= nil and m.t - equipPending.At > Binder.SendTimeout then
			equipPending = nil
		end
		stepStatus(d)
		applyAll()
	end

	function self.Inspect(_self: any): { [string]: any }
		local rows = {}
		for i = 1, shownRows do
			local r = rowPool[i]
			local e = r.Entry or {}
			table.insert(rows, {
				Id = r.Key,
				Name = textOf(r.RestLabel),
				Rarity = e.Rarity,
				Locked = r.Locked == true,
				Equipped = r.Equipped == true,
				Selected = r.Selected == true,
				Check = r.CheckN.S > 0.5,
				Lock = r.Lock.Visible,
				Index = i,
			})
		end
		local stats = {}
		for j = 1, 5 do
			stats[j] = { Label = textOf(P.Stat[j].Label), Value = textOf(P.Stat[j].Value) }
		end
		local item = itemShown()
]====]
return "WL_Binder part 5/6: " .. #v.Value
