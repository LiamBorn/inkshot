local f = game.ServerStorage:FindFirstChild("ImportStage")
if not f then f = Instance.new("Folder"); f.Name = "ImportStage"; f.Archivable = true; f.Parent = game.ServerStorage end
local v = f:FindFirstChild("TK_Tasks")
if not v then v = Instance.new("StringValue"); v.Name = "TK_Tasks"; v.Archivable = true; v.Parent = f end
v.Value = v.Value .. [====[	setp(pose, "Scale", base * (1 + grow * hover - (1 - Motion.Press.Scale) * p))
	if look ~= nil then
		setp(look, "Position", UDim2.fromScale(0.5 + shakeOf(a, "Shake", t) / width, 0.5))
	end
end

function Binder._renderScrollBits(self: any)
	local P = self._P
	local t = self._t
	local max = self:_maxScroll()
	local y = self._scroll
	local edges = Motion.EdgeFade and max > 0
	setp(P.EdgeTop, "Visible", edges and y > 2 and (self._listA or 1) > 0.5)
	setp(P.EdgeBottom, "Visible", edges and y < max - 2 and (self._listA or 1) > 0.5)
	-- the 6 px bar while it moves (0.12 in, 0.40 out after 0.7 s)
	local on = self._barUntil ~= nil and t < self._barUntil and max > 0
	local want = if on then 0.1 else 1
	if self._barWant ~= want then
		self._barWant = want
		ato(self._scrollA, "Bar", if on then 1 else 0, if on then { Motion.Scroll.BarIn, "Quad", "Out" } else { Motion.Scroll.BarOut, "Quad", "Out" }, t)
	end
	local barA = aget(self._scrollA, "Bar", 0, t)
	setp(P.ScrollBar, "BackgroundTransparency", 1 - 0.9 * barA)
	if barA > 0.001 then
		local viewH = self:_listBottom() - Layout.Clip.Top
		local trackH = viewH - 12
		local barH = math.max(40, trackH * viewH / (viewH + max))
		local top = Layout.Clip.Top + 6 + (if max > 0 then (trackH - barH) * y / max else 0)
		setp(P.ScrollBar, "Size", UDim2.fromScale(6 / 1920, barH / 1080))
		setp(P.ScrollBar, "Position", UDim2.fromScale((Layout.Clip.X + Layout.Clip.W - 9) / 1920, (top + barH / 2) / 1080))
	end
end

-- a bar's fill: the clip shows `w` px of the fixed fill picture, the cap draws its slanted end
function Binder._bar(self: any, clip: GuiObject, fill: ImageLabel, cap: ImageLabel, bar: any, w: number, boxW: number, boxX: number, alpha: number)
	local visible = w > 0.01 and alpha > 0.01
	setp(clip, "Visible", visible)
	setp(cap, "Visible", visible)
	if not visible then
		return
	end
	-- the clip's box: from ClipLeft to the fill's bottom-right corner (Scale of the bar box)
	local clipW = (bar.Left - bar.ClipLeft) + w
	local parentW = boxW
	local left = bar.ClipLeft - boxX
	setp(clip, "Size", UDim2.new(clipW / parentW, 0, (clip :: GuiObject).Size.Y.Scale, 0))
	setp(clip, "Position", UDim2.new((left + clipW / 2) / parentW, 0, (clip :: GuiObject).Position.Y.Scale, 0))
	local capX = bar.Left - boxX + w
	setp(cap, "Position", UDim2.new((capX + bar.Slant / 2) / parentW, 0, (cap :: GuiObject).Position.Y.Scale, 0))
	setp(fill, "ImageTransparency", 1 - alpha)
	setp(cap, "ImageTransparency", 1 - alpha)
	-- the gradient spans what shows (fill0 -> fill1)
	local fullPx = (fill :: GuiObject).Size.X.Offset
	local k = math.clamp((w + (bar.Left - bar.ClipLeft)) / math.max(1, fullPx), 0.02, 1)
	local grad = fill:FindFirstChildOfClass("UIGradient")
	if grad ~= nil and math.abs((grad:GetAttribute("K") or -1) - k) > 0.002 then
		grad:SetAttribute("K", k)
		grad.Color = if k >= 0.999 then ColorSequence.new(C.Fill0, C.Fill1) else ColorSequence.new({
			ColorSequenceKeypoint.new(0, C.Fill0), ColorSequenceKeypoint.new(k, C.Fill1), ColorSequenceKeypoint.new(1, C.Fill1),
		})
	end
end

function Binder._renderCard(self: any, c: Card, listA: number)
	local t = self._t
	local a = c.A
	local q = c.P
	local row = c.Row
	local alpha = aget(a, "Alpha", 1, t) * listA
	local fold = aget(a, "Fold", 1, t)
	local hover = aget(a, "Hover", 0, t)
	local sel = aget(a, "Sel", 0, t)
	local dim = aget(a, "Dim", 0, t)
	local dx = aget(a, "Dx", 0, t)
	-- the row's box: the fold squashes it around its middle (images squash, words fade)
	local x, y, w, h = cardBox(c.Top)
	setp(c.Frame, "Position", UDim2.fromOffset(x + w / 2 + dx, y + h / 2))
	setp(c.Frame, "Size", UDim2.fromOffset(w, h * math.max(0.001, fold)))
	-- M2 / M3 / M4 poses
	local pop = 0
	local popTw = a.V.Pop
	if popTw ~= nil and t >= popTw.At and t < popTw.At + popTw.Dur then
		pop = bump((t - popTw.At) / popTw.Dur)
	end
	setp(c.Pose, "Scale", 1 + Motion.CardGrow * hover + Motion.Select.PopScale * pop - 0.03 * pressOf(a, "Press", t))
	local wordsA = alpha * fold
	setp(q.Base, "ImageTransparency", 1 - alpha)
	setp(q.HoverLook, "ImageTransparency", 1 - alpha * hover * (1 - sel))
	setp(q.PickedLook, "ImageTransparency", 1 - alpha * sel)
	setp(q.Body, "ImageTransparency", 1 - alpha)
	setp(q.Body, "ImageColor3", mix(WHITE, C.BodyDone, dim))
	setp(q.Icon, "ImageTransparency", 1 - alpha)
	if row.Tier ~= nil then
		setp(q.RingStroke, "Transparency", 1 - alpha)
		setp(q.RingNum, "TextTransparency", 1 - wordsA)
	end
	setp(q.Task, "TextTransparency", 1 - wordsA)
	setp(q.Task, "TextColor3", mix(C.Task, C.TaskDone, dim))
	-- the count + bar fade on a finished card (COMPLETE / CLAIMED takes their place); a locked tier has no bar
	local finished = row.State == "Claimed" or (row.Kind == "Weekly" and row.State == "Done")
	local barA = if row.NoBar or row.State == "Locked" then 0 elseif finished then 1 - dim else 1
	local countA = if finished then 1 - dim else 1
	setp(q.Count, "TextTransparency", 1 - wordsA * countA)
	local countPop = 0
	local cp = a.V.CountPop
	if cp ~= nil and t >= cp.At and t < cp.At + cp.Dur then
		countPop = bump((t - cp.At) / cp.Dur)
	end
	local cs = math.floor(22 * (if self._place ~= nil then self._place.Count else 1) * (1 + Motion.Done.CountScale * countPop) + 0.5)
	setp(q.Count, "TextSize", cs)
	setp(q.Track, "ImageTransparency", 1 - alpha * barA)
	local prog = aget(a, "Prog", 0, t)
	self:_bar(q.FillClip, q.Fill, q.Cap, Layout.CardBar, if barA > 0 then Layout.fillWidth(Layout.CardBar, prog) else 0, Layout.CardBox.W, Layout.CardBox.X, alpha * barA)
	-- tiles (greyed with the card: their colours toward grey)
	for _, slot in q.Tiles do
		if slot.Tile ~= nil and slot.Tile.Visible then
			setp(slot.Tile, "BackgroundTransparency", 1 - alpha)
			if slot.Grad ~= nil and slot.Colors ~= nil then
				local grey = Color3.fromRGB(150, 150, 150)
				local k = 0.65 * dim
				local want = ColorSequence.new(mix(slot.Colors[1], grey, k), mix(slot.Colors[2], grey, k))
				if slot.LastDim ~= k then
					slot.LastDim = k
					slot.Grad.Color = want
				end
			end
			setp(slot.Icon, "ImageTransparency", 1 - alpha)
			setp(slot.Icon, "ImageColor3", mix(WHITE, Color3.fromRGB(200, 200, 200), dim))
			setp(slot.Word, "TextTransparency", 1 - alpha)
		end
		if slot.Amount ~= nil and slot.Amount.Visible then
			setp(slot.Amount, "TextTransparency", 1 - wordsA)
			setp(slot.AmountStroke, "Transparency", 1 - wordsA)
		end
	end
	-- CLAIM (pops up over the bar) and CLAIMED / COMPLETE
	local claimA = aget(a, "ClaimA", 0, t)
	local claimS = aget(a, "ClaimS", 0, t)
	local claimOn = claimA > 0.01 and alpha > 0.01
	setp(q.ClaimBtn, "Visible", claimOn)
	if claimOn and q.ClaimLook ~= nil then
		local ca = alpha * claimA
		for _, part in (q.ClaimLook :: Instance):GetChildren() do
			if part:IsA("ImageLabel") then
				setp(part, "ImageTransparency", if part.Name == "Shadow" then 1 - 0.25 * ca else 1 - ca)
			elseif part:IsA("TextLabel") then
				setp(part, "TextTransparency", 1 - ca)
				setp(part:FindFirstChildOfClass("UIStroke"), "Transparency", 1 - ca)
			end
		end
		setp(q.ClaimPose, "Scale", claimS * (1 - (1 - Motion.Press.Scale) * pressOf(a, "ClaimPress", t)))
		setp(q.ClaimLook, "Position", UDim2.fromScale(0.5 + shakeOf(a, "ClaimShake", t) / 199.76, 0.5))
	end
	local doneA = aget(a, "DoneA", 0, t)
	local doneOn = doneA > 0.01 and alpha > 0.01
	setp(q.Done, "Visible", doneOn)
	if doneOn then
		setp(q.DoneCheck, "ImageTransparency", 1 - alpha * doneA)
		setp(q.DoneWord, "TextTransparency", 1 - wordsA * doneA)
		setp(q.DonePose, "Scale", aget(a, "DoneS", 1, t))
	end
	-- E5: the shine band crosses once
	local sh = aget(a, "Shine", -2, t)
	local shineOn = sh > -1 and sh < 1 and alpha > 0.01
	setp(q.Shine, "Visible", shineOn)
	if shineOn and q.ShineBand ~= nil then
		q.ShineBand.Offset = Vector2.new(sh, 0)
	end
end

function Binder._renderPlain(self: any, p: Plain, listA: number)
	local t = self._t
	local a = p.A
	local alpha = aget(a, "Alpha", 1, t) * listA
	local dx = aget(a, "Dx", 0, t)
	local frame = p.Frame
	local b = if p.Kind == "Timer" then Layout.TimerBox elseif p.Kind == "Header" then Layout.HeaderBox else Layout.DividerBox
	setp(frame, "Size", UDim2.fromOffset(b.W, b.H))
	setp(frame, "Position", UDim2.fromOffset(b.X + b.W / 2 + dx, p.Top + b.DY + b.H / 2))
	applyFade(p.Fade, alpha)
	if p.Kind == "Header" then
		local q = p.P
		local pop = 0
		local tw = a.V.Pop
		if tw ~= nil and t >= tw.At and t < tw.At + tw.Dur then
			pop = bump((t - tw.At) / tw.Dur)
		end
		setp(q.LabelPose, "Scale", 1 + Motion.Jump.Pop * pop)
		if q.Refresh ~= nil then
			local hide = aget(a, "Hide", 1, t)
			setp(q.Refresh, "Visible", hide > 0.01 and alpha > 0.01)
			local sure = aget(a, "Sure", 0, t)
			setp(q.RefreshSure, "ImageTransparency", 1 - sure * alpha * hide)
			setp(q.RefreshStroke, "Color", mix(C.RefreshStroke, C.SureStroke, sure))
			-- hover 5 %, press 0.94, the hide shrink (0.16 Quad In)
			local hover = aget(a, "Hover", 0, t)
			setp(q.RefreshPose, "Scale", (0.6 + 0.4 * hide) * (1 + Motion.Hover.Grow * hover - (1 - Motion.Press.Scale) * pressOf(a, "Press", t)))
			setp(q.RefreshLook, "Position", UDim2.fromScale(0.5 + shakeOf(a, "Shake", t) / 164.16, 0.5))
			-- hidden parts keep transparency 1 (the fade set leaves them)
			if hide < 0.999 then
				for _, part in (q.Refresh :: Instance):GetDescendants() do
					if part:IsA("ImageLabel") and part.Name ~= "Sure" then
						setp(part, "ImageTransparency", 1 - alpha * hide)
					elseif part:IsA("TextLabel") then
						setp(part, "TextTransparency", 1 - alpha * hide)
					elseif part:IsA("UIStroke") then
						setp(part, "Transparency", 1 - alpha * hide)
					end
				end
			end
		end
	end
end

------------------------------------------------------------------------------------------------
-- Public extras
------------------------------------------------------------------------------------------------

-- D28: the lobby's quest row opens TASKS on that quest ("Weekly", slot); while shown it selects + scrolls now
function Binder.Focus(self: any, kind: string, slot: number): boolean
	if not self._shown then
		self._focusAsk = { Kind = kind, Slot = slot }
		return true
	end
	for _, c in self._cardOrder do
		if c.Row.Kind == kind and c.Row.Slot == slot then
			self:_setSel(c.Key, true)
			self:_ensureVisible(c)
			return true
		end
	end
	return false
end

function Binder.Select(self: any, key: string): boolean
	if self._cards[key] == nil then
		return false
	end
	self:_setSel(key, self._shown)
	return true
end

function Binder.Hover(self: any, name: string, on: boolean)
	local key = string.match(name, "^Card%.(.+)$")
	if key ~= nil then
		local c = self._cards[key]
		if c ~= nil then
			c.Over = on
			ato(c.A, "Hover", if on then 1 else 0, Motion.CardHover, self._t)
		end
		return
	end
	self:_hoverButton(name, on)
end

function Binder.Press(self: any, name: string): boolean
	return self:_press(name)
end

function Binder.Inspect(self: any): { [string]: any }
	local P = self._P
	local t = self._t
	local rows = {}
	for _, c in self._cardOrder do
		local q = c.P
		table.insert(rows, {
			Key = c.Key, Section = c.Row.Section, Text = q.Task and q.Task.Text, Count = q.Count and q.Count.Text,
			State = c.Row.State, Claim = q.ClaimBtn ~= nil and q.ClaimBtn.Visible, Done = q.Done ~= nil and q.Done.Visible,
			DoneWord = q.DoneWord and q.DoneWord.Text, Top = c.Top, Picked = aget(c.A, "Sel", 0, t) > 0.5,
			Hover = aget(c.A, "Hover", 0, t) > 0.5, Tier = c.Row.Tier, Prog = aget(c.A, "Prog", 0, t),
			Tiles = (function()
				local out = {}
				for j, slot in q.Tiles do
					if slot.Tile ~= nil and slot.Tile.Visible and slot.Def ~= nil then
						table.insert(out, { Slot = j, Kind = slot.Def.Kind, Amount = slot.Def.Amount, ItemId = slot.Def.ItemId, Image = slot.Icon and slot.Icon.Image })
					end
				end
				return out
			end)(),
		})
	end
	local timers = {}
	for key, p in self._plain do
		if p.Kind == "Timer" and p.P.Time ~= nil then
			timers[key] = { Text = p.P.Time.Text, Warn = p.P.Time.TextColor3 == C.Warn }
		end
	end
	local header = self._plain["Header.Daily"]
	return {
		Design = "Tasks",
		Device = self._device,
		Shown = self._shown,
		Phase = self._phase,
		Selected = self._sel,
		Rows = rows,
		Sections = if self._list ~= nil then self._list.Order else {},
		Scroll = self._scroll,
		MaxScroll = self:_maxScroll(),
		Timers = timers,
		Detail = {
			Kind = P.DKind.Text, Title = P.DTitle.Text, Pays = P.DPays.Text, Count = P.DCount.Text, Time = P.DTime.Text,
			Action = self._actionKind, ActionVisible = P.Action.Visible, ActionLabel = P.ActionLabel.Text,
			Prog = aget(self._anim, "DProg", 0, t),
		},
		Refresh = {
			Usable = self._refreshOn == true,
			Visible = header ~= nil and header.P.Refresh ~= nil and header.P.Refresh.Visible,
			Label = header ~= nil and header.P.RefreshLabel ~= nil and header.P.RefreshLabel.Text or nil,
		},
		Rerolls = self._rerolls,
		Pending = { Claim = self._pending.Claim ~= nil, Reset = self._pending.Reset ~= nil, Skip = self._pending.Skip ~= nil },
		Flies = #self._flies,
		Glyphs = #self._glyphs > 0 and self._glyphs[1].Visible,
		Place = if self._place ~= nil then { Fit = self._place.Fit, List = self._place.List.Scale, Detail = self._place.Detail.Scale, Board = self._place.BoardSize } else nil,
		Blur = if self._blur ~= nil then self._blur.Size else 0,
		Sounds = table.clone(self._sounds),
		Notes = table.clone(self._notes),
		Clock = t,
		StrokeScale = self._strokeScale,
		Switches = { Shine = Motion.Shine, Overlay = Motion.Overlay, TimerWarn = Motion.TimerWarn, EdgeFade = Motion.EdgeFade, PassSection = Motion.PassSection, WeeklyCards = Motion.WeeklyCards },
	}
end

function Binder.Destroy(self: any)
	self:_bindPad(false)
	for _, conn in self._conns do
		conn:Disconnect()
	end
	table.clear(self._conns)
	for _, fl in self._flies do
		fl.Frame:Destroy()
	end
	self._flies = {}
	for _, inst in self._made do
		inst:Destroy()
	end
	table.clear(self._made)
	self._cards = {}
	self._plain = {}
	self._cardOrder = {}
	if self._blur ~= nil then
		self._blur.Enabled = false
		self._blur.Size = 0
	end
	self._shown = false
end

return table.freeze(Tasks)
]====]
return "TK_Tasks part 3/3: " .. #v.Value
