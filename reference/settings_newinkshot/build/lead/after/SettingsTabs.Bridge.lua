--!strict
--[[
	SettingsTabs.Bridge — the Studio DevBridge of the NewInkShot Settings screen (BindableFunction "TabsBridge" in the screen
	clone; specs, Edit previews and the lead's playtest). Bridge.invoke(screen, verb, a, b, c):
	  "Inspect" / "State"           the screen's state (Design, Phase, Tab, TabId, Tabs, Rows, Kinds, Device, Mode, Scale, Scroll,
	                                MaxScroll, Thumb, Info, Preview, Lobby, ResetTab, Stepping, Busy, Focus, Popup, Listening, ...)
	  "Tab" i | id                  switch tab (M2)          "Press" "Close" | "Reset" | "Lobby" | "PadX" | "PadY" | "Tab<n>"
	  "Row" i | id, verb, arg       on the open tab's row:  "Activate" · "Adjust" dir · "Plus" · "Minus" · "Choose" i ·
	                                "Listen" slot · "Captured" keyName · "Unbind" · "Value" · "Text" · "Keys" · "Hover" · "Default"
	  "Pick" i                      pick in the open pop-out  "Popup" -> { Kind, Index }?
	  "Device" d | nil  "TenFoot" b | nil  "Viewport" { W, H } | nil   overrides (re-layout)
	  "Freeze" t | false  "At" s (render s seconds after the open, frozen)  "Step" dt  "Scroll" y, instant?  "Focus" i  "Hover" i
	  "Match" true | false | nil    force LOBBY's "leavable match" (nil = the facade's CanQuitMatch)
	Owner: the build's binder helper (2026-11-18).
]]

local Util = require(script.Parent.Util)
local QuitModel = require(script.Parent.Parent.Parent.Model.QuitModel)

local Bridge = {}

local function rowOf(self: any, which: any): any
	local page = self:_page()
	if page == nil then
		return nil
	end
	if type(which) == "number" then
		return page.Rows[which]
	end
	for _, v in page.Rows do
		if v.Row.Id == which or v.Row.Title == which then
			return v
		end
	end
	return nil
end

local function rerender(self: any)
	if self._frozen ~= nil then
		self:_render(self._frozen)
	end
end

function Bridge.inspect(self: any): { [string]: any }
	local page = self:_page()
	local rows, kinds = {}, {}
	if page ~= nil then
		for _, v in page.Rows do
			table.insert(rows, v.Row.Id)
			table.insert(kinds, v.Kind)
		end
	end
	local tabs = {}
	for _, i in self:_visibleTabs() do
		table.insert(tabs, self._tabs[i].Id)
	end
	local t = self:_now()
	local listening = nil
	if page ~= nil then
		for _, v in page.Rows do
			if v.Kind == "Key" and v:Listening() then
				listening = v.Row.Id
			end
		end
	end
	local function foot(name: string): any
		local f = self._feet[name]
		if f == nil then
			return nil
		end
		return { Shown = f.Shown, Visible = f.Button.Visible, Text = Util.textOf(f.Label), Armed = f.Armed.To > 0.5 }
	end
	local text, tone = QuitModel.leaveLabel(self._leave)
	local lobby = foot("Lobby")
	if lobby ~= nil then
		lobby.Stage, lobby.Tone, lobby.Model = self._leave.Stage, tone, text
	end
	return {
		Design = "Tabs",
		Phase = self._phase,
		Tab = self._tabIndex,
		TabId = self._tabs[self._tabIndex].Id,
		Tabs = tabs,
		Rows = rows,
		Kinds = kinds,
		Device = self._L.Device,
		Mode = self._L.Mode,
		TenFoot = self._L.TenFoot,
		Scale = self._fit.Scale,
		Canvas = { self._L.W, self._L.H },
		Scroll = if page ~= nil then Util.animGet(self.M, page.Scroll, t) else 0,
		ScrollTo = if page ~= nil then page.Scroll.To else 0,
		MaxScroll = if page ~= nil then page.Max else 0,
		Content = if page ~= nil then page.Content else 0,
		Thumb = self._thumb ~= nil and self._thumb.Visible,
		Info = Util.textOf(self._infoTitle),
		InfoText = Util.textOf(self._description),
		Preview = self._preview ~= nil and self._preview.Visible,
		Crosshair = self._crosshair ~= nil,
		Lobby = lobby,
		ResetTab = foot("ResetTab"),
		Dirty = self:_dirty(),
		Stepping = self._heartbeat ~= nil,
		Status = self._statusStep ~= nil,
		Busy = t <= self._busyUntil,
		Focus = if self._focus ~= nil then self._focus.Row.Id else nil,
		Hover = if self._hoverRow ~= nil then self._hoverRow.Row.Id else nil,
		Popup = if self._popup ~= nil and not self._popup.Closed then self._popup.Kind else nil,
		Listening = listening,
		Hints = self._hints.Visible,
		StandIn = self.Gui:GetAttribute("StandIn") == true,
		Motion = self.MotionName,
		Keys = self._keys ~= nil,
		Frozen = self._frozen,
	}
