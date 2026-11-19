
----------------------------------------------------------------------------------------------------------- pop-ups
-- the game's own pop-ups (CONTRACT §3 Pop): one at a time; the Dim covers the page (a click on it = CANCEL); the pad's
-- ring moves into it and comes back to the button that opened it
function Binder._openPop(self: any, kind: string, key: string, frame: GuiObject)
	self:_closePopNow()
	local p = self._p
	local rec = self._prices[key]
	local back = if kind == "GiftPicker" then (self._giftFrom or (if self._gifts[key] ~= nil then self._gifts[key].Button else nil)) else nil
	self._pop = {
		Kind = kind,
		Key = key,
		Frame = frame,
		OpenAt = self._t,
		CloseAt = nil :: number?,
		Return = self:_focusButton() or (if rec ~= nil then rec.Button else back),
		Rows = {} :: { any },
		Hot = nil :: number?,
		Search = "",
		SearchAt = nil :: number?,
	}
	setVisible(p.Pop, true)
	setVisible(frame, true)
	setVisible(p.Dim, true)
	local node = if kind == "GemConfirm" then self._nodes.Confirm else self._nodes.Picker
	if node ~= nil then
		node.Dirty = true
	end
	self:_clearHover()
	self:_note("Pop:" .. kind)
end

function Binder._popButtons(self: any): { GuiObject }
	local pop = self._pop
	local list: { GuiObject } = {}
	if pop == nil then
		return list
	end
	if pop.Kind == "GemConfirm" then
		for _, name in { "Cancel", "Buy" } do
			local b = gui(self._confirmParts[name])
			if b ~= nil then
				table.insert(list, b)
			end
		end
	else
		for _, row in pop.Rows do
			if not row.Owned then
				table.insert(list, row.Button)
			end
		end
		local cancel = gui(self._pickerParts.Cancel)
		if cancel ~= nil then
			table.insert(list, cancel)
		end
	end
	return list
end

-- the pad inside a pop-up: ◀ ▶ between CANCEL / BUY, ▲ ▼ through the rows to CANCEL; nothing leads out of it
function Binder._popPad(self: any)
	local pop = self._pop
	if pop == nil then
		return
	end
	local buttons = self:_popButtons()
	for i, b in buttons do
		local prev, nextB = buttons[i - 1], buttons[i + 1]
		if pop.Kind == "GemConfirm" then
			(b :: any).NextSelectionLeft = prev or b;
			(b :: any).NextSelectionRight = nextB or b;
			(b :: any).NextSelectionUp = b;
			(b :: any).NextSelectionDown = b
		else
			(b :: any).NextSelectionUp = prev or b;
			(b :: any).NextSelectionDown = nextB or b;
			(b :: any).NextSelectionLeft = b;
			(b :: any).NextSelectionRight = b
		end
		self._focusKeys[b] = "Pop:" .. (if pop.Kind == "GemConfirm" then b.Name else (if b.Name == "CancelBtn" then "CancelBtn" else "Row" .. i))
	end
	if self._device == "Gamepad" then
		local first = if pop.Kind == "GemConfirm" then gui(self._confirmParts.Buy) else buttons[1]
		self:_setFocus(first)
	end
end

function Binder._closePop(self: any)
	local pop = self._pop
	if pop == nil or pop.CloseAt ~= nil then
		return
	end
	pop.CloseAt = self._t
	for _, b in self:_popButtons() do
		self._focusKeys[b] = nil
	end
	if self._device == "Gamepad" and pop.Return ~= nil and pop.Return.Parent ~= nil then
		self:_setFocus(pop.Return)
	elseif self._focusOverride ~= nil and self._focusKeys[self._focusOverride] == nil then
		self._focusOverride = nil
	end
end

-- at once (a new pop-up, the close, Destroy): hidden, its rows gone
function Binder._closePopNow(self: any)
	local pop = self._pop
	if pop == nil then
		return
	end
	self._pop = nil
	for _, b in self:_popButtonsOf(pop) do
		self._focusKeys[b] = nil
	end
	self:_clearRows(pop)
	local p = self._p
	setVisible(pop.Frame, false)
	setVisible(p.Dim, false)
	if p.Dim ~= nil and p.Dim:IsA("GuiObject") then
		p.Dim.BackgroundTransparency = 1
	end
	if self._focusOverride ~= nil and self._focusKeys[self._focusOverride] == nil then
		self._focusOverride = nil
	end
