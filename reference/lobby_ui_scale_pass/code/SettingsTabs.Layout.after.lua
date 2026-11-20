--!strict
--[[
	SettingsTabs.Layout — the NewInkShot Settings screen's devices (PLAN §6), pages, tabs, info panel, scrolling, pop-outs and
	foot plates. Layout.install(SettingsTabs) adds these methods to the screen class:
	  _computeLayout / _relayout(force)   PC ×min(W/1920, H/1080) · TV ×0.92 · tablet 96 % · phone ×0.95 with the X beside the
	                                      tabs and the panels to the bottom; no KEYBINDS tab and no status line on touch
	  _page / _buildPage / _destroyPages / _visibleTabs / _firstRow / _viewOf / _chain / _openEnd / _markFold
	  _selectTab (M2) / _setInfo (M2 / M3 header swap) / _focusRow (M3 / M14) / _onSelection (pad focus)
	  _scrollTo / _scrollBy / _scrollIntoView / _dragScroll / _dragRelease (M11)
	  _openDrop / _openPalette (M9 / M13) / _pressClose (M5) / _syncReset / _resetPress / _syncLobby / _lobbyChanged / _lobbyPress (M15)
	Owner: the build's binder helper (2026-11-18).
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")

local Menus = script.Parent.Parent.Parent
local Kit = require(Menus.Kit)
local QuitModel = require(Menus.Model.QuitModel)
local TabsLayout = require(Menus.Model.TabsLayout)
local Util = require(script.Parent.Util)
local Rows = require(script.Parent.Rows)
local Popup = require(script.Parent.Popup)

local Layout = {}

-- the screen's sound cues (App.Cue), quietly
local function cue(self: any, name: string)
	local app = self._app
	if app ~= nil and type(app.Cue) == "function" then
		pcall(app.Cue, name)
	end
end

local PROTO_NAMES = { Slider = "SliderRow", Toggle = "ToggleRow", Drop = "DropRow", Key = "KeyRow", Swatch = "SwatchRow" }
local LOBBY_SWITCH, LOBBY_CONFIRM = "LobbyButton", "LobbyConfirm"

function Layout.install(S: any)
	----------------------------------------------------------------------------------------------- devices
	function S._screenSize(self: any): Vector2
		local o = self._viewOverride
		if o ~= nil then
			return Vector2.new(o[1], o[2])
		end
		local size = self._screen.AbsoluteSize
		if size.X < 2 or size.Y < 2 then
			return Vector2.new(1920, 1080)
		end
		return size
	end

	-- (2026-11-20, lobby UI scale pass) Roblox's own top-bar buttons in this gui's px: (their right edge, the band's height),
	-- or nil. They take the band above GuiService.TopbarInset.Max.Y left of TopbarInset.Min.X (208 x 58 measured on PC).
	-- The gui attribute TopbarBand (a Vector2, same meaning) stands in for them in specs / previews (Edit has no top bar).
	function S._topBand(self: any): Vector2?
		local o = self.Gui:GetAttribute("TopbarBand")
		if typeof(o) == "Vector2" then
			return if o.Y > 0 then o else nil
		end
		local ok, inset = pcall(function(): Rect
			return GuiService.TopbarInset
		end)
		if not ok or inset.Max.Y <= 0 then
			return nil
		end
		return Vector2.new(inset.Min.X - self._screen.AbsolutePosition.X, inset.Max.Y)
	end

	function S._computeLayout(self: any): any
		local app = self._app
		local device = self._deviceOverride
		if device == nil then
			local ok, d = pcall(function(): any
				return app.GetDevice()
			end)
			device = if ok and type(d) == "string" then d else "KeyboardMouse"
		end
		local tenFoot = self._tenFootOverride
		if tenFoot == nil then
			tenFoot = GuiService:IsTenFootInterface()
		end
		local size = self:_screenSize()
		local W = S.Window
		local touch = device == "Touch"
		local phone = touch and size.Y < S.PhonePt
		local mode = if phone then "Phone" elseif touch then "Tablet" elseif tenFoot then "TV" else "Board"
		local k
		if mode == "Phone" then
			k = math.min(S.PhoneScale / S.PhoneK, S.PhoneScale * size.X / S.PhoneContentW)
		elseif mode == "Tablet" then
			k = math.min(S.TabletFill * size.X / W.W, S.TabletFill * size.Y / W.H)
		else
			k = math.min(size.X / 1920, size.Y / 1080) * (if mode == "TV" then S.TvScale else 1)
		end
		return { Device = device, TenFoot = tenFoot == true, Mode = mode, Phone = phone, Touch = touch, Scale = k, W = size.X, H = size.Y,
			Key = device .. "|" .. tostring(phone) }
	end

	function S._relayout(self: any, force: boolean?)
		local L = self:_computeLayout()
		local old = self._L
		self._L = L
		if self._phase ~= "closing" then
			self._fit.Scale = L.Scale
		end
		if self._auth == nil then
			self._auth = {}
			for _, part in { self._tabsFrame, self._close, self._list, self._rows, self._divider, self._info, self._infoPanel, self._listPanel, self._thumb, self._foot } do
				if part ~= nil then
					self._auth[part] = Util.boxOf(part)
				end
			end
			for _, tab in self._tabs do
				self._auth[tab.Button] = Util.boxOf(tab.Button)
			end
		end
		local A = self._auth
		local phone = L.Mode == "Phone"
		-- the tab bar: KEYBINDS leaves on touch (★ D15), the others close up into the first slots
		local slots = {}
		for _, tab in self._tabs do
			table.insert(slots, A[tab.Button])
		end
		local visible = self:_visibleTabs()
		for i, tab in self._tabs do
			tab.Shown = table.find(visible, i) ~= nil
			tab.Button.Visible = tab.Shown
		end
		for slot, index in visible do
			local tab = self._tabs[index]
			local a, s = A[tab.Button], slots[slot]
			Util.place(tab.Button, s.x, a.y, a.w, a.h)
			tab.Box = Util.boxOf(tab.Button)
		end
		if not table.find(visible, self._tabIndex) then
			self._tabIndex = visible[1] -- KEYBINDS left (touch): the first tab, selected at once
			for i, tab in self._tabs do
				Util.animSet(tab.Sel, if i == self._tabIndex then 1 else 0)
			end
			Util.animSet(self._previewA, if self._tabs[self._tabIndex].Id == "Crosshair" then 1 else 0)
			if self._infoState ~= nil then
				self._infoState.Row = nil
			end
		end
		-- phone: the tabs at the top, the X beside them, the panels down to the bottom
		local tb = A[self._tabsFrame]
		local cb = A[self._close]
		local lastTab = self._tabs[visible[#visible]]
		local tabsRight = tb.x + lastTab.Box.x + lastTab.Box.w
		local dy = if phone then -tb.y else 0
		Util.place(self._tabsFrame, tb.x, tb.y + dy, tb.w, tb.h)
		if phone then
			Util.place(self._close, tabsRight + 14, tb.y + dy + tb.h / 2 - cb.h / 2, cb.w, cb.h)
		else
			Util.place(self._close, cb.x, cb.y, cb.w, cb.h)
		end
		-- phone: the window hangs from the top (the tabs 6 px down), the panels end 6 px above the screen's bottom and scroll
		local la = A[self._list]
		local extra = 0
		if phone then
			local edge = S.PhoneEdge
			-- (2026-11-20, lobby UI scale pass S1 / S2) the window's top clears Roblox's top-bar buttons (they sat over
			-- the first tabs and took their taps) and the X's rim (it stands taller than the tab row); the panels still
			-- end PhoneEdge above the bottom
			local top = math.max(edge, (cb.h - tb.h) / 2 * L.Scale + 2)
			local band = self:_topBand()
			if band ~= nil and band.X > 0 then
				top = math.max(top, band.Y + (S.TopBarGap or 4))
			end
			self._phoneTop = top
			-- (S4) centre what a phone shows (the tabs + X, the list and the info panel; touch has no KEYBINDS tab), not
			-- the whole 1149-px window: it sat ~78 design px left of centre
			local ia = A[self._info]
			local left = math.min(tb.x, la.x)
			local right = math.max(if ia ~= nil then ia.x + ia.w else la.x + la.w, tabsRight + 14 + cb.w)
			local cx = (S.Window.W / 2 - (left + right) / 2) * L.Scale
			self._window.Position = UDim2.new(0.5, cx, 0, top + S.Window.H * L.Scale / 2)
			extra = (L.H - top - edge) / L.Scale - (la.y + dy + la.h)
		else
			self._window.Position = UDim2.fromScale(0.5, 0.5)
		end
		for _, part in { self._list, self._divider, self._info } do
			if part ~= nil then
				local a = A[part]
				Util.place(part, a.x, a.y + dy, a.w, a.h + extra)
			end
		end
		for _, part in { self._listPanel, self._rows, self._thumb, self._infoPanel } do
			if part ~= nil then
				local a = A[part]
				Util.place(part, a.x, a.y, a.w, a.h + extra)
			end
		end
		if self._foot ~= nil then
			local a = A[self._foot]
			Util.place(self._foot, a.x, a.y + extra, a.w, a.h)
		end
		local lb = Util.boxOf(self._list)
		Util.place(self._popupLayer, 0, 0, lb.w, lb.h)
		self._panelBoxes = {}
		for _, part in { self._list, self._divider, self._info } do
			if part ~= nil then
				self._panelBoxes[part] = Util.boxOf(part)
			end
		end
		for _, foot in self._feet do
			foot.Box = nil
		end
		self._viewH = Util.boxOf(self._rows).h
		-- the status line: PC / console only (D9)
		if self._status ~= nil then
			self._status.Visible = not L.Touch
			-- (2026-11-20, lobby UI scale pass S5) wider than 16:9 the status line keeps the SCREEN's top-right corner (where
			-- the lobby's own sits) instead of the 16:9 board's: it floated ~20 % in from the edge at 3440 x 1440
			local home = self._statusHome
			if home == nil then
				home = self._status.Position
				self._statusHome = home
			end
			local wide = if L.H > 0 then (L.W / L.H) / (16 / 9) else 1
			self._status.Position = if wide > 1.001 then home + UDim2.fromScale((wide - 1) / 2, 0) else home
		end
		-- the pad's glyphs and hint line
		local pad = L.Device == "Gamepad"
		self._glyphLB.Visible, self._glyphRB.Visible = pad, pad
		local tabsY = tb.y + dy + tb.h / 2
		self._glyphLB.Position = UDim2.fromOffset(tb.x - 32, tabsY)
		self._glyphRB.Position = UDim2.fromOffset(tabsRight + 32, tabsY)
		if phone then
			self._glyphRB.Position = UDim2.fromOffset(tabsRight + 14 + cb.w + 32, tabsY)
		end
		self._hints.Visible = pad
		self:_layoutHints()
		-- pages follow the device (the rows a device lists differ)
		if force or old == nil or old.Key ~= L.Key then
			self:_destroyPages()
		end
		for _, page in self._pages do
			page.Max = math.max(0, page.Content - self._viewH)
			for _, v in page.Rows do
				v:SetDevice(L.Device, phone)
			end
		end
		self:_page()
		self:_chain()
		if self._phase ~= "closed" then
			self:_render(self:_now())
		end
	end

	function S._layoutHints(self: any)
		local parts = self._hintParts
		local shown = { "A", "B" }
		if self._feet.ResetTab ~= nil and self._feet.ResetTab.Shown then
			table.insert(shown, "X")
		end
		if self._feet.Lobby ~= nil and self._feet.Lobby.Shown then
			table.insert(shown, "Y")
		end
		local total = 0
		for _, name in shown do
			total += parts[name].Width
		end
		local lb = Util.boxOf(self._list)
		local x = S.Window.W / 2 - total / 2
		local y = lb.y + lb.h + 14
		for name, p in parts do
			p.Holder.Visible = table.find(shown, name) ~= nil
		end
		for _, name in shown do
			local p = parts[name]
			Util.place(p.Holder, x, y, p.Width, 36)
			x += p.Width
		end
	end

	function S._visibleTabs(self: any): { number }
		local list = {}
		local device = if self._L ~= nil then self._L.Device else "KeyboardMouse"
		for i, tab in self._tabs do
			if not (tab.Id == "Keybinds" and device == "Touch") then
				table.insert(list, i)
			end
		end
		return list
	end

	----------------------------------------------------------------------------------------------- pages
	function S._destroyPages(self: any)
		for _, page in self._pages do
			for _, v in page.Rows do
				v:Destroy()
			end
		end
		table.clear(self._pages)
		self._hoverRow, self._focus = nil, nil
		if self._infoState ~= nil then
			self._infoState.Row = nil
		end
	end

	function S._buildPage(self: any, index: number): any
		local tab = self._tabs[index]
		local L = self._L
		local ctx = self:_ctx()
		local rows = TabsLayout.rows(tab.Id, L.Device)
		local page = { Index = index, Id = tab.Id, Rows = {}, Content = 0, Max = 0, Scroll = Util.anim(0, self.M.T.Scroll),
			EnterMode = "Rest", EnterAt = -1e9, LeaveAt = nil }
		local G = S.List
		local y = G.Top
		for _, row in rows do
			local proto = self._protos[PROTO_NAMES[row.Kind]]
			if proto == nil then
				continue
			end
			local gui = proto:Clone() :: Frame
			gui:SetAttribute("SettingsTabsRuntime", true)
			local view = Rows.new(gui, row, ctx)
			local outline = self._protos[if view.H > 90 then "Outline108" else "Outline73"]
			if outline ~= nil then
				view:SetOutlineArt(outline:Clone())
			end
			view:SetDevice(L.Device, L.Phone)
			view.Y = y
			Util.place(gui, G.X, y, G.RowW, view.H)
			gui.Parent = self._rows
			table.insert(page.Rows, view)
			y += view.H + G.Gap
		end
		page.Content = if #page.Rows > 0 then y - G.Gap + G.Bottom else 0
		page.Max = math.max(0, page.Content - (self._viewH or 692.2))
		self._pages[index] = page
		return page
	end

	function S._page(self: any, index: number?): any
		local i = index or self._tabIndex
		return self._pages[i] or self:_buildPage(i)
	end

	function S._firstRow(self: any): any
		local page = self:_page()
		return if page ~= nil then page.Rows[1] else nil
	end

	function S._viewOf(self: any, object: Instance?): any
		if object == nil then
			return nil
		end
		local page = self:_page()
		if page == nil then
			return nil
		end
		for _, v in page.Rows do
			if object == v.Hit or object:IsDescendantOf(v.Gui) then
				return v
			end
		end
		return nil
	end

	-- pad navigation: ▲▼ along the rows that take the focus; the first row ▲ goes to its tab
	function S._chain(self: any)
		local page = self:_page()
		if page == nil then
			return
		end
		local list = {}
		for _, v in page.Rows do
			if v.Hit.Selectable then
				table.insert(list, v.Hit)
			end
		end
		Kit.chain(list, false, false)
		local tab = self._tabs[self._tabIndex]
		if list[1] ~= nil and tab ~= nil then
			list[1].NextSelectionUp = tab.Button
			tab.Button.NextSelectionDown = list[1]
		end
	end

	-- when the M1 open is over (the last row in, the X and the foot)
	function S._openEnd(self: any): number
		local O = self.M.T.Open
		local page = self:_page()
		local n = math.min(if page ~= nil then #page.Rows else 0, 9)
		local rows = (O.RowSlide.Delay or 0) + (O.RowSlide.Stagger or 0) * math.max(0, n - 1) + O.RowSlide.Time
		return math.max(rows, (O.ClosePop.Delay or 0) + O.ClosePop.Time, (O.FootPop.Delay or 0) + O.FootPop.Time) + 0.02
	end

	-- M12: the rows on screen fold bottom-first (22 ms apart); the hidden ones go at once
	function S._markFold(self: any)
		local page = self:_page()
		if page == nil then
			return
		end
		local scroll = Util.animGet(self.M, page.Scroll, self:_now())
		local onScreen = {}
		for _, v in page.Rows do
			v.Fold = -1
			local top = v.Y - scroll
			if top + v.H > 0 and top < self._viewH then
				table.insert(onScreen, v)
			end
		end
		for i = #onScreen, 1, -1 do
			onScreen[i].Fold = #onScreen - i
		end
	end

	----------------------------------------------------------------------------------------------- M2 tabs
	function S._selectTab(self: any, index: number, pressed: boolean?)
		if self:_capturing() or not self._tabs[index] or not self._tabs[index].Shown then
			return
		end
		local t = self:_now()
		local M = self.M
		local tab = self._tabs[index]
		if pressed then
			Util.tap(M, tab.Press, t)
		end
		if index == self._tabIndex then
			self:_wake(t + 0.3)
			return
		end
		if self._popup ~= nil then
			self._popup:Destroy()
			self._popup = nil
			self:_bindBack(false)
		end
		local old = self:_page()
		if old ~= nil then
			old.LeaveAt = t
			old.EnterMode = "Rest"
			for _, v in old.Rows do
				v:SetOutline(false)
			end
		end
		self._tabIndex = index
		for i, other in self._tabs do
			Util.animTo(M, other.Sel, if i == index then 1 else 0, t, M.T.Tab.Swap)
		end
		tab.PopAt = t
		local page = self:_page()
		page.EnterMode = "Tab"
		page.EnterAt = t
		page.LeaveAt = nil
		Util.animSet(page.Scroll, 0) -- the list starts at the top
		for _, v in page.Rows do
			v:Refresh(true)
			Util.animSet(v.OutlineA, 0)
		end
		self._hoverRow, self._focus = nil, nil
		Util.animTo(M, self._previewA, if tab.Id == "Crosshair" then 1 else 0, t, M.T.Tab.Preview)
		self:_setInfo(page.Rows[1], false)
		self:_syncReset(true)
		self:_chain()
		cue(self, "Tab")
		if self._L.Device == "Gamepad" then
			task.delay(M.T.Tab.NewRowSlide.Delay or 0.09, function()
				if self._tabIndex == index and self._phase ~= "closed" then
					local first = self:DefaultFocus()
					pcall(Kit.select, first)
					self:_onSelection()
				end
			end)
		end
		self:_wake(t + 0.9)
	end

	----------------------------------------------------------------------------------------------- the info panel
	-- the header shows `view` (its title and description); a change swaps it (out 0.09 s, in 0.17 / 0.23 s)
	function S._setInfo(self: any, view: any, instant: boolean)
		local st = self._infoState
		if view == st.Row and not instant then
			return
		end
		local t = self:_now()
		if instant then
			st.Row, st.Next, st.SwapAt = view, nil, -1e9
			self:_writeInfo(view)
			return
		end
		st.Next = view
		st.Pending = true
		st.SwapAt = t
		st.Row = view
		self:_wake(t + 0.45)
	end

	function S._writeInfo(self: any, view: any)
		local title = if view ~= nil then view.Row.Info.Title else ""
		local text = if view ~= nil then string.gsub(view.Row.Info.Text, "\n", " ") else ""
		Util.setText(self._infoTitle, title)
		Util.setText(self._description, text)
	end

	-- M3 / M14: the row shows the outline and the info panel follows it
	function S._focusRow(self: any, view: any, via: string)
		if view == nil then
			return
		end
		local prev = self._focus
		if prev ~= nil and prev ~= view and prev ~= self._hoverRow then
			prev:SetOutline(false)
		end
		self._focus = view
		view:SetOutline(true, via == "Pad")
		self:_setInfo(view, false)
		if via == "Pad" then
			self:_scrollIntoView(view)
		end
	end

	function S._onSelection(self: any)
		local selected = GuiService.SelectedObject
		local view = self:_viewOf(selected)
		if view ~= nil and view ~= self._focus then
			self:_focusRow(view, "Pad")
		elseif view == nil and self._focus ~= nil and self._L.Device == "Gamepad" then
			self._focus:SetOutline(false)
			self._focus = nil
		end
	end

	----------------------------------------------------------------------------------------------- M11 scroll
	function S._scrollTo(self: any, target: number, instant: boolean?)
		local page = self:_page()
		if page == nil then
			return
		end
		local y = math.clamp(target, 0, page.Max)
		local t = self:_now()
		if instant then
			Util.animSet(page.Scroll, y)
		else
			Util.animTo(self.M, page.Scroll, y, t, self.M.T.Scroll)
		end
		self:_wake(t + self.M.T.Scroll.Time + 0.05)
	end

	function S._scrollBy(self: any, delta: number)
		local page = self:_page()
		if page == nil or page.Max <= 0 then
			return
		end
		self:_scrollTo(page.Scroll.To + delta)
	end

	function S._scrollIntoView(self: any, view: any)
		local page = self:_page()
		if page == nil then
			return
		end
		local margin = self.M.T.Scroll.Margin or 18
		local scroll = page.Scroll.To
		local top, bottom = view.Y - scroll, view.Y + view.H - scroll
		if bottom > self._viewH - 10 then
			self:_scrollTo(view.Y + view.H - (self._viewH - margin))
		elseif top < 6 then
			self:_scrollTo(view.Y - margin)
		end
	end

	-- touch: the list follows the finger, then settles (with a little momentum)
	function S._dragScroll(self: any, position: Vector3 | Vector2)
		local d = self._drag
		local page = self:_page()
		if d == nil or page == nil then
			return
		end
		local k = math.max(self._fit.Scale, 1e-3)
		local delta = (position.Y - d.Y) / k
		d.Moved = math.max(d.Moved, math.abs(delta))
		local now = os.clock()
		local dt = math.max(now - d.At, 1 / 240)
		d.V = (position.Y - d.Last) / k / dt
		d.Last, d.At = position.Y, now
		if d.Moved > 6 then
			Util.animSet(page.Scroll, math.clamp(d.Scroll - delta, 0, page.Max))
			self:_wake(self:_now() + 0.1)
		end
	end

	function S._dragRelease(self: any)
		local d = self._drag
		self._drag = nil
		local page = self:_page()
		if d == nil or page == nil or d.Moved <= 6 then
			return
		end
		self:_scrollTo(page.Scroll.To - math.clamp(d.V, -3000, 3000) * 0.12)
	end

	----------------------------------------------------------------------------------------------- M9 / M13 pop-outs
	local function anchorOf(self: any, view: any, control: GuiObject?): any
		if control == nil then
			return nil
		end
		local page = self:_page()
		local scroll = if page ~= nil then Util.animGet(self.M, page.Scroll, self:_now()) else 0
		local rb = Util.boxOf(self._rows)
		local cb = Util.boxOf(control)
		return { x = rb.x + S.List.X + cb.x, y = rb.y + view.Y - scroll + cb.y, w = cb.w, h = cb.h, Bottom = rb.y + rb.h }
	end

	local function popupCtx(self: any, onPick: (number) -> (), onClose: (boolean) -> ()): any
		return {
			M = self.M,
			Now = function(): number
				return self:_now()
			end,
			Wake = function(u: number)
				self:_wake(u)
			end,
			OnPick = onPick,
			OnClose = function(picked: boolean)
				self:_bindBack(false)
				onClose(picked)
			end,
		}
	end

	function S._openDrop(self: any, view: any)
		if self._popup ~= nil then
			local same = self._popupRow == view
			self._popup:Close(false)
			if same then
				return
			end
		end
		local k = view._k
		local anchor = anchorOf(self, view, k.Dropdown)
		if anchor == nil then
			return
		end
		anchor.Art = k.Box
		anchor.Shadow = k.Shadow
		local labels = {}
		for _, option in view.Row.Options or {} do
			table.insert(labels, option.Label)
		end
		local current = TabsLayout.optionIndex(view.Row, view:_value()) or 1
		local popup = Popup.dropdown(self._popupLayer, anchor, labels, current, popupCtx(self, function(i: number)
			task.delay(self.M.T.Dropdown.Fold.Delay or 0.09, function()
				view:Choose(i)
			end)
		end, function(_picked: boolean)
			view:ArrowOpen(false)
			if self._L.Device == "Gamepad" then
				pcall(Kit.select, view.Hit)
			end
		end))
		self._popup, self._popupRow = popup, view
		view:ArrowOpen(true)
		self:_bindBack(true)
		cue(self, "Select")
		if self._L.Device == "Gamepad" then
			pcall(Kit.select, popup.Options[current])
		end
	end

	function S._openPalette(self: any, view: any)
		if self._popup ~= nil then
			local same = self._popupRow == view
			self._popup:Close(false)
			if same then
				return
			end
		end
		local k = view._k
		local anchor = anchorOf(self, view, k.Swatch)
		if anchor == nil then
			return
		end
		local colours = self.M.Swatches
		local now = k.Colour or Color3.new(1, 1, 1)
		local current = 1
		for i, c in colours do
			if math.abs(c.R - now.R) + math.abs(c.G - now.G) + math.abs(c.B - now.B) < 0.02 then
				current = i
			end
		end
		local popup = Popup.palette(self._popupLayer, anchor, colours, current, popupCtx(self, function(i: number)
			local c = colours[i]
			local fields = view.Row.Fields or {}
			view:_set(math.floor(c.R * 255 + 0.5), fields[1])
			view:_set(math.floor(c.G * 255 + 0.5), fields[2])
			view:_set(math.floor(c.B * 255 + 0.5), fields[3])
			view:Refresh(false)
			cue(self, "Select")
		end, function(_picked: boolean)
			if self._L.Device == "Gamepad" then
				pcall(Kit.select, view.Hit)
			end
		end))
		self._popup, self._popupRow = popup, view
		self:_bindBack(true)
		cue(self, "Select")
		if self._L.Device == "Gamepad" then
			pcall(Kit.select, popup.Options[current])
		end
	end

	----------------------------------------------------------------------------------------------- the X
	function S._pressClose(self: any)
		if self:_capturing() then
			return
		end
		local t = self:_now()
		Util.tap(self.M, self._closeB.Press, t)
		self:_wake(t + 0.3)
		cue(self, "Back")
		local back = self._app.Back
		if type(back) == "function" then
			back()
		end
	end

	----------------------------------------------------------------------------------------------- M15 RESET TAB
	function S._dirty(self: any): boolean
		local page = self:_page()
		if page == nil then
			return false
		end
		for _, v in page.Rows do
			if not v:IsDefault() then
				return true
			end
		end
		return false
	end

	local function showFoot(self: any, foot: any, show: boolean, quiet: boolean)
		if foot == nil or foot.Shown == show then
			return
		end
		local t = self:_now()
		foot.Shown = show
		if show then
			foot.Button.Visible = true
		end
		if quiet or self._phase == "closed" then
			Util.animSet(foot.ShowA, if show then 1 else 0)
			foot.Button.Visible = show
		else
			Util.animTo(self.M, foot.ShowA, if show then 1 else 0, t, if show then self.M.T.Foot.In else self.M.T.Foot.Out)
			self:_wake(t + 0.4)
		end
		if not show then
			Util.animSet(foot.Armed, 0)
			foot.ArmedAt = -1e9
			Util.setText(foot.Label, foot.Text)
		end
		self:_layoutHints()
	end

	function S._syncReset(self: any, quiet: boolean?)
		local foot = self._feet.ResetTab
		if foot == nil then
			return
		end
		showFoot(self, foot, self:_dirty(), quiet == true)
	end

	-- the first press arms SURE? for 3 s; the second resets this tab: every control glides back 40 ms apart
	function S._resetPress(self: any)
		local foot = self._feet.ResetTab
		if foot == nil or not foot.Shown or self:_capturing() then
			return
		end
		local t = self:_now()
		local M = self.M
		Util.tap(M, foot.Press, t)
		if t - foot.ArmedAt > (M.T.Foot.Disarm or 3) then
			foot.ArmedAt = t
			Util.animTo(M, foot.Armed, 1, t, M.T.Foot.Arm)
			Util.setText(foot.Label, "SURE?")
			cue(self, "Tick")
			local armedAt = t
			task.delay(M.T.Foot.Disarm or 3, function()
				if foot.ArmedAt == armedAt then
					foot.ArmedAt = -1e9
					Util.animTo(M, foot.Armed, 0, self:_now(), M.T.Foot.Arm)
					Util.setText(foot.Label, foot.Text)
					self:_wake(self:_now() + 0.3)
				end
			end)
		else
			foot.ArmedAt = -1e9
			Util.animTo(M, foot.Armed, 0, t, M.T.Foot.Arm)
			Util.setText(foot.Label, foot.Text)
			local page = self:_page()
			local stagger = M.T.Foot.Stagger or 0.04
			for j, v in page.Rows do
				v:ResetToDefault((j - 1) * stagger)
			end
			cue(self, "Select")
			task.delay(#page.Rows * stagger + 0.45, function()
				self:_syncReset(false)
			end)
		end
		self:_wake(t + 0.5)
	end

	----------------------------------------------------------------------------------------------- M15 LOBBY (★ D11)
	function S._lobbyWanted(self: any): boolean
		if self.Gui:GetAttribute(LOBBY_SWITCH) == false or self._lobbyBlock then
			return false
		end
		local stage = self._leave.Stage
		if self._lobbyForce or stage == "Sending" or stage == "Left" then
			return true
		end
		local can = self._app.CanQuitMatch
		if type(can) ~= "function" then
			return false
		end
		local ok, result = pcall(can)
		return ok and result == true
	end

	function S._syncLobby(self: any, quiet: boolean?)
		local foot = self._feet.Lobby
		if foot == nil then
			return
		end
		local show = self:_lobbyWanted()
		if not show then
			QuitModel.resetLeave(self._leave)
		end
		showFoot(self, foot, show, quiet == true)
	end

	function S._lobbyChanged(self: any, t: number)
		local foot = self._feet.Lobby
		if foot == nil then
			return
		end
		local text, tone = QuitModel.leaveLabel(self._leave)
		Util.setText(foot.Label, text)
		Util.animTo(self.M, foot.Armed, if tone == "Armed" or tone == "Busy" then 1 else 0, t, self.M.T.Foot.Arm)
		if tone == "Refused" and foot.Tone ~= "Refused" then
			foot.ShakeAt = t
		end
		foot.Tone = tone
		self:_syncLobby(false)
		self:_wake(t + 0.45)
	end

	-- LEAVE? first (the gui attribute LobbyConfirm = false: one press leaves); the second press leaves through App.QuitMatch
	function S._lobbyPress(self: any)
		local foot = self._feet.Lobby
		if foot == nil or not foot.Shown or self:_capturing() then
			return
		end
		local t = self:_now()
		Util.tap(self.M, foot.Press, t)
		local app = self._app
		local leave = self._leave
		local action = QuitModel.pressLeave(leave, t, self.Gui:GetAttribute(LOBBY_CONFIRM) ~= false)
		if action == "Arm" then
			cue(self, "Tick")
		elseif action == "Send" then
			local sent, reason = false, "Failed"
			if type(app.QuitMatch) == "function" then
				local ok, went, why = pcall(app.QuitMatch, true)
				if ok then
					sent, reason = went ~= false, why
				end
			end
			if sent then
				cue(self, "Select")
			else
				QuitModel.refuseLeave(leave, reason, t, true)
				cue(self, "Error")
			end
		elseif leave.Stage == "Refused" then
			cue(self, "Error")
		end
		self:_lobbyChanged(t)
	end

	local _ = Players
end

return Layout
