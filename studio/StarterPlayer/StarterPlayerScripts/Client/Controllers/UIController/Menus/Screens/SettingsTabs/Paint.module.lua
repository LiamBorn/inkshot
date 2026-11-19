--!strict
--[[
	SettingsTabs.Paint — the NewInkShot Settings screen's frame: every moving part written from the screen's clock (a pure
	function of time, so a frozen clock renders any moment exactly; nothing steps while the screen is idle).
	Paint.install(SettingsTabs) adds _render(t) -> busy and _releaseAll(). The numbers are SettingsTabsMotion's (PLAN §5):
	M1 open · M2 tab switch (plates, labels, pop, rows out / in, the info header swap, the CROSSHAIR preview) · M3 / M4 / M5
	hovers and presses · M11 scroll + the thumb (★ D17) · M12 close · M15 the foot plates. Owner: the build's binder helper.
]]

local Menus = script.Parent.Parent.Parent
local QuitModel = require(Menus.Model.QuitModel)
local Util = require(script.Parent.Util)

local Paint = {}

function Paint.install(S: any)
	local function hoverScale(M: any, a: any, t: number): number
		return 1 + ((M.T.Hover.Peak or 1.05) - 1) * Util.animGet(M, a, t)
	end

	function S._render(self: any, t: number): boolean
		local M = self.M
		local C = M.C
		local O = M.T.Open
		local busy = false
		local opened = self._openAt ~= math.huge and self._phase ~= "closed"
		local e = if opened then t - self._openAt else -1
		local function op(spec: any, index: number?): number
			if not opened then
				return 0
			end
			return M.at(spec, e, index)
		end
		if self._phase == "opening" then
			busy = true
			if opened and e > self:_openEnd() then
				self._phase = "open"
			end
		end
		-- M12 close: the window fades and shrinks after the rows fold
		local closeA, closeScale, c = 1, 1, nil
		if self._phase == "closing" then
			local CW = M.T.Close.Window
			c = t - self._closeAt
			local w = M.ease(CW, (c - (CW.Delay or 0)) / CW.Time)
			closeA = 1 - w
			closeScale = 1 - (1 - (CW.To or 0.985)) * w
			busy = true
		end
		self._fit.Scale = self._L.Scale * closeScale

		-- E1 the squares, D9 the status line
		Util.apply(self._gSquares, (if opened then M.ease(O.Squares, e / O.Squares.Time) else 0) * closeA)
		Util.apply(self._gStatus, op(O.Status) * closeA)

		-- the tabs (M1 drop-in, M2 swap + pop, M4 hover, M5 press)
		local visible = self:_visibleTabs()
		for vi, index in visible do
			local tab = self._tabs[index]
			local box = tab.Box
			local slide = (O.TabSlide.From or -26) * (1 - op(O.TabSlide, vi))
			tab.Button.Position = UDim2.fromOffset(box.x + box.w / 2, box.y + box.h / 2 + slide)
			local sel = Util.animGet(M, tab.Sel, t)
			busy = busy or Util.animBusy(tab.Sel, t)
			if tab.Plate ~= nil then
				tab.Plate.ImageColor3 = C.TabOff:Lerp(C.TabOn, sel)
				Util.writeBase(tab.Group, tab.Plate, "ImageTransparency", (1 - C.TabOffAlpha) * (1 - sel))
			end
			if tab.Shadow ~= nil then
				Util.writeBase(tab.Group, tab.Shadow, "ImageTransparency", 1 - (1 - (tab.ShadowBase or 0)) * sel)
			end
			if tab.Front ~= nil then
				tab.Front.TextColor3 = C.TabLabelOff:Lerp(C.TabLabelOn, sel)
			end
			if tab.LabelShadow ~= nil then
				Util.writeBase(tab.Group, tab.LabelShadow, "TextTransparency", 1 - (1 - (tab.LabelShadowBase or 0.2)) * (1 - sel))
			end
			tab.Scale.Scale = Util.pop(M, tab.PopAt, M.T.Tab.Pop, t) * hoverScale(M, tab.Hover, t) * Util.pressScale(M, tab.Press, t)
			busy = busy or t - tab.PopAt < M.T.Tab.Pop.Time or Util.animBusy(tab.Hover, t) or Util.pressBusy(M, tab.Press, t)
			Util.apply(tab.Group, op(O.TabFade, vi) * closeA)
		end
		Util.apply(self._gGlyphs, op(O.TabFade, 1) * closeA)

		-- the panels: fade + UIScale 0.97 -> 1 with the pivot at the top
		local from = O.PanelScale.From or 0.97
		local ps = from + (1 - from) * op(O.PanelScale)
		for part, scale in { [self._list] = self._listScale, [self._info] = self._infoScale } do
			local b = self._panelBoxes and self._panelBoxes[part]
			if b ~= nil then
				scale.Scale = ps
				part.Position = UDim2.fromOffset(b.x + b.w / 2, b.y + b.h / 2 - (1 - ps) * b.h / 2)
			end
		end
		if self._divider ~= nil and self._dividerScale ~= nil and self._panelBoxes ~= nil then
			local b = self._panelBoxes[self._divider]
			if b ~= nil then
				self._dividerScale.Scale = ps
				self._divider.Position = UDim2.fromOffset(b.x + b.w / 2, b.y + b.h / 2 - (1 - ps) * b.h / 2)
			end
		end
		Util.apply(self._gPanels, op(O.PanelFade) * closeA)

		-- the info header (M1, the M2 / M3 swap) and the CROSSHAIR preview
		local st = self._infoState
		local sa, sy = 1, 0
		local se = t - st.SwapAt
		if se >= 0 and se < 0.6 then
			local out = M.T.Tab.InfoOut
			if se < out.Time then
				local q = M.ease(out, se / out.Time)
				sa, sy = 1 - q, (out.To or -8) * q
			else
				if st.Pending then
					st.Pending = false
					self:_writeInfo(st.Next)
					st.Shift = self:_headerShift()
				end
				sa = M.at(M.T.Tab.InfoFade, se)
				sy = (M.T.Tab.InfoSlide.From or 10) * (1 - M.at(M.T.Tab.InfoSlide, se))
			end
			busy = true
		elseif st.Pending then
			st.Pending = false
			self:_writeInfo(st.Next)
			st.Shift = self:_headerShift()
		end
		if st.Shift == nil then
			st.Shift = self:_headerShift()
		end
		local hy = (O.InfoSlide.From or -10) * (1 - op(O.InfoSlide))
		for part, b in self._headBoxes do
			part.Position = UDim2.fromOffset(b.x + b.w / 2, b.y + b.h / 2 + hy + sy + st.Shift)
		end
		Util.apply(self._gHead, op(O.InfoFade) * sa * closeA)
		if self._preview ~= nil then
			local pv = Util.animGet(M, self._previewA, t)
			busy = busy or Util.animBusy(self._previewA, t)
			self._preview.Visible = pv > 0.001
			Util.apply(self._gPreview, pv * op(O.PanelFade) * closeA)
		end

		-- the rows: the open page (M1 / M2 entrance, M12 fold), the page leaving (M2), the rest hidden
		local current = self:_page()
		local viewH = self._viewH or 692.2
		local G = S.List
		for _, page in self._pages do
			if page == current then
				local scroll = Util.animGet(M, page.Scroll, t)
				busy = busy or Util.animBusy(page.Scroll, t)
				local vis = 0
				for _, v in page.Rows do
					local top = v.Y - scroll
					local onScreen = top + v.H > 0 and top < viewH
					if onScreen then
						vis += 1
					end
					local idx = if onScreen then vis else vis + 1
					local a, dy = 1, 0
					if page.EnterMode == "Open" then
						a = op(O.RowFade, idx)
						dy = (O.RowSlide.From or -16) * (1 - op(O.RowSlide, idx))
					elseif page.EnterMode == "Tab" then
						local s = t - page.EnterAt
						local T2 = M.T.Tab
						a = M.at(T2.NewRowFade, s, idx)
						dy = (T2.NewRowSlide.From or 16) * (1 - M.at(T2.NewRowSlide, s, idx))
						busy = busy or s < 1
					end
					if c ~= nil then
						local RF = M.T.Close.RowFold
						if (v.Fold or -1) >= 0 then
							local f = M.ease(RF, (c - v.Fold * (RF.Stagger or 0.022)) / RF.Time)
							a *= 1 - f
							dy += (RF.To or -12) * f
						else
							a = 0
						end
					end
					v.Gui.Visible = top + v.H > -80 and top < viewH + 80
					v.Gui.Position = UDim2.fromOffset(G.X + G.RowW / 2, top + v.H / 2 + dy)
					Util.apply(v.Group, a * closeA)
					if v.Gui.Visible then
						busy = v:Render(t) or busy
					end
				end
				-- the thumb, only when the tab is longer than the panel (★ D17)
				local thumb = self._thumb
				if thumb ~= nil then
					if page.Max > 0.5 then
						local th = math.max(40, viewH * viewH / page.Content)
						local ty = (scroll / page.Max) * (viewH - th)
						local tb = Util.boxOf(thumb)
						thumb.Visible = true
						Util.place(thumb, tb.x, ty, tb.w, th)
					else
						thumb.Visible = false
					end
				end
			elseif page.LeaveAt ~= nil then
				local OR = M.T.Tab.OldRows
				local s = t - page.LeaveAt
				local q = M.ease(OR, s / OR.Time)
				local scroll = Util.animGet(M, page.Scroll, t)
				for _, v in page.Rows do
					local top = v.Y - scroll
					v.Gui.Position = UDim2.fromOffset(G.X + G.RowW / 2, top + v.H / 2 + (OR.To or -12) * q)
					Util.apply(v.Group, (1 - q) * closeA)
					v.Gui.Visible = s < OR.Time and top + v.H > -80 and top < viewH + 80
				end
				if s >= OR.Time then
					page.LeaveAt = nil
				end
				busy = true
			else
				for _, v in page.Rows do
					v.Gui.Visible = false
				end
			end
		end

		-- the X (M1 pop, M5 hover / press)
		local CB = self._closeB
		local cf = O.ClosePop.From or 0.9
		CB.Scale.Scale = (cf + (1 - cf) * op(O.ClosePop)) * hoverScale(M, CB.Hover, t) * Util.pressScale(M, CB.Press, t)
		busy = busy or Util.animBusy(CB.Hover, t) or Util.pressBusy(M, CB.Press, t)
		Util.apply(CB.Group, op(O.CloseFade) * closeA)

		-- the foot plates (M15)
		local ff = O.FootPop.From or 0.9
		local footIn = ff + (1 - ff) * op(O.FootPop)
		for _, foot in self._feet do
			local show = Util.animGet(M, foot.ShowA, t)
			busy = busy or Util.animBusy(foot.ShowA, t)
			foot.Button.Visible = foot.Shown or show > 0.001
			if foot.Button.Visible then
				local armed = Util.animGet(M, foot.Armed, t)
				busy = busy or Util.animBusy(foot.Armed, t) or Util.animBusy(foot.Hover, t) or Util.pressBusy(M, foot.Press, t)
				if foot.Face ~= nil and (foot.Face:IsA("ImageLabel") or foot.Face:IsA("ImageButton")) then
					foot.Face.ImageColor3 = C.Face:Lerp(C.Sure, armed)
				end
				foot.Scale.Scale = footIn * math.max(0, show) * hoverScale(M, foot.Hover, t) * Util.pressScale(M, foot.Press, t)
				local R = M.T.Rebind.Shake
				local q = (t - foot.ShakeAt) / R.Time
				local dx = 0
				if q > 0 and q < 1 then
					dx = math.sin(q * math.pi * 2 * (R.Swings or 3)) * (R.Amplitude or 7) * (1 - q)
					busy = true
				end
				foot.Box = foot.Box or Util.boxOf(foot.Button)
				foot.Button.Position = UDim2.fromOffset(foot.Box.x + foot.Box.w / 2 + dx, foot.Box.y + foot.Box.h / 2)
				Util.apply(foot.Group, op(O.FootFade) * math.clamp(show, 0, 1) * closeA)
			end
		end

		-- the pad hint line
		if self._hints.Visible then
			Util.apply(self._gHints, op(O.FootFade) * closeA)
		end

		-- the pop-out
		local popup = self._popup
		if popup ~= nil then
			busy = popup:Render(t) or busy
			if popup.Closed then
				self._popup = nil
				self._popupRow = nil
			end
		end

		-- LOBBY's timers (LEAVE? runs out, a request gets no answer, a refusal's shake)
		if QuitModel.stepLeave(self._leave, t) then
			self:_lobbyChanged(t)
		end
		if self._leave.Stage ~= "Idle" then
			busy = true
		end
		return busy
	end

	-- CROSSHAIR: the info header sits under the preview box
	function S._headerShift(self: any): number
		local tab = self._tabs[self._tabIndex]
		return if tab ~= nil and tab.Id == "Crosshair" and self._preview ~= nil then S.HeaderPreviewDy else 0
	end

	function S._releaseAll(self: any)
		for _, g in { self._gSquares, self._gStatus, self._gPanels, self._gHead, self._gPreview, self._gHints, self._gGlyphs, self._closeB.Group } do
			Util.release(g)
		end
		for _, tab in self._tabs do
			Util.release(tab.Group)
		end
		for _, foot in self._feet do
			Util.release(foot.Group)
		end
		for _, page in self._pages do
			for _, v in page.Rows do
				Util.release(v.Group)
			end
		end
	end
end

return Paint