end

function Binder._popButtonsOf(self: any, pop: any): { GuiObject }
	local saved = self._pop
	self._pop = pop
	local list = self:_popButtons()
	self._pop = saved
	return list
end

function Binder._clearRows(self: any, pop: any)
	if #pop.Rows == 0 then
		return
	end
	local roots: { [Instance]: boolean } = {}
	for _, row in pop.Rows do
		roots[row.Button] = true
		if row.Connections ~= nil then
			for _, connection in row.Connections do
				connection:Disconnect()
			end
		end
		row.Button:Destroy()
	end
	table.clear(pop.Rows)
	forgetNodes(self._fader, roots)
	pruneProps(self._fader)
end

function Binder._dimClicked(self: any)
	local pop = self._pop
	if pop == nil or pop.CloseAt ~= nil then
		return
	end
	if pop.Kind == "GemConfirm" then
		self:_closeConfirm(false)
	else
		self:_cancelPicker()
	end
end

-- the item picture of a view (CONTRACT §5.2 + the lead's rule: Template wins over Image; a Pile is a Templates.Piles one)
function Binder._itemPicture(self: any, view: any): { [string]: any }?
	if type(view) ~= "table" then
		return nil
	end
	local p = self._p
	local item = if type(view.Item) == "table" then view.Item else view
	if type(item.Template) == "string" and find(p.TItems, item.Template) ~= nil then
		return pictureOf(find(p.TItems, item.Template))
	end
	if type(view.Template) == "string" and find(p.TItems, view.Template) ~= nil then
		return pictureOf(find(p.TItems, view.Template))
	end
	if type(item.Pile) == "string" and find(p.TPiles, item.Pile) ~= nil then
		return pictureOf(find(p.TPiles, item.Pile))
	end
	local image = if type(item.Image) == "string" and item.Image ~= "" then item.Image elseif type(view.Image) == "string" then view.Image elseif type(view.Icon) == "string" then view.Icon else nil
	if image ~= nil and image ~= "" then
		return { Image = image }
	end
	return nil
end

-- M16 (★ D36): BUY WITH GEMS: the item on its rarity tile, the price, the odds (crates), CANCEL / BUY <price>
function Binder.ConfirmGems(self: any, key: string, info: any)
	local rec = self._prices[key]
	if rec == nil or self._destroyed or type(info) ~= "table" then
		return
	end
	local frame = gui(self._p.Confirm)
	if switch(self.Gui, "GemConfirm") == false or frame == nil then
		-- no confirm (switch off): one tap buys
		local open = self._purchase
		if open ~= nil and open.Key == key then
			open.Phase = "Sent"
			open.At = self._t
		end
		animTo(rec.Wait, 1, self._t, T.Buy.Dim)
		self:_ctlCall("OnConfirm", key, true)
		return
	end
	self:_openPop("GemConfirm", key, frame)
	self:_fillConfirm(info)
	self:_popPad()
	self:_note("ConfirmGems")
end

function Binder._fillConfirm(self: any, info: any)
	local cp = self._confirmParts
	local pop = self._pop
	local rarity = if type(info.Rarity) == "string" then info.Rarity else "Common"
	local pair = C.Rarity[rarity] or C.Rarity.Common
	for name, color in { Plate = pair.Back, Face = pair.Main } do
		local part = cp[name]
		if part ~= nil and (part:IsA("ImageLabel") or part:IsA("ImageButton")) then
			(part :: any).ImageColor3 = color
		elseif part ~= nil and part:IsA("GuiObject") then
			(part :: any).BackgroundColor3 = color
		end
	end
	paint(cp.Item, self:_itemPicture(info))
	local count = if type(info.Count) == "string" then tonumber(string.match(info.Count, "%d+")) elseif type(info.Count) == "number" then info.Count else nil
	local name = tostring(info.Name or "")
	setText(cp.Name, if count ~= nil and count > 1 then tostring(count) .. " × " .. name else name)
	local price = if type(info.Price) == "number" then info.Price else 0
	setText(cp.PriceLabel, groups(price))
	setText(cp.BuyLabel, "BUY " .. groups(price))
	pop.Price = price
	pop.Name = name
	-- the odds rows (crates only): Templates.OddsRow per rarity, top-down in Odds.List
	local odds = if type(info.Odds) == "table" then info.Odds else {}
	local list = cp.OddsList
	local template = self._p.TOddsRow
	local shown = #odds > 0 and list ~= nil and template ~= nil
	setVisible(cp.Odds, shown)
	self:_confirmCompact(not shown)
	if shown then
		local laid = list:FindFirstChildWhichIsA("UIGridStyleLayout") ~= nil
		local n = math.max(#odds, 5)
		for i, entry in odds do
			local row = template:Clone() :: GuiObject
			row.Name = "Odds" .. i
			row.Visible = true
			row.AnchorPoint = Vector2.new(0.5, 0.5)
			if laid then
				row.LayoutOrder = i
			else
				row.Position = UDim2.fromScale(0.5, (i - 0.5) / n)
				row.Size = UDim2.fromScale(1, 1 / n)
			end
			mark(row)
			local r = tostring(entry.Rarity or "Common")
			local percent = tonumber(entry.Percent) or 0
			local dot = row:FindFirstChild("Dot")
			if dot ~= nil and dot:IsA("GuiObject") then
				local color = (C.Rarity[r] or C.Rarity.Common).Main
				if dot:IsA("ImageLabel") then
					dot.ImageColor3 = color
				else
					dot.BackgroundColor3 = color
				end
			end
			setText(row:FindFirstChild("Rarity"), r)
			setText(row:FindFirstChild("Percent"), tostring(percent) .. "%")
			local fill = find(row, "Bar.Fill")
			if fill ~= nil and fill:IsA("GuiObject") then
				local k = math.clamp(percent / ODDS_FULL, 0, 1)
				fill.AnchorPoint = Vector2.new(0, 0.5)
				fill.Position = UDim2.fromScale(0, 0.5)
				fill.Size = UDim2.fromScale(k, 1)
				fill.BackgroundColor3 = (C.Rarity[r] or C.Rarity.Common).Main
			end
			row.Parent = list
			table.insert(pop.Rows, { Button = row, Owned = true, Odds = true, Rarity = r, Percent = percent })
		end
		local roots: { [Instance]: boolean } = {}
		for _, row in pop.Rows do
			roots[row.Button] = true
			scan(self._fader, row.Button, self._nodes.Confirm)
		end
		if self._nodes.Confirm ~= nil then
			self._nodes.Confirm.Dirty = true
		end
	end
end

-- without odds the confirm is shorter (the preview: 430 instead of 560): the buttons move up by the odds' height, the
-- panel shrinks from below, and the whole stays centred
function Binder._confirmCompact(self: any, compact: boolean)
	local cp = self._confirmParts
	local frame = gui(self._p.Confirm)
	local odds = gui(cp.Odds)
	if frame == nil or odds == nil or cp.Rest == nil then
		return
	end
	local k = if compact then odds.Size.Y.Scale else 0
	for _, name in { "Cancel", "Buy" } do
		local part, rest = gui(cp[name]), cp.Rest[name]
		if part ~= nil and rest ~= nil then
			part.Position = rest[1] - UDim2.fromScale(0, k)
		end
	end
	local panel, rest = gui(cp.Panel), cp.Rest.Panel
	if panel ~= nil and rest ~= nil then
		panel.Size = rest[2] - UDim2.fromScale(0, k)
		panel.Position = rest[1] - UDim2.fromScale(0, k / 2)
	end
	local own = cp.Rest.Self
	if own ~= nil then
		-- re-centred: the confirm (and its mover's rest) moves down by half what it lost
		local position = own[1] + UDim2.fromScale(0, k / 2 * own[2].Y.Scale)
		self._own[frame] = { Position = position, Size = own[2], Adopted = false }
		frame.Position = position
	end
	cp.Compact = compact
end

function Binder._closeConfirm(self: any, ok: boolean)
	local pop = self._pop
	if pop == nil or pop.Kind ~= "GemConfirm" or pop.CloseAt ~= nil then
		return
	end
	local key = pop.Key
	local rec = self._prices[key]
	self:_closePop()
	local t = self._t
	local open = self._purchase
	if ok then
		if open ~= nil and open.Key == key then
			open.Phase = "Sent"
			open.At = t
		end
		if rec ~= nil then
			animTo(rec.Wait, 1, t, T.Buy.Dim)
		end
		self:_ctlCall("OnConfirm", key, true)
	else
		if open ~= nil and open.Key == key then
			self._purchase = nil
		end
		if rec ~= nil then
			self:_unselect(rec)
			animTo(rec.Wait, 0, t, T.Buy.Undim)
		end
		self:_ctlCall("OnConfirm", key, false)
	end
	self:_note("Confirm:" .. tostring(ok))
end

-- M17 (★ D40): the price squashes and shakes +-7 px with a grey flick from its left end (I18), a bubble says how many
-- gems are missing (1.4 s), then the page scrolls to GEM PACKS (M8)
function Binder.NotEnough(self: any, key: string, need: any)
	local rec = self._prices[key]
	if rec == nil or self._destroyed then
		return
	end
	local t = self._t
	self._denied = key
	local open = self._purchase
	if open ~= nil and open.Key == key then
		self._purchase = nil
	end
	if rec.Sel.To ~= 0 or rec.Stamped then
		self:_unselect(rec, 0.1)
	end
	animTo(rec.Wait, 0, t, T.Buy.Undim)
	tap(rec.Press, t)
	rec.ShakeAt = t
	rec.ShakeSpec = T.Deny.Shake
	self:_inkCall("Flick", rec.Button) -- I18
	UiFx.PlaySound(UiFx.Sounds.Error)
	local n = tonumber(need)
	local text = if n ~= nil then "Need " .. groups(n) .. " more gems" else "Need more gems"
	setText(self._bubbleLabel, text)
	self._bubble = { Key = key, At = t + (T.Deny.BubbleDelay or 0.05), Text = text, Target = rec.Button }
	self:_placeBubble(rec.Button)
	setVisible(self._p.Pop, true)
	local serial = self._introSerial
	self:_at(t + (T.Deny.PointDelay or 0.9), function()
		if self._introSerial == serial and self._phase == "Shown" then
			self:PointAt("GemPacks")
		end
	end)
	self:_note("NotEnough:" .. key)
end

-- the bubble over the price (its middle T.Deny.Rise board px above the price's top edge); not drawn: the template's spot
function Binder._placeBubble(self: any, button: GuiObject)
	local bubble = gui(self._p.Bubble)
	local pop = gui(self._p.Pop)
	if bubble == nil or pop == nil then
		return
	end
	local ps = pop.AbsoluteSize
	if ps.X <= 1 or ps.Y <= 1 or button.AbsoluteSize.X <= 0 then
		return
	end
	local px = self._pxNow or self:_px()
	local cx = button.AbsolutePosition.X + button.AbsoluteSize.X / 2
	local top = button.AbsolutePosition.Y
	local y = top - (T.Deny.Rise or 37) * px
	local _, size = self:_rest(bubble)
	local position = UDim2.fromScale((cx - pop.AbsolutePosition.X) / ps.X, (y - pop.AbsolutePosition.Y) / ps.Y)
	self._own[bubble] = { Position = position, Size = size, Adopted = false }
	bubble.Position = position
end

-- M15 (★ D37): the picker: players in this server + a username search; a row that owns it reads OWNED, dimmed, not
-- selectable (D41); a pick closes it (0.12 s) and the controller opens Roblox's prompt
function Binder.OpenGiftPicker(self: any, key: string, picker: any)
	if self._destroyed or type(picker) ~= "table" then
		return
	end
	local frame = gui(self._p.Picker)
	if frame == nil or not self:_live() then
		return
	end
	self:_openPop("GiftPicker", key, frame)
	local box = self._pickerParts.Box
	if box ~= nil and box:IsA("TextBox") and box.Text ~= "" then
		box.Text = ""
	end
	self:_fillPicker(picker)
	self:_note("OpenGiftPicker")
end

function Binder.UpdateGiftPicker(self: any, picker: any)
	local pop = self._pop
	if pop == nil or pop.Kind ~= "GiftPicker" or pop.CloseAt ~= nil or type(picker) ~= "table" then
		return
	end
	self:_fillPicker(picker)
	self:_note("UpdateGiftPicker")
end

function Binder.CloseGiftPicker(self: any)
	local pop = self._pop
	if pop ~= nil and pop.Kind == "GiftPicker" then
		self:_closePop()
	end
end

function Binder._fillPicker(self: any, picker: any)
	local pop = self._pop
	local pp = self._pickerParts
	local list = pp.List
	local template = self._p.TPlayerRow
	local hotKey = if pop.Hot ~= nil and pop.Rows[pop.Hot] ~= nil then pop.Rows[pop.Hot].UserId else nil
	for _, b in self:_popButtons() do
		self._focusKeys[b] = nil
	end
	self:_clearRows(pop)
	pop.Hot = nil
	local status = if type(picker.Status) == "string" and picker.Status ~= "" then picker.Status else nil
	setText(pp.Status, status or "")
	setVisible(pp.Status, status ~= nil)
	if list ~= nil and template ~= nil then
		if list:IsA("ScrollingFrame") then
			list.AutomaticCanvasSize = Enum.AutomaticSize.Y
			list.CanvasSize = UDim2.new()
		end
		if list:FindFirstChildWhichIsA("UIGridStyleLayout") == nil then
			local layout = Instance.new("UIListLayout")
			layout.Name = "Rows"
			layout.SortOrder = Enum.SortOrder.LayoutOrder
			layout.FillDirection = Enum.FillDirection.Vertical
			mark(layout)
			layout.Parent = list
		end
		local rows = if type(picker.Rows) == "table" then picker.Rows else {}
		for i, r in rows do
			if type(r) ~= "table" then
				continue
			end
			local b = template:Clone() :: GuiObject
			b.Name = "Row" .. i
			b.Visible = true
			b.LayoutOrder = i
			mark(b)
			for _, d in b:GetDescendants() do
				if d.Name == "UiFxHitArea" then
					d:Destroy()
				end
			end
			local owned = r.Owned == true
			local display = tostring(r.DisplayName or r.Name or "")
			setText(b:FindFirstChild("Name"), display)
			setText(b:FindFirstChild("Handle"), "@" .. tostring(r.Name or ""))
			local headshot = b:FindFirstChild("Headshot")
			if headshot ~= nil and headshot:IsA("ImageLabel") and type(r.Headshot) == "string" then
				headshot.Image = r.Headshot
			end
			setVisible(b:FindFirstChild("Owned"), owned)
			-- the hovered row's light (binder-owned)
			local hot = Instance.new("Frame")
			hot.Name = "Hot"
			hot.AnchorPoint = Vector2.new(0.5, 0.5)
			hot.Position = UDim2.fromScale(0.5, 0.5)
			hot.Size = UDim2.fromScale(1, 1)
			hot.BackgroundColor3 = C.HotRow
			hot.BackgroundTransparency = 1
			hot.BorderSizePixel = 0
			hot.ZIndex = b.ZIndex
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 12)
			corner.Parent = hot
			local stroke = Instance.new("UIStroke")
			stroke.Color = C.HotRow
			stroke.Thickness = 2
			stroke.Transparency = 1
			stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			stroke.Parent = hot
			mark(hot)
			hot.Parent = b
			local row = { Button = b, UserId = r.UserId, Name = r.Name, Display = display, Owned = owned, Hot = hot, Stroke = stroke, HotA = anim(0), Connections = {} :: { RBXScriptConnection } }
			if b:IsA("GuiButton") then
				b.AutoButtonColor = false
				b.Selectable = not owned
				if not owned then
					local index = #pop.Rows + 1
					self:_wire(b, {}, function()
						self:_pick(index)
					end, function(visual: string)
						if visual == "Hot" or visual == "Pressed" then
							pop.Hot = index
						elseif pop.Hot == index then
							pop.Hot = nil
						end
					end, row.Connections)
				end
			end
			b.Parent = list
			table.insert(pop.Rows, row)
			if hotKey ~= nil and r.UserId == hotKey and not owned then
				pop.Hot = #pop.Rows
			end
		end
		local F = self._fader
		for _, row in pop.Rows do
			F.Skip[row.Hot] = true
			row.Node = addNode(F, row.Button.Name, row.Button, self._nodes.Picker)
			scan(F, row.Button, row.Node)
			if row.Node ~= nil then
				row.Node.Dirty = true
			end
		end
	end
	self:_pickerRowSizes()
	self:_popPad()
end

-- the rows' height in GUI px (74 design px, 12 apart) at the screen's scale; again on every refit
function Binder._pickerRowSizes(self: any)
	local pop = self._pop
	if pop == nil or pop.Kind ~= "GiftPicker" then
		return
	end
	local px = self._pxNow or self:_px()
	for _, row in pop.Rows do
		row.Button.Size = UDim2.new(1, 0, 0, math.max(1, math.floor(PICKER_ROW_H * px + 0.5)))
	end
	local list = self._pickerParts.List
	local layout = if list ~= nil then list:FindFirstChild("Rows") else nil
	if layout ~= nil and layout:IsA("UIListLayout") then
		layout.Padding = UDim.new(0, math.floor(ROW_GAP * px + 0.5))
	end
end

function Binder._pick(self: any, index: number)
	local pop = self._pop
	if pop == nil or pop.Kind ~= "GiftPicker" or pop.CloseAt ~= nil then
		return
	end
	local row = pop.Rows[index]
	if row == nil or row.Owned then
		return -- D41: they own it, they can't be picked
	end
	local key = pop.Key
	self:_closePop()
	self:_ctlCall("OnGiftPick", key, row.UserId)
	self:_note("Pick")
end

function Binder._cancelPicker(self: any)
	local pop = self._pop
	if pop == nil or pop.Kind ~= "GiftPicker" or pop.CloseAt ~= nil then
		return
	end
	local key = pop.Key
	self:_closePop()
	self:_ctlCall("OnGiftCancel", key)
end

-- typing in the search: OnGiftSearch after 0.4 s of quiet, from 3 letters (an emptied box asks for the list again)
function Binder._onSearchText(self: any, text: string)
	local pop = self._pop
	if pop == nil or pop.Kind ~= "GiftPicker" or pop.CloseAt ~= nil or text == pop.Search then
		return
	end
	pop.Search = text
	pop.SearchAt = self._t + ((T.Gift.Search and T.Gift.Search.Debounce) or 0.4)
end

function Binder._stepSearch(self: any, t: number)
	local pop = self._pop
	if pop == nil or pop.Kind ~= "GiftPicker" or pop.SearchAt == nil or t < pop.SearchAt then
		return
	end
	pop.SearchAt = nil
	local text = pop.Search
	local min = (T.Gift.Search and T.Gift.Search.MinChars) or 3
	if #text >= min or text == "" then
		self:_ctlCall("OnGiftSearch", pop.Key, text)
	end
end

-- M15's end (E18): the gift square pops (0.26) with a bigger purple burst + a yellow dot (I16) and a toast
function Binder.GiftSent(self: any, key: string, info: any)
	if self._destroyed then
		return
	end
	local t = self._t
	local g = self._gifts[key]
	if g ~= nil then
		g.SentAt = t
		self:_inkCall("GiftSent", g.Button)
	end
	self:CloseGiftPicker()
	local name = if type(info) == "table" and info.Name ~= nil then tostring(info.Name) else "them"
	self:_at(t + (T.Gift.ToastDelay or 0.1), function()
		if self:_live() then
			self:_showToast({ Gift = true, Line1 = "Gift sent to " .. name .. "!", Line2 = "if they're offline, it waits in their gift inbox", Hold = T.Gift.ToastHold })
		end
	end)
	self:_note("GiftSent")
end

-- E17: { Icon, Line1, Line2, Action = "OPEN" | "USE" | nil, ActionKey, Template?, Hold? }; after a gem spend it waits for
-- the spend's beat (its start + 0.70 s, the buy video)
function Binder.Toast(self: any, view: any)
	if type(view) ~= "table" or self._destroyed then
		return
	end
	local due = self._spendAt + (T.GemSpend.ToastDelay or 0.7)
	if self._t < due then
		self:_at(due, function()
			self:_showToast(view)
		end)
		return
	end
	self:_showToast(view)
end

function Binder._showToast(self: any, view: any)
	local tp = self._toastParts
	local frame = gui(self._p.Toast)
	if frame == nil then
		return
	end
	local icon = tp.Icon
	if icon ~= nil then
		local glyph = icon:FindFirstChild("GiftGlyph")
		if glyph ~= nil then
			glyph:Destroy()
		end
		if view.Gift == true then
			local g = self._gifts.Featured
			local face = if g ~= nil then find(g.Button, "Face") else nil
			local mark2 = if g ~= nil then find(g.Button, "Icon") else nil
			paint(icon, pictureOf(face) or { Image = "" })
			if mark2 ~= nil and mark2:IsA("ImageLabel") then
				local copy = mark2:Clone()
				copy.Name = "GiftGlyph"
				copy.AnchorPoint = Vector2.new(0.5, 0.5)
				copy.Position = UDim2.fromScale(0.5, 0.5)
				mark(copy)
				copy.Parent = icon
			end
		else
			paint(icon, self:_itemPicture(view) or { Image = "" })
		end
	end
	setText(tp.Line1, tostring(view.Line1 or ""))
	setText(tp.Line2, tostring(view.Line2 or ""))
	setVisible(tp.Line2, view.Line2 ~= nil and view.Line2 ~= "")
	local line1 = textOf(tp.Line1)
	if line1 ~= nil then
		local tint = if type(view.Kind) == "string" then NOTICE_COLORS[view.Kind] else nil
		line1.TextColor3 = tint or tp.Line1Color or C.White
	end
	local action = if type(view.Action) == "string" and view.Action ~= "" then view.Action else nil
	setVisible(tp.Action, action ~= nil)
	if action ~= nil then
		setText(tp.ActionLabel, action)
	end
	self._toast = { View = view, At = self._t, Hold = if type(view.Hold) == "number" then view.Hold else T.Toast.Hold, LeaveAt = nil :: number? }
	setVisible(self._p.Pop, true)
	setVisible(frame, true)
	if self._nodes.Toast ~= nil then
		self._nodes.Toast.Dirty = true
	end
	if icon ~= nil and icon:FindFirstChild("GiftGlyph") ~= nil then
		scan(self._fader, icon, self._nodes.Toast)
	end
	self:_note("Toast")
end

function Binder._toastAction(self: any)
	local toast = self._toast
	if toast == nil or toast.LeaveAt ~= nil then
		return
	end
	local view = toast.View
	toast.LeaveAt = self._t
	if type(view.Action) == "string" then
		self:_ctlCall("OnToastAction", view.ActionKey)
	end
end

-- the 11-05 Notice (a line of text): now the toast card (E17); an empty text sends it out
function Binder.Notice(self: any, text: any, kind: any)
	if type(text) ~= "string" or text == "" then
		local toast = self._toast
		if toast ~= nil and toast.LeaveAt == nil then
			toast.LeaveAt = self._t
		end
		return
	end
	self:_showToast({ Line1 = text, Line2 = "", Kind = kind })
	self:_note("Notice")
end

----------------------------------------------------------------------------------------------------------- devices
function Binder.SetDevice(self: any, device: any)
	local d = DEVICES[tostring(device or "")]
	if d == nil or d == self._device then
		return
	end
	self._device = d
	if d == "Touch" then
		self:_clearHover()
	end
	self:_layoutCall("SetDevice", d) -- the layout lays itself out again
	if self._revealArmed and not self:_revealMode() then
		for _, def in SECTIONS do
			if def.Lower then
				self:_reveal(def.Id) -- the touch row shows every section: what waited drops in now
			end
		end
	end
	if atRest(self._fader) then
		scan(self._fader, self.Gui, nil)
	end
	self:_pickerRowSizes()
end

function Binder.Refit(self: any)
	self:_refit()
end

----------------------------------------------------------------------------------------------------------- Step
function Binder.Step(self: any, dt: number?)
	if self._destroyed then
		return
	end
	local d = if type(dt) == "number" and dt == dt and dt > 0 then math.min(dt, MAX_DT) else 0
	local since = self._t -- the clock of every hover / focus / device change made since the last Step
	self._t += d
	local t = self._t
	self:_runDue(t)
	self:_stepPurchase(t)
	self:_stepSearch(t)
	self:_layoutCall("Step", d)
	self:_checkReveal()
	self:_follow()
	self:_render(t, since)
	self:_inkCall("Step", d)
end