end

function Bridge.invoke(self: any, verb: string, a: any, b: any, c: any): any
	if verb == "Inspect" or verb == "State" then
		return Bridge.inspect(self)
	elseif verb == "Tab" then
		local index = a
		if type(a) == "string" then
			for i, tab in self._tabs do
				if tab.Id == a then
					index = i
				end
			end
		end
		self:_selectTab(index, true)
		rerender(self)
		return self._tabIndex
	elseif verb == "Press" then
		if a == "Close" then
			self:_pressClose()
		elseif a == "Reset" or a == "PadX" then
			self:_resetPress()
		elseif a == "Lobby" or a == "PadY" then
			self:_lobbyPress()
		elseif type(a) == "string" and string.sub(a, 1, 3) == "Tab" then
			self:_selectTab(tonumber(string.sub(a, 4)) or 1, true)
		else
			return false
		end
		rerender(self)
		return true
	elseif verb == "Row" then
		local v = rowOf(self, a)
		if v == nil then
			return nil
		end
		local result: any = true
		if b == "Activate" then
			result = v:Activate()
		elseif b == "Adjust" then
			self:_focusRow(v, "Pad")
			result = v:Adjust(c or 1)
		elseif b == "Plus" or b == "Minus" then
			local dir = if b == "Plus" then 1 else -1
			v:_holdStart(dir)
			v:_holdEnd(dir)
		elseif b == "Choose" then
			v:Choose(c)
		elseif b == "Listen" then
			v:_listen(c or 1)
		elseif b == "Captured" then
			v:_captured(c)
		elseif b == "Unbind" then
			v:_unbind()
		elseif b == "Value" then
			result = v:_value()
		elseif b == "Text" then
			local k = v._k
			result = Util.textOf(k.Value)
		elseif b == "Keys" then
			result = { v._k.Shown and v._k.Shown[1], v._k.Shown and v._k.Shown[2] }
		elseif b == "Hover" then
			self._hoverRow = v
			v:SetOutline(true)
			self:_setInfo(v, false)
		elseif b == "Default" then
			result = v:IsDefault()
		else
			return nil
		end
		rerender(self)
		return result
	elseif verb == "Pick" then
		if self._popup ~= nil then
			self._popup:Pick(a)
			rerender(self)
			return true
		end
		return false
	elseif verb == "Popup" then
		local p = self._popup
		return if p ~= nil and not p.Closed then { Kind = p.Kind, Index = p.Index } else nil
	elseif verb == "Device" then
		self._deviceOverride = a
		self:_relayout(false)
		return self._L.Mode
	elseif verb == "TenFoot" then
		self._tenFootOverride = a
		self:_relayout(false)
		return self._L.Scale
	elseif verb == "Viewport" then
		self._viewOverride = a
		self:_relayout(false)
		return { self._L.W, self._L.H, self._L.Scale }
	elseif verb == "Freeze" then
		if a == false then
			-- (lead, 2026-11-19) continue from the frozen moment: Studio's os.clock() can be far from the frozen time base
			self._clockShift = (self._frozen or self:_now()) - os.clock()
			self._frozen = nil
			self:_wake(self:_now() + 0.5)
		else
			self._frozen = if type(a) == "number" then a else self:_now()
			self:_stopStepping()
			self:_render(self._frozen)
		end
		return self._frozen
	elseif verb == "At" then
		local base = if self._openAt ~= math.huge then self._openAt else self:_now()
		self._frozen = base + (a or 0)
		self:_stopStepping()
		self:_render(self._frozen)
		return self._frozen
	elseif verb == "Step" then
		local t = (self._frozen or self:_now()) + (a or 1 / 60)
		self._frozen = t
		self:_render(t)
		return t
	elseif verb == "Scroll" then
		self:_scrollTo(a or 0, b == true)
		rerender(self)
		return self:_page().Scroll.To
	elseif verb == "Focus" then
		local v = rowOf(self, a)
		if v ~= nil then
			self:_focusRow(v, "Pad")
			rerender(self)
			return true
		end
		return false
	elseif verb == "Hover" then
		local v = rowOf(self, a)
		if v ~= nil then
			self._hoverRow = v
			v:SetOutline(true)
			self:_setInfo(v, false)
			rerender(self)
			return true
		end
		return false
	elseif verb == "Match" then
		self._lobbyForce = a == true
		if a == false then
			self._lobbyBlock = true
		else
			self._lobbyBlock = nil
		end
		self:_syncLobby(false)
		rerender(self)
		return self._feet.Lobby ~= nil and self._feet.Lobby.Shown
	end
	return nil
end

return Bridge
