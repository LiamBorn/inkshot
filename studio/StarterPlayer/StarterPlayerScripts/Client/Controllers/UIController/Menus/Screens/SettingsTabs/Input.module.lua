--!strict
--[[
	SettingsTabs.Input — the NewInkShot Settings screen's input wiring and pad hint line. Input.install(SettingsTabs) adds:
	  _buildHints   the pad hint line (A SELECT · B BACK · X RESET TAB · Y LOBBY; X / Y only while shown) and the LB / RB glyphs
	  _wireInput    the binding / binds / device / match / LOBBY answer signals, the tab / X / foot clicks, hover, the wheel,
	                touch drags, a click outside an open pop-out
	  _over / _pointerAt   hit tests in screen px; M3 / M4 / M5 hovers
	Owner: the build's binder helper (2026-11-18).
]]

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Menus = script.Parent.Parent.Parent
local QuitModel = require(Menus.Model.QuitModel)
local Util = require(script.Parent.Util)

local RUNTIME = "SettingsTabsRuntime"
local LOBBY_SWITCH = "LobbyButton"

local Input = {}

function Input.install(S: any)
	-- the pad hint line (A SELECT · B BACK · X RESET TAB · Y LOBBY) under the panels and the LB / RB glyphs at the tab bar's ends
	function S._buildHints(self: any)
		local function glyph(parent: Instance, letter: string, color: Color3, square: boolean): Frame
			local g = Util.frame("Glyph" .. letter, parent)
			g.BackgroundTransparency = 0
			g.BackgroundColor3 = color
			g.Size = UDim2.fromOffset(if square then 46 else 34, 34)
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(if square then 0.25 else 0.5, 0)
			corner.Parent = g
			local label = Instance.new("TextLabel")
			label.Name = "Label"
			label.BackgroundTransparency = 1
			label.AnchorPoint = Vector2.new(0.5, 0.5)
			label.Position = UDim2.fromScale(0.5, 0.54)
			label.Size = UDim2.fromScale(0.8, 0.62)
			label.FontFace = Font.fromEnum(Enum.Font.LuckiestGuy)
			label.TextScaled = true
			label.TextColor3 = Color3.new(1, 1, 1)
			label.Text = letter
			label.Parent = g
			g:SetAttribute(RUNTIME, true)
			return g
		end
		local hints = Util.frame("PadHints", self._window)
		hints:SetAttribute(RUNTIME, true)
		hints.Visible = false
		local colors = { A = Color3.fromHex("3fb34f"), B = Color3.fromHex("e0473f"), X = Color3.fromHex("3d7fe0"), Y = Color3.fromHex("e6b621") }
		local items = { { "A", "SELECT" }, { "B", "BACK" }, { "X", "RESET TAB" }, { "Y", "LOBBY" } }
		self._hintParts = {}
		for _, item in items do
			local holder = Util.frame("Hint" .. item[1], hints)
			local g = glyph(holder, item[1], colors[item[1]], false)
			g.Position = UDim2.fromOffset(17, 17)
			local label = Instance.new("TextLabel")
			label.Name = "Label"
			label.BackgroundTransparency = 1
			label.AnchorPoint = Vector2.new(0, 0.5)
			label.Position = UDim2.fromOffset(42, 18)
			label.Size = UDim2.fromOffset(150, 26)
			label.FontFace = Font.fromEnum(Enum.Font.LuckiestGuy)
			label.TextSize = 24
			label.TextXAlignment = Enum.TextXAlignment.Left
			label.TextColor3 = Color3.new(1, 1, 1)
			label.Text = item[2]
			label.Parent = holder
			self._hintParts[item[1]] = { Holder = holder, Width = 42 + #item[2] * 15 + 22 }
		end
		self._hints = hints
		self._gHints = Util.group("Hints", { hints })
		local shoulder = Color3.fromHex("2b2b2b")
		self._glyphLB = glyph(self._window, "LB", shoulder, true)
		self._glyphRB = glyph(self._window, "RB", shoulder, true)
		self._glyphLB.Visible, self._glyphRB.Visible = false, false
		self._gGlyphs = Util.group("Glyphs", { self._glyphLB, self._glyphRB })
	end

	----------------------------------------------------------------------------------------------------------- input
	function S._wireInput(self: any)
		local app = self._app
		local binding = self._binding
		table.insert(self._connections, binding.RowChanged:Connect(function(key: string, _value: any)
			local crosshair = string.sub(key, 1, 9) == "Crosshair"
			for _, page in self._pages do
				for _, v in page.Rows do
					local fields = v.Row.Fields
					if v.Row.Field == key or (fields ~= nil and table.find(fields, key) ~= nil) then
						v:Refresh(self._phase == "closed")
					end
				end
			end
			if crosshair and self._crosshair ~= nil then
				pcall(function()
					self._crosshair:Apply(nil)
				end)
			end
			self:_syncReset(false)
		end))
		if app.DeviceChanged ~= nil then
			table.insert(self._connections, app.DeviceChanged:Connect(function()
				self:_relayout(false)
			end))
		end
		local matchChanged = app.MatchChanged
		if matchChanged ~= nil then
			table.insert(self._connections, matchChanged:Connect(function()
				self:_syncLobby(false)
			end))
		end
		local quitChanged = app.QuitChanged
		if quitChanged ~= nil then
			table.insert(self._connections, quitChanged:Connect(function(state: string, reason: string?)
				local t = self:_now()
				QuitModel.replyLeave(self._leave, state == "Left", reason, t)
				self:_lobbyChanged(t)
			end))
		end
		table.insert(self._connections, self.Gui:GetAttributeChangedSignal(LOBBY_SWITCH):Connect(function()
			self:_syncLobby(false)
		end))
		local keys = self._keys
		if keys ~= nil and keys.Changed ~= nil then
			local ok, c = pcall(function(): any
				return keys.Changed:Connect(function()
					for _, page in self._pages do
						for _, v in page.Rows do
							if v.Kind == "Key" then
								v:Refresh(self._phase == "closed")
							end
						end
					end
					self:_syncReset(false)
				end)
			end)
			if ok and c ~= nil then
				table.insert(self._connections, c)
			end
		end
		table.insert(self._connections, self._screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if self._viewOverride == nil then
				self:_relayout(false)
			end
		end))
		table.insert(self._connections, GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
			if self._phase ~= "closed" then
				self:_onSelection()
			end
		end))
		for i, tab in self._tabs do
			table.insert(self._connections, tab.Button.Activated:Connect(function()
				self:_selectTab(i, true)
			end))
		end
		table.insert(self._connections, self._close.Activated:Connect(function()
			self:_pressClose()
		end))
		for name, foot in self._feet do
			table.insert(self._connections, foot.Button.Activated:Connect(function()
				if name == "Lobby" then
					self:_lobbyPress()
				else
					self:_resetPress()
				end
			end))
		end
		table.insert(self._connections, UserInputService.InputChanged:Connect(function(input: InputObject)
			if self._phase == "closed" or self._phase == "closing" then
				return
			end
			if input.UserInputType == Enum.UserInputType.MouseMovement then
				self:_pointerAt(input.Position)
			elseif input.UserInputType == Enum.UserInputType.MouseWheel then
				if self:_over(self._rows, input.Position) and not self:_capturing() then
					self:_scrollBy(-input.Position.Z * (self.M.T.Scroll.Step or 90))
				end
			elseif input.UserInputType == Enum.UserInputType.Touch and self._drag ~= nil then
				self:_dragScroll(input.Position)
			end
		end))
		table.insert(self._connections, UserInputService.InputBegan:Connect(function(input: InputObject)
			if self._phase ~= "open" and self._phase ~= "opening" then
				return
			end
			if input.UserInputType == Enum.UserInputType.Touch and self:_over(self._rows, input.Position) then
				local page = self:_page()
				self._drag = { Y = input.Position.Y, Scroll = if page ~= nil then Util.animGet(self.M, page.Scroll, self:_now()) else 0, Moved = 0, Last = input.Position.Y, At = os.clock(), V = 0 }
			elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				-- a click outside an open pop-out closes it
				local popup = self._popup
				if popup ~= nil and not popup.Closed and not self:_over(popup.Root, input.Position) then
					task.defer(function()
						if self._popup == popup and popup.CloseAt == nil then
							popup:Close(false)
						end
					end)
				end
			end
		end))
		table.insert(self._connections, UserInputService.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch and self._drag ~= nil then
				self:_dragRelease()
			end
		end))
	end

	function S._over(_self: any, object: GuiObject, position: Vector3 | Vector2): boolean
		local p, s = object.AbsolutePosition, object.AbsoluteSize
		return position.X >= p.X and position.X <= p.X + s.X and position.Y >= p.Y and position.Y <= p.Y + s.Y
	end

	-- mouse hover (M3 rows, M4 tabs, M5 the X / foot plates)
	function S._pointerAt(self: any, position: Vector3 | Vector2)
		local t = self:_now()
		local M = self.M
		local hoverRow = nil
		if self:_over(self._rows, position) then
			local page = self:_page()
			if page ~= nil then
				for _, v in page.Rows do
					if v.Gui.Visible and self:_over(v.Gui, position) then
						hoverRow = v
						break
					end
				end
			end
		end
		if hoverRow ~= self._hoverRow then
			if self._hoverRow ~= nil and self._hoverRow ~= self._focus then
				self._hoverRow:SetOutline(false)
			end
			self._hoverRow = hoverRow
			if hoverRow ~= nil then
				hoverRow:SetOutline(true)
				self:_setInfo(hoverRow, false)
			end
		end
		local part = nil
		for i, tab in self._tabs do
			if tab.Shown and self:_over(tab.Button, position) then
				part = "Tab" .. i
			end
		end
		if self:_over(self._close, position) then
			part = "Close"
		end
		for name, foot in self._feet do
			if foot.Shown and self:_over(foot.Button, position) then
				part = name
			end
		end
		if part ~= self._hoverPart then
			self._hoverPart = part
			for i, tab in self._tabs do
				Util.animTo(M, tab.Hover, if part == "Tab" .. i then 1 else 0, t)
			end
			Util.animTo(M, self._closeB.Hover, if part == "Close" then 1 else 0, t)
			for name, foot in self._feet do
				Util.animTo(M, foot.Hover, if part == name then 1 else 0, t)
			end
			self:_wake(t + 0.25)
		end
	end
end

return Input
