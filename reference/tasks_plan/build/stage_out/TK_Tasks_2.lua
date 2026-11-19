local f = game.ServerStorage:FindFirstChild("ImportStage")
if not f then f = Instance.new("Folder"); f.Name = "ImportStage"; f.Archivable = true; f.Parent = game.ServerStorage end
local v = f:FindFirstChild("TK_Tasks")
if not v then v = Instance.new("StringValue"); v.Name = "TK_Tasks"; v.Archivable = true; v.Parent = f end
v.Value = v.Value .. [====[		ato(a, "BodyDy", -Motion.Select.WordsRise, Motion.Select.WordsOut, t)
		if hadBtn then
			ato(a, "ActA", 0, { 0.10, "Quad", "In" }, t)
			ato(a, "ActS", 0.8, { 0.10, "Quad", "In" }, t)
		end
		self._swapAt = t + 0.13
		self._swapPrevKind = prevKind
		wake(a, t, 0.8)
	else
		aset(new.A, "Sel", 1)
		wake(new.A, t, 0.05)
		self:_fillDetail(false)
	end
	self:_relink()
end

function Binder._shine(self: any, c: Card, spec: { any })
	ato(c.A, "Shine", 1, spec, self._t, 0, -1)
	wake(c.A, self._t, 0.6)
end

local KIND_TEXT = { Weekly = "WEEKLY", Daily = "DAILY", Special = "SPECIAL", Track = "PASS" }

-- the task card's words, bar and button from the selected row (animate: the bar refills from 0)
function Binder._fillDetail(self: any, animate: boolean, keepBar: boolean?)
	local P = self._P
	local c = self:_card(self._sel)
	local a = self._anim
	local t = self._t
	if c == nil then
		setp(P.DTitle, "Text", "")
		setp(P.DTitleShadow, "Text", "")
		setp(P.DPays, "Text", "")
		setp(P.DCount, "Text", "")
		self._actionKind = nil
		aset(a, "DProg", 0)
		return
	end
	local row = c.Row
	local kind = KIND_TEXT[row.Section] or "WEEKLY"
	self._detailKind = row.Section
	for _, lab in { P.DKind, P.DKindShadow } do
		setp(lab, "Text", kind)
	end
	for _, lab in { P.DTitle, P.DTitleShadow } do
		if lab ~= nil then
			setp(lab, "Text", row.Text)
			self:_fitText(lab, 58, 513)
		end
	end
	setp(P.DPays, "Text", if row.Section == "Track" then "+" .. row.Text else Layout.pays(row, self:_config()))
	self:_fitText(P.DPays, 29, 513)
	setp(P.DCount, "Text", row.CountText or Layout.count(row.Progress, row.Target))
	local f = if row.NoBar then 0 else math.min(1, row.Progress / math.max(1, row.Target))
	if animate then
		ato(a, "DProg", f, Motion.Select.Bar, t, 0, 0)
	elseif keepBar then
		ato(a, "DProg", f, Motion.Done.Bar, t)
	else
		aset(a, "DProg", f)
	end
	self:_setAction(Layout.actionFor(row, self._rerolls), animate)
	self:_writeDetailTime()
	wake(a, t, 0.1)
end

-- the task card's button: SKIP TASK / CLAIM / hidden (pops in 0.24 Back Out)
function Binder._setAction(self: any, kind: string?, animate: boolean)
	local P = self._P
	local a = self._anim
	local t = self._t
	local was = self._actionKind
	self._actionKind = kind
	if kind == was and not animate then
		self:_relink()
		return
	end
	if kind ~= nil then
		setp(P.ActionLabel, "Text", if kind == "Claim" then "CLAIM" else "SKIP TASK")
	end
	if kind ~= was or animate then
		self._sure.Action = -math.huge
		if kind == nil then
			if animate or self._shown then
				ato(a, "ActA", 0, Motion.Hide, t)
				ato(a, "ActS", 0.8, Motion.Hide, t)
			else
				aset(a, "ActA", 0)
				aset(a, "ActS", 0)
			end
		elseif animate or (self._shown and self._phase == "open") then
			ato(a, "ActA", 1, { 0.12, "Quad", "Out" }, t, 0.04, 0)
			ato(a, "ActS", 1, Motion.Select.Action, t, 0.04, 0.6)
		else
			aset(a, "ActA", 1)
			aset(a, "ActS", 1)
		end
		wake(a, t, 0.5)
	end
	self:_relink()
end

function Binder._writeDetailTime(self: any)
	local P = self._P
	local c = self:_card(self._sel)
	if c == nil then
		return
	end
	local row = c.Row
	local text: string
	if row.Section == "Track" then
		local tiers = 19
		local view = self._view
		if type(view) == "table" and type(view.Track) == "table" then
			tiers = math.max(1, whole(view.Track.Tiers))
		end
		text = string.format("TIER %d/%d", row.Tier or 0, tiers)
	else
		local left = self:_left(if row.Per == "Week" then "Week" else "Day")
		text = Layout.hms(left)
	end
	for _, lab in { P.DTime, P.DTimeShadow } do
		setp(lab, "Text", text)
	end
end

-- seconds to the next reset: "Day" = the dailies (00:00 UTC), "Week" = the weekly quests (Monday 00:00 UTC)
function Binder._left(self: any, which: string): number
	local now = self:_serverNow()
	if which == "Week" then
		local q = self._quests
		local at = if type(q) == "table" then whole(q.ResetsAt) else 0
		return if at > 0 then at - now else 0
	end
	local v = self._view
	local at = if type(v) == "table" then whole(v.ResetsAt) else 0
	return if at > 0 then at - now else 0
end

------------------------------------------------------------------------------------------------
-- Presses
------------------------------------------------------------------------------------------------

function Binder._press(self: any, name: string): boolean
	if not self._shown or self._phase == "closing" or self._phase == "waiting" then
		return false
	end
	local t = self._t
	self:_note("press " .. name)
	if name == "Close" or name == "Back" then
		ato(self._btn.Close, "Press", 1, { Motion.Press.Down, "Quad", "In" }, t, 0, 0)
		wake(self._btn.Close, t, 0.25)
		self:_sound("UiBack")
		self:_beginClose()
		return true
	elseif name == "Refresh" then
		return self:_pressRefresh()
	elseif name == "Action" then
		return self:_pressAction()
	end
	local cardKey = string.match(name, "^Card%.(.+)$")
	if cardKey ~= nil then
		local c = self._cards[cardKey]
		if c == nil or (self._drag ~= nil and self._drag.Moved) or (self._dragEndAt ~= nil and t - self._dragEndAt < 0.2) then
			return false
		end
		ato(c.A, "Press", 1, { 0.06, "Quad", "In" }, t, 0, 0)
		wake(c.A, t, 0.25)
		if self._sel ~= cardKey then
			self:_sound("UiClick")
			self:_setSel(cardKey, true)
		end
		return true
	end
	local claimKey = string.match(name, "^Claim%.(.+)$")
	if claimKey ~= nil then
		local c = self._cards[claimKey]
		if c == nil or c.Row.State ~= "Done" or c.Row.Kind == "Weekly" then
			return false
		end
		return self:_claim(c)
	end
	return false
end

function Binder._claim(self: any, c: Card): boolean
	local t = self._t
	if self._pending.Claim ~= nil then
		return false
	end
	ato(c.A, "ClaimPress", 1, { Motion.Press.Down, "Quad", "In" }, t, 0, 0)
	wake(c.A, t, 0.25)
	local fn = self.Actions.Claim
	local sent, reason = false, "NoAction"
	if type(fn) == "function" then
		local ok, s, r = pcall(fn, c.Row.Kind, c.Row.Slot)
		sent, reason = ok and s == true, if ok then r else tostring(s)
	end
	if not sent then
		self:_deny(c.A, "ClaimShake")
		self:_note("claim refused " .. tostring(reason))
		return false
	end
	self:_sound("UiConfirm")
	self._pending.Claim = { Key = c.Key, Kind = c.Row.Kind, Slot = c.Row.Slot, At = t }
	return true
end

function Binder._deny(self: any, a: Anim, key: string)
	ato(a, key, 1, { Motion.Shake[1], "Linear", "Out" }, self._t, 0, 0)
	self:_sound("UiError")
end

function Binder._pressRefresh(self: any): boolean
	local p = self._plain["Header.Daily"]
	local q = if p ~= nil then p.P else nil
	if q == nil or q.Refresh == nil or not self._refreshOn then
		return false
	end
	local t = self._t
	ato(p.A, "Press", 1, { Motion.Press.Down, "Quad", "In" }, t, 0, 0)
	wake(p.A, t, 0.25)
	if self._pending.Reset ~= nil then
		return false
	end
	if t > self._sure.Refresh then
		-- first press: SURE? for 2 s (E10)
		self._sure.Refresh = t + Motion.SureTime
		ato(p.A, "Sure", 1, Motion.Sure, t)
		setp(q.RefreshLabel, "Text", "SURE?")
		self:_sound("UiClick")
		return true
	end
	self._sure.Refresh = -math.huge
	ato(p.A, "Sure", 0, Motion.Sure, t)
	setp(q.RefreshLabel, "Text", "Refresh")
	local fn = self.Actions.Reset
	local sent, reason = false, "NoAction"
	if type(fn) == "function" then
		local ok, s, r = pcall(fn)
		sent, reason = ok and s == true, if ok then r else tostring(s)
	end
	if not sent then
		self:_deny(p.A, "Shake")
		self:_note("reset refused " .. tostring(reason))
		return false
	end
	self:_sound("UiConfirm")
	self._pending.Reset = { At = t }
	return true
end

function Binder._pressAction(self: any): boolean
	local kind = self._actionKind
	local c = self:_card(self._sel)
	if kind == nil or c == nil then
		return false
	end
	local t = self._t
	ato(self._btn.Action, "Press", 1, { Motion.Press.Down, "Quad", "In" }, t, 0, 0)
	wake(self._btn.Action, t, 0.25)
	if kind == "Claim" then
		return self:_claim(c)
	end
	-- SKIP TASK: SURE? first (2 s), then one Quest Reroll on this quest (M7)
	if self._pending.Skip ~= nil then
		return false
	end
	if t > self._sure.Action then
		self._sure.Action = t + Motion.SureTime
		ato(self._anim, "Sure", 1, Motion.Sure, t)
		setp(self._P.ActionLabel, "Text", "SURE?")
		self:_sound("UiClick")
		return true
	end
	self._sure.Action = -math.huge
	ato(self._anim, "Sure", 0, Motion.Sure, t)
	setp(self._P.ActionLabel, "Text", "SKIP TASK")
	-- the last answer before this one (InventoryController's LastUse), to tell the new one apart
	local baseUse: any = nil
	local stateFn = self.Actions.SkipState
	if type(stateFn) == "function" then
		local okState, _pendingId, last = pcall(stateFn)
		baseUse = if okState then last else nil
	end
	local fn = self.Actions.Skip
	local sent, reason = false, "NoAction"
	if type(fn) == "function" then
		local ok, s, r = pcall(fn, c.Row.Slot)
		sent, reason = ok and s == true, if ok then r else tostring(s)
	end
	if not sent then
		self:_deny(self._btn.Action, "Shake")
		self:_note("skip refused " .. tostring(reason))
		return false
	end
	self:_sound("UiConfirm")
	self._pending.Skip = { Key = c.Key, Slot = c.Row.Slot, At = t, Text = c.Row.Text, Use = baseUse }
	return true
end

------------------------------------------------------------------------------------------------
-- The server's answers
------------------------------------------------------------------------------------------------

function Binder.ClaimResult(self: any, result: any)
	local pending = self._pending.Claim
	if pending == nil or type(result) ~= "table" then
		return
	end
	if result.Kind ~= nil and (result.Kind ~= pending.Kind or whole(result.Slot) ~= pending.Slot) then
		return
	end
	self._pending.Claim = nil
	local c = self._cards[pending.Key]
	if c == nil then
		return
	end
	if result.Ok == true then
		-- M9: what it paid rises from its tiles, CLAIM goes, CLAIMED pops in, the card greys
		self:_payout(c, result, 0.16)
		self:_claimedLook(c, 0.16)
		if self._sel == c.Key then
			self:_setAction(nil, true)
		end
		self:_note("claimed " .. c.Key)
	else
		self:_deny(c.A, "ClaimShake")
		self:_note("claim answer refused " .. tostring(result.Reason))
	end
end

function Binder.ResetResult(self: any, result: any)
	local pending = self._pending.Reset
	if pending == nil or type(result) ~= "table" then
		return
	end
	self._pending.Reset = nil
	local p = self._plain["Header.Daily"]
	if result.Ok == true then
		self._resetFoldUntil = self._t + 3 -- the redrawn dailies fold in, 40 ms apart, when their new view arrives
		self._foldStagger = 0
		self:_note("reset ok")
	elseif p ~= nil then
		self:_deny(p.A, "Shake")
		self:_note("reset refused " .. tostring(result.Reason))
	end
end

-- the Quest Reroll's answer (InventoryController's LastUse, polled)
function Binder._pollSkip(self: any)
	local pending = self._pending.Skip
	local fn = self.Actions.SkipState
	if type(fn) ~= "function" then
		if pending ~= nil and self._t - pending.At > Motion.SendTimeout then
			self._pending.Skip = nil
		end
		return
	end
	if pending == nil then
		return
	end
	local ok, pendingId, lastUse = pcall(fn)
	if not ok then
		return
	end
	if pendingId == nil and lastUse ~= nil and lastUse ~= pending.Use then
		self._lastUse = lastUse
		self._pending.Skip = nil
		if type(lastUse) == "table" and lastUse.Ok == true then
			self._skipFoldUntil = self._t + Motion.SkipWait -- the new quest folds in when its view arrives
			self:_note("skip ok " .. tostring(pending.Slot))
		else
			self:_deny(self._btn.Action, "Shake")
			self:_note("skip refused " .. tostring(type(lastUse) == "table" and lastUse.Reason or "?"))
		end
	elseif self._t - pending.At > Motion.SendTimeout then
		self._pending.Skip = nil
	end
end

------------------------------------------------------------------------------------------------
-- Motions: fold (M6 / M7), payout (E6)
------------------------------------------------------------------------------------------------

function Binder._fold(self: any, c: Card, delay: number)
	local t = self._t
	ato(c.A, "Fold", 0, Motion.Fold.Out, t, delay)
	c.SwapAt = t + delay + Motion.Fold.Out[1] + 0.01
end

-- the fold's middle: the new words in, the bar from 0, then unfold (0.20 Back Out); the shine crosses the selected card
function Binder._foldSwap(self: any, c: Card)
	c.SwapAt = nil
	local t = self._t
	self:_writeTexts(c)
	self:_restState(c)
	local f = math.min(1, c.Row.Progress / math.max(1, c.Row.Target))
	ato(c.A, "Prog", f, Motion.Select.Bar, t, 0.12, 0)
	ato(c.A, "Fold", 1, Motion.Fold.In, t, 0, 0)
	if self._sel == c.Key then
		self:_fillDetail(true)
		if Motion.Shine then
			self:_shine(c, { 0.45, "Cubic", "InOut", 0.12 })
		end
	end
end

-- E6: each reward rises from its tile, 34 px above the last and 0.12 s later; PASS XP last
function Binder._payout(self: any, c: Card, result: any?, delay: number)
	local words: { { Text: string, Color: Color3, Size: number, Icon: string?, Tile: number } } = {}
	local tiles = c.Row.Tiles
	local function tileFor(kind: string): number
		for j, slot in c.P.Tiles do
			if slot.Def ~= nil and slot.Def.Kind == kind and slot.Tile ~= nil and slot.Tile.Visible then
				return j
			end
		end
		return 2
	end
	if type(result) == "table" then
		if whole(result.Coins) > 0 then
			table.insert(words, { Text = "+" .. Layout.comma(result.Coins), Color = C.Coins, Size = 32, Icon = ICONS.Coins, Tile = tileFor("Coins") })
		end
		if whole(result.Gems) > 0 then
			table.insert(words, { Text = "+" .. Layout.comma(result.Gems), Color = C.Gems, Size = 32, Icon = ICONS.Gems, Tile = tileFor("Gems") })
		end
		if type(result.ItemId) == "string" then
			local kind = if c.Row.Tiles[1] ~= nil then c.Row.Tiles[1].Kind else "Item"
			table.insert(words, { Text = "+" .. Layout.itemName(kind, result.ItemId, self:_config()), Color = C.Item, Size = 26, Tile = tileFor(kind) })
		end
		if whole(result.Xp) > 0 then
			table.insert(words, { Text = "+" .. whole(result.Xp) .. " PASS XP", Color = C.Xp, Size = 24, Tile = 2 })
		end
	else
		for j, td in tiles do
			if j > 2 then
				break
			end
			if td.Kind == "Coins" then
				table.insert(words, { Text = "+" .. Layout.comma(td.Amount), Color = C.Coins, Size = 32, Icon = ICONS.Coins, Tile = tileFor("Coins") })
			elseif td.Kind == "Gems" then
				table.insert(words, { Text = "+" .. Layout.comma(td.Amount), Color = C.Gems, Size = 32, Icon = ICONS.Gems, Tile = tileFor("Gems") })
			elseif td.Kind ~= "Xp" then
				table.insert(words, { Text = "+" .. Layout.itemName(td.Kind, td.ItemId, self:_config()), Color = C.Item, Size = 26, Tile = tileFor(td.Kind) })
			end
		end
	end
	for n, w in words do
		self:_fly(c, w, delay + Motion.Claim.Stagger * (n - 1), -Motion.Claim.Gap * (n - 1))
	end
end

function Binder._fly(self: any, c: Card, w: any, delay: number, dy: number)
	local P = self._P
	local tile = Layout.Tiles[w.Tile] or Layout.Tiles[2]
	local x = tile.X + tile.W / 2 - (if w.Icon == nil then 40 else 0)
	local y = c.Top + tile.DY + tile.H / 2 - self._scroll + dy
	local place = self._place
	local g = if place ~= nil then place.List else { X = 960, Y = 540, Scale = 1 }
	local bx = g.X + (x - 960) * g.Scale
	local by = g.Y + (y - 540) * g.Scale
	local f = (P.TFly :: Frame):Clone()
	f.Name = "Fly"
	f.Visible = true
	local word = f:FindFirstChild("Word") :: TextLabel?
	local icon = f:FindFirstChild("Icon") :: ImageLabel?
	if word ~= nil then
		word.Text = w.Text
		word.TextColor3 = w.Color
		word.TextSize = w.Size
	end
	if icon ~= nil then
		icon.Image = w.Icon or ""
		icon.Visible = w.Icon ~= nil
	end
	f.Size = UDim2.fromOffset(420, 40)
	f.Position = UDim2.fromOffset(bx + 210 - 20, by)
	local pose = uiScale(f, "Pose")
	pose.Scale = 0
	f.Parent = P.Fly
	self:_mark(f)
	scaleStrokes(f, (if place ~= nil then place.Fit else 1) * g.Scale) -- drawn at the board's Fit x the list's scale
	local fade = fadeSet({ f })
	applyFade(fade, 0)
	table.insert(self._flies, { Frame = f, Pose = pose, Fade = fade, At = self._t + delay, X = bx + 190, Y = by, S = g.Scale })
end

function Binder._stepFlies(self: any)
	local t = self._t
	local keep = {}
	for _, fl in self._flies do
		local u = (t - fl.At) / Motion.Claim.Rise
		if u >= 1 then
			fl.Frame:Destroy()
		else
			table.insert(keep, fl)
			if u < 0 then
				applyFade(fl.Fade, 0)
			else
				local rise = Motion.Claim.Distance * ease("Cubic", "Out", u)
				fl.Frame.Position = UDim2.fromOffset(fl.X, fl.Y - 20 - rise)
				local pop = ease("Back", "Out", math.min(1, (t - fl.At) / Motion.Claim.PopIn))
				fl.Pose.Scale = fl.S * (0.6 + 0.4 * pop)
				applyFade(fl.Fade, if u < Motion.Claim.FadeFrom then 1 else 1 - (u - Motion.Claim.FadeFrom) / (1 - Motion.Claim.FadeFrom))
			end
		end
	end
	self._flies = keep
end

------------------------------------------------------------------------------------------------
-- Scrolling (M10) and section jumps (M14)
------------------------------------------------------------------------------------------------

function Binder._listBottom(self: any): number
	return if self._place ~= nil then self._place.ListBottom else Layout.Clip.Bottom
end

function Binder._maxScroll(self: any): number
	local list = self._list
	return if list ~= nil then Layout.maxScroll(list, self:_listBottom()) else 0
end

function Binder._scrollTo(self: any, y: number, spec: { any }?)
	local target = math.clamp(y, 0, self:_maxScroll())
	self._scrollTarget = target
	ato(self._scrollA, "Y", target, spec or Motion.Scroll, self._t, 0, self._scroll)
	self._barUntil = self._t + (spec or Motion.Scroll)[1] + Motion.Scroll.BarHold
end

function Binder._scrollBy(self: any, dy: number)
	local from = self._scrollTarget or self._scroll
	self:_scrollTo(from + dy)
end

function Binder._dragMove(self: any, input: InputObject)
	local d = self._drag
	if d == nil then
		return
	end
	local scale = self:_drawnScale("List")
	local dy = (input.Position.Y - d.Y) / math.max(0.05, scale)
	if math.abs(dy) > 10 then
		d.Moved = true
	end
	if d.Moved then
		local max = self:_maxScroll()
		local y = d.From - dy
		if y < 0 then
			y = y * 0.35
		elseif y > max then
			y = max + (y - max) * 0.35
		end
		aset(self._scrollA, "Y", y)
		self._scrollTarget = y
		self._barUntil = self._t + Motion.Scroll.BarHold
	end
end

function Binder._dragEnd(self: any)
	local d = self._drag
	self._drag = nil
	if d ~= nil and d.Moved then
		self._dragEndAt = self._t -- the release that ends a scroll is not a tap
		self:_scrollTo(self._scroll) -- settles inside the list in 0.3 s
	end
end

-- keep a card in view (pad focus)
function Binder._ensureVisible(self: any, c: Card)
	local top, bottom = c.Top - 12, c.Top + 116
	local viewTop = Layout.Clip.Top + self._scroll + 30
	local viewBottom = self:_listBottom() + self._scroll - 30
	if top < viewTop then
		self:_scrollTo(top - Layout.Clip.Top - 30)
	elseif bottom > viewBottom then
		self:_scrollTo(bottom - self:_listBottom() + 30)
	end
end

-- the section whose header the list shows at its top (the scroll + the 36 px gap)
function Binder._sectionAt(self: any): number
	local list = self._list
	if list == nil then
		return 1
	end
	local y = self._scrollTarget or self._scroll
	local best = 1
	for i, name in list.Order do
		local s = Layout.sectionScroll(list, name, self:_listBottom())
		if s ~= nil and s <= y + 1 then
			best = i
		end
	end
	return best
end

function Binder.CycleTab(self: any, dir: number): boolean
	if not self._shown or self._phase == "closing" or self._phase == "waiting" or self._list == nil then
		return false
	end
	local list = self._list
	local i = self:_sectionAt()
	local j = math.clamp(i + (if dir < 0 then -1 else 1), 1, #list.Order)
	local name = list.Order[j]
	local y = if name == "Weekly" then 0 else Layout.sectionScroll(list, name, self:_listBottom())
	if y == nil then
		return false
	end
	local spec = { Motion.Jump[1], Motion.Jump[2], Motion.Jump[3] }
	self:_scrollTo(y, spec)
	local header = self._plain["Header." .. name]
	if header ~= nil then
		ato(header.A, "Pop", 1, { Motion.Jump.PopTime, "Quad", "Out", Motion.Jump[1] * 0.6 }, self._t, 0, 0)
	end
	self:_sound("UiClick")
	self:_note("jump " .. name)
	return true
end

------------------------------------------------------------------------------------------------
-- Open (M1), close (M12)
------------------------------------------------------------------------------------------------

function Binder.Shown(self: any)
	self._shown = true
	self._phase = "waiting"
	self._waitUntil = self._t + Motion.RevealTimeout
	self._closedBack = false
	self:_pollQuests()
	self:_refresh()
	self:_layout()
	-- every open starts at the top (D27), on the first weekly (D3), or on the task asked for (D28)
	local ask = self._focusAsk
	self._focusAsk = nil
	local target: Card? = nil
	if ask ~= nil then
		for _, c in self._cardOrder do
			if c.Row.Kind == ask.Kind and c.Row.Slot == ask.Slot then
				target = c
			end
		end
	end
	local first = self._cardOrder[1]
	self:_setSel(if target ~= nil then target.Key elseif first ~= nil then first.Key else nil, false)
	self._scrollTarget = nil
	aset(self._scrollA, "Y", 0)
	self._scroll = 0
	if target ~= nil then
		local y = math.clamp(target.Top + 52 - (Layout.Clip.Top + self:_listBottom()) / 2, 0, self:_maxScroll())
		aset(self._scrollA, "Y", y)
		self._scroll = y
	end
	self:_placeContent()
	self._sure.Refresh = -math.huge
	self._sure.Action = -math.huge
	self._lastSecond = nil
	self:_writeTimers()
	self:_poseClosed()
	self:_bindPad(true)
	self:_note("shown")
end

-- everything hidden under the wipe, waiting for the reveal
function Binder._poseClosed(self: any)
	local a = self._anim
	for _, k in { "Bg", "Overlay", "ListA", "DetailA", "CloseA", "BodyA", "ActA" } do
		aset(a, k, 0)
	end
	aset(a, "ListDx", 0)
	aset(a, "DetailDx", 0)
	aset(a, "CloseS", 1)
	aset(a, "ActS", if self._actionKind ~= nil then 1 else 0)
	aset(a, "Stripes", 0)
	aset(a, "DStripes", 0)
	aset(a, "OvX", 0)
	aset(a, "OvY", 0)
	aset(a, "BodyDy", 0)
	for _, c in self._cardOrder do
		aset(c.A, "Alpha", 0)
	end
	for _, p in self._plain do
		aset(p.A, "Alpha", 0)
	end
	wake(a, self._t, 0.1)
	self:_renderAll(true)
end

function Binder._beginOpen(self: any)
	local t = self._t
	local O = Motion.Open
	local a = self._anim
	local t0 = t + Motion.RevealDelay
	self._phase = "opening"
	self._openAt = t0
	self._openEnd = t0 + 1.0
	local d = t0 - t
	ato(a, "Bg", 1, O.Blur, t, d, 0)
	if Motion.Overlay then
		ato(a, "Overlay", 1, O.OverlayFade, t, d, 0)
		ato(a, "OvX", 0, O.OverlaySlide, t, d, O.OverlayFrom.X)
		ato(a, "OvY", 0, O.OverlaySlide, t, d, O.OverlayFrom.Y)
	end
	ato(a, "ListA", 1, O.ListFade, t, d, 0)
	ato(a, "ListDx", 0, O.ListSlide, t, d, O.ListFrom)
	ato(a, "Stripes", 0, O.Stripes, t, d, O.StripesFrom)
	-- the rows in view: fade + 24 px from the right, 40 ms apart; their bars fill
	local n = 0
	local items = if self._list ~= nil then self._list.Items else {}
	local viewTop, viewBottom = Layout.Clip.Top + self._scroll - 20, self:_listBottom() + self._scroll + 20
	for _, it in items do
		local obj: any = if it.Kind == "Card" then self._cards[it.Key] else self._plain[it.Key]
		if obj ~= nil then
			local top = if it.Kind == "Card" then it.Top - 12 else it.Top
			local inView = top + 100 > viewTop and top < viewBottom
			if inView then
				local delay = d + O.RowDelay + O.RowStagger * n
				ato(obj.A, "Alpha", 1, O.Row, t, delay, 0)
				ato(obj.A, "Dx", 0, O.Row, t, delay, O.RowFrom)
				if it.Kind == "Card" then
					local c = obj :: Card
					local f = if c.Row.NoBar then 0 else math.min(1, c.Row.Progress / math.max(1, c.Row.Target))
					ato(c.A, "Prog", f, O.Bar, t, d + O.BarDelay + O.RowStagger * n, 0)
				end
				n += 1
			else
				aset(obj.A, "Alpha", 1)
				aset(obj.A, "Dx", 0)
			end
		end
	end
	-- the task card
	local dd = d + O.Detail
	ato(a, "DetailA", 1, O.DetailFade, t, dd, 0)
	ato(a, "DetailDx", 0, O.DetailSlide, t, dd, O.DetailFrom)
	ato(a, "DStripes", 0, O.Stripes, t, dd, O.StripesFrom)
	ato(a, "BodyA", 1, O.Words, t, dd, 0)
	ato(a, "BodyDy", 0, O.Words, t, dd, O.WordsFrom)
	local c = self:_card(self._sel)
	local f = if c ~= nil and not c.Row.NoBar then math.min(1, c.Row.Progress / math.max(1, c.Row.Target)) else 0
	ato(a, "DProg", f, O.DetailBar, t, dd, 0)
	if self._actionKind ~= nil then
		ato(a, "ActA", 1, { O.ActionFade, "Quad", "Out", O.Action[4] }, t, dd, 0)
		ato(a, "ActS", 1, O.Action, t, dd, O.ActionFrom)
	else
		aset(a, "ActA", 0)
	end
	ato(a, "CloseA", 1, { 0.12, "Quad", "Out", O.Close[4] }, t, d, 0)
	ato(a, "CloseS", 1, O.Close, t, d, O.CloseFrom)
	if Motion.Shine and c ~= nil then
		ato(c.A, "Shine", 1, O.Shine, t, d, -1)
	end
	wake(a, t, 1.2)
	self:_note("open")
end

function Binder._beginClose(self: any)
	if self._phase == "closing" then
		return
	end
	local t = self._t
	local Cl = Motion.Close
	local a = self._anim
	self._phase = "closing"
	self._closeEnd = t + math.max(Cl[1], Cl.Blur[1])
	local spec = { Cl[1], Cl[2], Cl[3] }
	ato(a, "ListA", 0, spec, t)
	ato(a, "ListDx", -Cl.Slide, spec, t)
	ato(a, "DetailA", 0, spec, t)
	ato(a, "DetailDx", Cl.Slide, spec, t)
	ato(a, "CloseA", 0, { Cl.X, "Cubic", "In" }, t)
	ato(a, "CloseS", 0.8, { Cl.X, "Cubic", "In" }, t)
	ato(a, "Overlay", 0, spec, t)
	ato(a, "Bg", 0, Cl.Blur, t)
	for _, fl in self._flies do
		fl.Frame:Destroy()
	end
	self._flies = {}
	wake(a, t, 0.5)
	self:_note("close")
end

function Binder.HandleBack(self: any): boolean
	if not self._shown then
		return false
	end
	if self._phase ~= "closing" then
		self:_sound("UiBack")
		self:_beginClose()
	end
	return true
end

function Binder.Hidden(self: any)
	self._shown = false
	self._phase = "rest"
	self:_bindPad(false)
	self._pending.Claim = nil
	self._pending.Skip = nil
	self._pending.Reset = nil
	for _, fl in self._flies do
		fl.Frame:Destroy()
	end
	self._flies = {}
	self:_setBlur(0)
	self:_restAll()
	self:_note("hidden")
end

-- the authored look, at rest (after hide and at bind)
function Binder._restAll(self: any)
	local a = self._anim
	for _, k in { "Bg", "Overlay", "ListA", "DetailA", "CloseA", "BodyA" } do
		aset(a, k, 1)
	end
	aset(a, "ActA", if self._actionKind ~= nil then 1 else 0)
	aset(a, "ActS", if self._actionKind ~= nil then 1 else 0)
	for _, k in { "ListDx", "DetailDx", "Stripes", "DStripes", "OvX", "OvY", "BodyDy", "Sure" } do
		aset(a, k, 0)
	end
	aset(a, "CloseS", 1)
	for _, c in self._cardOrder do
		aset(c.A, "Alpha", 1)
		aset(c.A, "Dx", 0)
		aset(c.A, "Fold", 1)
		aset(c.A, "Shine", -2)
		self:_restState(c)
	end
	for _, p in self._plain do
		aset(p.A, "Alpha", 1)
		aset(p.A, "Dx", 0)
	end
	wake(a, self._t, 0.1)
	self:_renderAll(true)
end

------------------------------------------------------------------------------------------------
-- Pad (X = Refresh, Y = SKIP TASK; LB / RB, B come through LobbyController)
------------------------------------------------------------------------------------------------

function Binder._bindPad(self: any, on: boolean)
	if on == self._padBound or Players.LocalPlayer == nil or not RunService:IsRunning() then
		return
	end
	self._padBound = on
	if not on then
		pcall(function()
			ContextActionService:UnbindAction(Tasks.PadAction)
		end)
		return
	end
	pcall(function()
		ContextActionService:BindActionAtPriority(Tasks.PadAction, function(_n: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
			if state ~= Enum.UserInputState.Begin or not self._shown or self._phase == "closing" or self._phase == "waiting" then
				return Enum.ContextActionResult.Pass
			end
			if input.KeyCode == Enum.KeyCode.ButtonX then
				self:_press("Refresh")
				return Enum.ContextActionResult.Sink
			elseif input.KeyCode == Enum.KeyCode.ButtonY then
				if self._actionKind == "Skip" then
					self:_press("Action")
				end
				return Enum.ContextActionResult.Sink
			end
			return Enum.ContextActionResult.Pass
		end, false, Tasks.PadPriority, Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY)
	end)
end

-- the pad graph: the cards in list order (up / down), right to the task card's button, left back
function Binder._relink(self: any)
	local P = self._P
	local order = self._cardOrder
	local actionOn = self._actionKind ~= nil
	local selCard = self:_card(self._sel)
	for i, c in order do
		local up = order[i - 1]
		local down = order[i + 1]
		c.Hit.NextSelectionUp = if up ~= nil then up.Hit else nil
		c.Hit.NextSelectionDown = if down ~= nil then down.Hit else nil
		c.Hit.NextSelectionRight = if actionOn then P.Action else P.CloseBtn
		c.Hit.NextSelectionLeft = nil
	end
	local back = if selCard ~= nil then selCard.Hit else nil
	;(P.Action :: GuiObject).Selectable = actionOn
	;(P.Action :: GuiObject).NextSelectionLeft = back
	;(P.Action :: GuiObject).NextSelectionUp = P.CloseBtn
	;(P.CloseBtn :: GuiObject).NextSelectionLeft = back
	;(P.CloseBtn :: GuiObject).NextSelectionDown = if actionOn then P.Action else back
end

function Binder.GetDefault(self: any): GuiObject?
	-- the first live CLAIM's card (selected), else the selected task (the live rule)
	for _, c in self._cardOrder do
		if c.Row.State == "Done" and c.Row.Kind ~= "Weekly" then
			if self._sel ~= c.Key then
				self:_setSel(c.Key, false)
			end
			return c.Hit
		end
	end
	local c = self:_card(self._sel)
	return if c ~= nil then c.Hit else self._P.CloseBtn
end

------------------------------------------------------------------------------------------------
-- Layout (PLAN §6)
------------------------------------------------------------------------------------------------

function Binder._screenSize(self: any): Vector2
	local s = self.Gui.AbsoluteSize
	if s.X > 1 and s.Y > 1 then
		return s
	end
	local preview = self.Gui:GetAttribute("PreviewSize")
	if typeof(preview) == "Vector2" then
		return preview
	end
	return Vector2.new(1920, 1080)
end

function Binder._inputNow(self: any): any
	local fn = self.Actions.Input
	if type(fn) == "function" then
		local ok, v = pcall(fn)
		if ok and type(v) == "table" then
			return v
		end
	end
	local input: any = { Touch = false, TenFoot = false, Gamepad = false }
	pcall(function()
		input.TenFoot = GuiService:IsTenFootInterface()
		local last = UserInputService:GetLastInputType()
		input.Gamepad = last.Name:sub(1, 7) == "Gamepad"
		input.Touch = last == Enum.UserInputType.Touch or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled and not UserInputService.MouseEnabled)
	end)
	return input
end

function Binder.SetDevice(self: any, kind: string?)
	self._override = kind
	self:_layout()
end

function Binder._layout(self: any)
	local P = self._P
	local size = self:_screenSize()
	local device = Layout.device(self:_inputNow(), size.X, size.Y, self._override)
	local place = Layout.place(device, size.X, size.Y)
	self._device = device
	self._place = place
	local board = self.Board :: Frame
	board.Size = UDim2.fromOffset(place.BoardSize.X, place.BoardSize.Y)
	;(P.Fit :: UIScale).Scale = place.Fit
	;(P.Cover :: UIScale).Scale = place.Cover
	local overlay = P.Overlay :: GuiObject
	overlay.Size = UDim2.fromOffset(1920, 1080)
	overlay.Position = UDim2.fromScale(0.5, 0.5)
	for _, g in { "List", "Detail", "Close" } do
		local spot = place[g]
		local frame = P[g] :: GuiObject
		frame.Size = UDim2.fromOffset(1920, 1080)
		frame.Position = UDim2.fromOffset(spot.X, spot.Y)
		;(P[g .. "Place"] :: UIScale).Scale = spot.Scale
	end
	for _, name in { "Fly", "Templates" } do
		local f = P[name] :: GuiObject
		f.Size = UDim2.fromScale(1, 1)
		f.Position = UDim2.fromScale(0.5, 0.5)
	end
	-- the list panel reaches the screen's bottom on phones
	local bottom = place.ListBottom
	local function box(inst: GuiObject, x: number, y: number, w: number, h: number)
		inst.Position = UDim2.fromScale((x + w / 2) / 1920, (y + h / 2) / 1080)
		inst.Size = UDim2.fromScale(w / 1920, h / 1080)
	end
	box(P.Panel, Layout.Clip.X, Layout.PanelTop, Layout.Clip.W, bottom - Layout.PanelTop)
	box(P.Clip, Layout.Clip.X, Layout.Clip.Top, Layout.Clip.W, bottom - Layout.Clip.Top)
	box(P.EdgeBottom, Layout.Clip.X, bottom - Layout.Edge, Layout.Clip.W, Layout.Edge)
	-- glyphs, touch areas, text bumps
	for _, g in self._glyphs do
		g.Visible = place.Glyphs
	end
	for _, t in { P.ActionTouch, P.CloseTouch } do
		(t :: GuiObject).Visible = place.Touch
	end
	local header = self._plain["Header.Daily"]
	if header ~= nil and header.P.Touch ~= nil then
		header.P.Touch.Visible = place.Touch
	end
	for _, c in self._cardOrder do
		if c.P.ClaimTouch ~= nil then
			c.P.ClaimTouch.Visible = place.Touch
		end
		if c.P.Count ~= nil then
			c.P.Count.TextSize = math.floor(22 * place.Count + 0.5)
		end
		for j, slot in c.P.Tiles do
			if slot.Def ~= nil then
				self:_paintTile(slot, slot.Def, j)
			end
		end
	end
	setp(P.DCount, "TextSize", math.floor(24 * place.DetailCount + 0.5))
	self:_touchSizes()
	self._strokesAt = self._t -- strokes follow the drawn scale (next step, once the sizes settle)
	self:_strokes()
	self:_placeContent()
end

-- touch areas >= 44 pt tall (Scale of their button)
function Binder._touchSizes(self: any)
	local place = self._place
	if place == nil or not place.Touch then
		return
	end
	local P = self._P
	local function grow(area: GuiObject?, designH: number, group: string)
		if area == nil then
			return
		end
		local drawn = place.Fit * place[group].Scale
		local k = math.max(1, 44 / math.max(1, designH * drawn))
		area.Size = UDim2.fromScale(math.max(1, k * 0.6), k)
	end
	grow(P.ActionTouch, 51.89, "Detail")
	grow(P.CloseTouch, 110.51, "Close")
	local header = self._plain["Header.Daily"]
	if header ~= nil then
		grow(header.P.Touch, 43.24, "List")
	end
	for _, c in self._cardOrder do
		grow(c.P.ClaimTouch, 36.6, "List")
	end
end

-- the drawn scale of a group (UIScale leaves UIStroke alone: strokes follow it)
function Binder._drawnScale(self: any, group: string): number
	local frame = self._P[group] :: GuiObject?
	if frame ~= nil and frame.AbsoluteSize.X > 1 then
		return frame.AbsoluteSize.X / 1920
	end
	local place = self._place
	return if place ~= nil then place.Fit * place[group].Scale else 1
end

function Binder._strokes(self: any)
	local P = self._P
	for _, g in { "List", "Detail", "Close" } do
		scaleStrokes(P[g], self:_drawnScale(g))
	end
	scaleStrokes(P.Fly, self:_drawnScale("List"))
	self._strokeScale = self:_drawnScale("List")
end

-- Content follows the scroll (board px; Clip's top-left = board (149.02, 290.92))
function Binder._placeContent(self: any)
	local h = self._contentH or Layout.Clip.Bottom
	;(self._P.Content :: GuiObject).Position = UDim2.fromOffset(960 - Layout.Clip.X, h / 2 - Layout.Clip.Top - self._scroll)
end

function Binder._layoutList(self: any)
	self:_placeContent()
end

------------------------------------------------------------------------------------------------
-- Buttons that hide until usable: Refresh (today's RESET), the task card's button
------------------------------------------------------------------------------------------------

function Binder._refreshButtons(self: any)
	local view = self._view
	local usable = false
	if type(view) == "table" and view.ResetUsed ~= true then
		for _, c in self._cardOrder do
			if c.Row.Kind == "Daily" and c.Row.State == "Open" then
				usable = true
			end
		end
	end
	local p = self._plain["Header.Daily"]
	if p ~= nil and usable ~= self._refreshOn then
		if self._shown and self._phase ~= "waiting" then
			ato(p.A, "Hide", if usable then 1 else 0, if usable then { 0.24, "Back", "Out" } else Motion.Hide, self._t, if usable then 0 else 0.22)
		else
			aset(p.A, "Hide", if usable then 1 else 0)
			wake(p.A, self._t, 0.05)
		end
	end
	self._refreshOn = usable
	local c = self:_card(self._sel)
	local kind = if c ~= nil then Layout.actionFor(c.Row, self._rerolls) else nil
	if kind ~= self._actionKind then
		self:_setAction(kind, false)
	end
end

------------------------------------------------------------------------------------------------
-- Step: the clock, the data poll, every motion
------------------------------------------------------------------------------------------------

function Binder.Step(self: any, dt: number)
	local d = if dt == dt then math.clamp(dt, 0, 0.25) else 0
	self._t += d
	local t = self._t
	if self._shown then
		if t >= self._pollAt then
			self._pollAt = t + 0.25
			self:_pollQuests()
			self:_pollSkip()
			if self._dirtyData then
				self:_refresh()
			end
		end
		if self._phase == "waiting" then
			local revealed = false
			local fn = self.Actions.Revealed
			if type(fn) == "function" then
				local ok, v = pcall(fn)
				revealed = ok and v == true
			else
				revealed = true
			end
			if revealed or t >= (self._waitUntil or 0) then
				self:_beginOpen()
			end
		elseif self._phase == "opening" and t >= (self._openEnd or 0) then
			self._phase = "open"
		elseif self._phase == "closing" and t >= (self._closeEnd or 0) and not self._closedBack then
			self._closedBack = true
			local back = self.Actions.Back
			if type(back) == "function" then
				pcall(back)
			end
		end
		-- SURE? lets go after 2 s
		if self._sure.Refresh > -math.huge and t > self._sure.Refresh then
			self._sure.Refresh = -math.huge
			local p = self._plain["Header.Daily"]
			if p ~= nil then
				ato(p.A, "Sure", 0, Motion.Sure, t)
				setp(p.P.RefreshLabel, "Text", "Refresh")
			end
		end
		if self._sure.Action > -math.huge and t > self._sure.Action then
			self._sure.Action = -math.huge
			ato(self._anim, "Sure", 0, Motion.Sure, t)
			setp(self._P.ActionLabel, "Text", if self._actionKind == "Claim" then "CLAIM" else "SKIP TASK")
		end
		-- lost answers let the screen go
		local pc = self._pending.Claim
		if pc ~= nil and t - pc.At > Motion.SendTimeout then
			self._pending.Claim = nil
		end
		local pr = self._pending.Reset
		if pr ~= nil and t - pr.At > Motion.SendTimeout then
			self._pending.Reset = nil
		end
		-- the M3 swap's middle: the task card takes the new task
		if self._swapAt ~= nil and t >= self._swapAt then
			self._swapAt = nil
			local a = self._anim
			self:_fillDetail(true)
			aset(a, "BodyDy", Motion.Select.WordsRise)
			ato(a, "BodyA", 1, { Motion.Select.WordsIn[1], "Cubic", "Out" }, t, 0, 0)
			ato(a, "BodyDy", 0, { Motion.Select.WordsIn[1], "Cubic", "Out" }, t)
			if self._swapPrevKind ~= self._detailKind then
				ato(a, "BanPop", 1, { Motion.Select.BannerPopTime, "Quad", "Out" }, t, 0, 0)
			end
		end
		-- folds reaching their middle
		for _, c in self._cardOrder do
			if c.SwapAt ~= nil and t >= c.SwapAt then
				self:_foldSwap(c)
			end
		end
		self:_stepFlies()
		-- the countdowns (once a second: a TextLabel's text, no motion)
		local second = math.floor(self:_serverNow())
		if second ~= self._lastSecond then
			self._lastSecond = second
			self:_writeTimers()
		end
		if self._strokesAt ~= nil and t > self._strokesAt then
			self._strokesAt = nil
			self:_strokes()
		end
	end
	-- the scroll value
	local y = aget(self._scrollA, "Y", self._scroll, t)
	if math.abs(y - self._scroll) > 0.001 then
		self._scroll = y
		self:_placeContent()
	end
	self:_renderAll(false)
end

function Binder._writeTimers(self: any)
	local dayLeft = self:_left("Day")
	local weekLeft = self:_left("Week")
	local dayText = Layout.hms(dayLeft)
	local warn = Motion.TimerWarn and Layout.underHour(dayLeft)
	for key, p in self._plain do
		if p.Kind == "Timer" then
			local text = if key == "Timer.Week" then Layout.days(weekLeft) else dayText
			for _, lab in { p.P.Time, p.P.TimeShadow } do
				setp(lab, "Text", text)
			end
			if key ~= "Timer.Week" then
				setp(p.P.Time, "TextColor3", if warn then C.Warn else C.White)
			end
		end
	end
	self:_writeDetailTime()
	local header = self._plain["Header.Track"]
	local view = self._view
	if header ~= nil and type(view) == "table" and type(view.Track) == "table" then
		local text = string.format("TIER %d/%d", whole(view.Track.Tier), math.max(1, whole(view.Track.Tiers)))
		for _, lab in { header.P.Info, header.P.InfoShadow } do
			setp(lab, "Text", text)
		end
	end
end

------------------------------------------------------------------------------------------------
-- Rendering (property writes only while something moves)
------------------------------------------------------------------------------------------------

function Binder._setBlur(self: any, size: number)
	-- live only: never in Edit / specs (it would blur the place)
	if not RunService:IsRunning() or Players.LocalPlayer == nil then
		return
	end
	local blur = self._blur
	if blur == nil or blur.Parent ~= Lighting then
		if size <= 0 then
			return
		end
		local found = Lighting:FindFirstChild(Tasks.BlurName)
		if found ~= nil and found:IsA("BlurEffect") then
			blur = found
		else
			local made = Instance.new("BlurEffect")
			made.Name = Tasks.BlurName
			made.Size = 0
			made.Parent = Lighting
			blur = made
		end
		self._blur = blur
	end
	local b = blur :: BlurEffect
	if math.abs(b.Size - size) > 0.01 then
		b.Size = size
	end
	b.Enabled = size > 0.01
end

function Binder._renderAll(self: any, force: boolean)
	local t = self._t
	local a = self._anim
	local P = self._P
	local O = Motion.Open
	local screenBusy = force or busy(a, t)
	if screenBusy then
		local bg = aget(a, "Bg", 1, t)
		setp(P.Scrim, "BackgroundTransparency", 1 - 0.22 * bg)
		if self._shown then
			self:_setBlur(O.BlurSize * bg)
		end
		local ov = if Motion.Overlay then aget(a, "Overlay", 1, t) else 0
		setp(P.Squares, "ImageTransparency", 1 - ov)
		setp(P.Squares, "Visible", ov > 0.001)
		local ox, oy = aget(a, "OvX", 0, t), aget(a, "OvY", 0, t)
		setp(P.Overlay, "Position", UDim2.new(0.5, ox, 0.5, oy))
		-- the TASKS panel
		local place = self._place
		local listA = aget(a, "ListA", 1, t)
		self._listA = listA
		applyFade(self._fade.ListShell, listA)
		if place ~= nil then
			local g = place.List
			setp(P.List, "Position", UDim2.fromOffset(g.X + aget(a, "ListDx", 0, t) * g.Scale, g.Y))
			local dg = place.Detail
			setp(P.Detail, "Position", UDim2.fromOffset(dg.X + aget(a, "DetailDx", 0, t) * dg.Scale, dg.Y))
		end
		local st = aget(a, "Stripes", 0, t)
		setp(P.Stripes, "Position", self._base.Stripes + UDim2.fromScale(st / 812.16, 0))
		local dst = aget(a, "DStripes", 0, t)
		setp(P.DStripes, "Position", self._base.DStripes + UDim2.fromScale(dst / 564.48, 0))
		-- the task card
		local detA = aget(a, "DetailA", 1, t)
		applyFade(self._fade.DetailShell, detA)
		local bodyA = aget(a, "BodyA", 1, t)
		applyFade(self._fade.DetailBody, detA * bodyA)
		local dy = aget(a, "BodyDy", 0, t)
		setp(P.DBody, "Position", self._base.DBody + UDim2.fromScale(0, dy / 1080))
		setp(P.DBannerPose, "Scale", 1 + Motion.Select.BannerPop * bump(aget(a, "BanPop", 0, t)))
		-- the task card's bar (its slanted end: a cap)
		local f = aget(a, "DProg", 0, t)
		local w = Layout.fillWidth(Layout.DetailBar, f)
		self:_bar(P.DFillClip, P.DFill, P.DCap, Layout.DetailBar, w, 330.36, 1334.58, detA * bodyA)
		-- the action button
		local actA = aget(a, "ActA", 0, t)
		applyFade(self._fade.Action, detA * actA)
		setp(P.Action, "Visible", actA > 0.01 and detA > 0.01)
		local sure = aget(a, "Sure", 0, t)
		setp(P.ActionSure, "ImageTransparency", 1 - sure * detA * actA)
		local lstroke = (P.ActionLabel :: Instance):FindFirstChildOfClass("UIStroke")
		setp(lstroke, "Color", mix(C.GreenStroke, C.SureStroke, sure))
		-- the X
		applyFade(self._fade.Close, aget(a, "CloseA", 1, t))
		setp(P.CloseBtn, "Visible", aget(a, "CloseA", 1, t) > 0.01)
	end
	-- buttons' hover / press / shake poses
	self:_renderButton(self._btn.Close, P.ClosePose, aget(a, "CloseS", 1, t), Motion.Hover.CloseGrow, nil, 121.25)
	self:_renderButton(self._btn.Action, P.ActionPose, aget(a, "ActS", 1, t), Motion.Hover.Grow, P.ActionLook, 206.4)
	-- the scroll bar and the edge fades (E8)
	self:_renderScrollBits()
	-- rows (all of them while the list's own fade moves; else only those that move)
	local listA = self._listA or 1
	local listMoved = force or listA ~= self._listDrawn
	self._listDrawn = listA
	for _, c in self._cardOrder do
		if listMoved or busy(c.A, t) then
			self:_renderCard(c, listA)
		end
	end
	for _, p in self._plain do
		if listMoved or busy(p.A, t) then
			self:_renderPlain(p, listA)
		end
	end
end

-- M4: 0.94 in 0.06 s (Quad In), back in 0.14 s (Back Out); 0..1 of the squash
local function pressOf(a: Anim, key: string, t: number): number
	local tw = a.V[key]
	if tw == nil then
		return 0
	end
	local age = t - tw.At
	if age >= 0 and age < Motion.Press.Down then
		return ease("Quad", "In", age / Motion.Press.Down)
	elseif age >= Motion.Press.Down and age < Motion.Press.Down + Motion.Press.Up then
		return 1 - ease("Back", "Out", (age - Motion.Press.Down) / Motion.Press.Up)
	end
	return 0
end

-- a refusal: the Look shakes sideways 7 px for 0.25 s (board px of a `width` px button)
local function shakeOf(a: Anim, key: string, t: number): number
	local sh = a.V[key]
	if sh == nil then
		return 0
	end
	local u = (t - sh.At) / Motion.Shake[1]
	return if u >= 0 and u < 1 then Motion.Shake.Amplitude * math.sin(u * math.pi * 6) * (1 - u) else 0
end

function Binder._renderButton(self: any, a: Anim, pose: UIScale, base: number, grow: number, look: GuiObject?, width: number)
	local t = self._t
	if not busy(a, t) and not busy(self._anim, t) then
		return
	end
	local hover = aget(a, "Hover", 0, t)
	local p = pressOf(a, "Press", t)
]====]
return "TK_Tasks part 2/3: " .. #v.Value
