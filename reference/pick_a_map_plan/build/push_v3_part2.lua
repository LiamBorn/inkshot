-- push_v3_part2.lua (make_v3.py): replays the fork's edits on the live MapVotingScreenV2 source (Edit mode).
local stage = game.ServerStorage:FindFirstChild('ImportStage') or Instance.new('Folder')
stage.Name = 'ImportStage'; stage.Parent = game.ServerStorage
local holder = stage:FindFirstChild('PickAMapV3') or Instance.new('StringValue')
holder.Name = 'PickAMapV3'; holder.Parent = stage
local screens = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local src = holder.Value
if #src == 0 then return 'part 1 missing' end
local function count(s, needle) local n, at = 0, 1 while true do local i = string.find(s, needle, at, true) if not i then return n end n += 1 at = i + 1 end end
local OPS = {
{ "rep", [=====[
		_label = "VOTING",]=====], [=====[
]=====], [=====[
		_label = "PICK A MAP",]=====] },
{ "rep", [=====[
		_country = nil,
		_destroyed = false,
	}]=====], [=====[
]=====], [=====[
		_country = nil,
		_destroyed = false,
		_selected = nil,
		_fillKey = nil,
		_trackKey = nil,
		_hintKey = nil,
	}]=====] },
{ "rep", [=====[
	if not self:_canPress() then
		self:_sound(UiFx.Sounds.Error) -- B5: locked: nothing is sent
		return false
	end]=====], [=====[
]=====], [=====[
	if not self:_canPress() then
		self:_sound(UiFx.Sounds.Error) -- B5: locked: nothing is sent
		card.ShakeAt = self._t -- (PickAMap) M12
		return false
	end]=====] },
{ "rep", [=====[
		if matches then
			self._pending = nil
		end
	end
	self._refusedAt = self._t]=====], [=====[
]=====], [=====[
		if matches then
			self._pending = nil
			for _, card in self._cards do
				if card.Option ~= nil and card.Option.Id == pending then
					card.ShakeAt = self._t -- (PickAMap) M12: the refused card shakes
				end
			end
		end
	end
	self._refusedAt = self._t]=====] },
{ "rep", [=====[
		local image = card.Picture
		if image ~= nil and image.Image ~= picture then
			image.Image = picture
		end]=====], [=====[
]=====], [=====[
		for _, image in card.Pictures do -- (PickAMap) the Rest picture and the Selected one
			if image.Image ~= picture then
				image.Image = picture
			end
		end]=====] },
{ "rep", [=====[
		if card.Name ~= nil then
			setText((card.Name :: Unit).Text, option.Name)
		end]=====], [=====[
]=====], [=====[
		if card.Name ~= nil then
			setText((card.Name :: Unit).Text, string.upper(option.Name)) -- (PickAMap) D6: upper-case, as drawn
		end]=====] },
{ "rep", [=====[
			Size = CARD,
			Random = self._random or Random.new(),]=====], [=====[
]=====], [=====[
			Size = CARD,
			Tag = PICKAMAP_TAG,
			Random = self._random or Random.new(),]=====] },
{ "rep", [=====[
	local stash = self._stash.Drop
	if stash == nil or #drops == 0 then
		return
	end]=====], [=====[
]=====], [=====[
	local stash = self._stash.Drop
	if stash == nil or #drops == 0 or MapVotingScreenV2.InkFx ~= true then -- (PickAMap) D9: no ink
		return
	end]=====] },
{ "region", [=====[
function MapVotingScreenV2._setLabel(self: MapVotingScreenV2, text: string)]=====], [=====[
function MapVotingScreenV2._roulettePick(self: MapVotingScreenV2): number?]=====], [=====[
function MapVotingScreenV2._setLabel(self: MapVotingScreenV2, text: string)
	self._label = text -- (PickAMap) PICK A MAP and NEXT! are two labels: _drawTitle swaps them
end

-- (PickAMap) D2: the card wearing the Selected look: the winner once revealed; the roulette's hop; the hovered / pad-focused
-- card while the vote is open; else your vote's card (one card at a time).
function MapVotingScreenV2._selectedIndex(self: MapVotingScreenV2, view: ModeView): number?
	if self._revealed and self._winnerIndex ~= nil then
		return self._winnerIndex
	end
	local hop = self:_roulettePick()
	if hop ~= nil then
		return hop
	end
	if self:_canPress() then
		for index = 1, self._count do
			local card = self._cards[index]
			if card ~= nil and card.HoverTarget > 0 and card.Option ~= nil then
				return index
			end
		end
	end
	for index, option in view.Options do
		if index <= self._count and option.Mine then
			return index
		end
	end
	return nil
end

function MapVotingScreenV2._draw(self: MapVotingScreenV2, view: ModeView, dt: number)
	local t = self._t
	local v = t - self._openedAt
	local force = t < self._forceUntil
	self:_layoutDevice()
	self._selected = self:_selectedIndex(view)
	self:_drawTitle(v)
	for index, card in self._cards do
		self:_drawCard(card, index, view, v, dt, force)
	end
	self:_drawVoters(v, force)
	self:_drawBar(view, v, force)
	self:_drawBurst(force)
	self:_drawVersion()
	self:_drawHints(v, force)
end

-- M1: PICK A MAP fades in (0.20 Quad Out) and drops 24 px (0.26 Cubic Out); M10: it shrinks to x0.8 and fades (0.12 Quad
-- In) as NEXT! stamps in (fades in 0.10 from 0.10, 1.35 -> 0.97 in 0.16 Quad Out -> 1 in 0.10). C3: one option = NEXT!.
function MapVotingScreenV2._drawTitle(self: MapVotingScreenV2, v: number)
	local p = self._p
	local t = self._t
	local force = t < self._forceUntil
	local revealAt = self._revealAt
	local rt = if self._revealed and revealAt ~= nil then t - revealAt elseif self._count < 2 then math.huge else -1
	local open = outQuad(v / 0.2)
	local title = p.Label
	if title ~= nil then
		local alpha, scale = open, 1
		if rt >= 0 then
			local u = rt / 0.12
			alpha *= 1 - inQuad(u)
			scale = lerp(1, 0.8, inQuad(u))
		end
		local drop = (1 - outCubic(v / 0.26)) * 24
		setVisible(title.Frame, alpha > 0.01)
		setAlpha(title.Group, alpha, force)
		setScale(title.Pose, scale)
		local tp = title.Position
		setPosition(title.Frame, UDim2.new(tp.X.Scale, tp.X.Offset, tp.Y.Scale - drop / HEADER_H, tp.Y.Offset))
	end
	local nxt = p.Next
	if nxt ~= nil then
		local alpha, scale = 0, 1.35
		if rt >= 0 then
			local u = rt - 0.1
			alpha = clamp01(u / 0.1) * open
			scale = if u < 0.16 then lerp(1.35, 0.97, outQuad(u / 0.16)) else lerp(0.97, 1, outCubic((u - 0.16) / 0.1))
		end
		setVisible(nxt.Frame, alpha > 0.01)
		setAlpha(nxt.Group, alpha, force)
		setScale(nxt.Pose, scale)
	end
end

]=====] },
{ "rep", [=====[
	return v - (0.3 + 0.12 * (index - 1))]=====], [=====[
]=====], [=====[
	return v - (0.18 + 0.07 * (index - 1)) -- (PickAMap) M1: 0.18 + 0.07 i]=====] },
{ "region", [=====[
function MapVotingScreenV2._drawCard(self: MapVotingScreenV2, card: Card, index: number, view: ModeView, v: number, dt: number, force: boolean)]=====], [=====[
function MapVotingScreenV2._splatFor(self: MapVotingScreenV2, userId: number, mine: boolean): Splat?]=====], [=====[
function MapVotingScreenV2._drawCard(self: MapVotingScreenV2, card: Card, index: number, view: ModeView, v: number, dt: number, force: boolean)
	local option = card.Option
	if option == nil then
		setVisible(card.Frame, false)
		setVisible(card.Pick, false)
		return
	end
	setVisible(card.Pick, true)
	local t = self._t
	local low = self._low
	local holder = self._holderBox
	local W, H = CARD.X, CARD.Y
	-- M1: the card fades in (0.18 Quad Out), rises 46 px and grows 0.94 -> 1 (0.28 Cubic Out), left -> right
	local ct = self:_cardTime(card, index, v)
	local fade = outQuad(ct / 0.18)
	local grow = outCubic(ct / 0.28)
	local scale = lerp(0.94, 1, grow)
	local rise = (1 - grow) * 46
	-- M3: press
	if card.PressAt ~= nil then
		scale *= press(t - (card.PressAt :: number))
	end
	-- M10: the winner x1.06 and 8 px up (0.45 Back Out); the others x0.94 and dimmed 55 % (0.30 Cubic Out)
	local dim = 0
	local revealAt = self._revealAt
	local revealed = self._revealed and revealAt ~= nil
	local rt = if revealed then t - (revealAt :: number) else -1
	if revealed then
		if index == self._winnerIndex then
			scale *= lerp(1, 1.06, outBack(rt / 0.45, 1.70158))
			rise -= 8 * outCubic(rt / 0.45)
		else
			scale *= lerp(1, 0.94, outCubic(rt / 0.3))
			dim = 0.55 * outCubic(rt / 0.3)
		end
	end
	-- M12: a press after the lock / a refused vote: ±6 px, 3 swings in 0.24 s
	local shake = 0
	local shakeAt = card.ShakeAt
	if shakeAt ~= nil then
		local u = (t - shakeAt) / 0.24
		if u >= 0 and u < 1 then
			shake = 6 * math.sin(u * math.pi * 6) * (1 - u)
		end
	end
	-- (a card with an option stays Visible, so a gamepad selection made as the screen shows survives the entrance)
	setVisible(card.Frame, true)
	setScale(card.Pose, if fade > 0.01 then scale else 0.001)
	local base = card.Position
	setPosition(card.Frame, UDim2.new(base.X.Scale + shake / holder.W, base.X.Offset, base.Y.Scale + rise / holder.H, base.Y.Offset))
	setSize(card.Frame, card.Size)
	-- M2: the Selected look (one card at a time, D2), E3 its shine
	local target = if self._selected == index then 1 else 0
	if target ~= card.SelTarget then
		card.SelFrom = selValue(card, t)
		card.SelTarget = target
		card.SelAt = t
		if target == 1 then
			card.ShineAt = t
		end
	end
	local p = selValue(card, t)
	card.Sel = p
	local kx, ky, dy = 1 + (SEL_SX - 1) * p, 1 + (SEL_SY - 1) * p, SEL_DY * p
	local function place(object: GuiObject?, b: Box)
		if object ~= nil then
			setPosition(object, UDim2.fromScale(b.X * kx / W, (H - (H - b.Y) * ky - dy) / H))
			setSize(object, UDim2.fromScale(b.W * kx / W, b.H * ky / H))
		end
	end
	place(card.RestLook, card.RestBox)
	place(card.SelLook, card.SelBox)
	setVisible(card.RestLook, fade * (1 - p) > 0.003)
	setAlpha(card.RestGroup, fade * (1 - p), force)
	setVisible(card.SelLook, fade * p > 0.003)
	setAlpha(card.SelGroup, fade * p, force)
	-- the content (name, tag, voters, REPLAY!) grows x1.085 about the card's bottom-left, 3.6 px up
	local look = 1 + LOOK_GROW * p
	setScale(card.Look, look)
	local content = card.Content
	if content ~= nil then
		setPosition(content, UDim2.fromScale(look / 2, (H - H * look / 2 - LOOK_DY * p) / H))
	end
	-- M10 / E4: the winner's glow, 0 -> 55 % (0.16) -> 25 % (0.50); low graphics: none
	local glow = card.WinGlow
	if glow ~= nil then
		local a = 0
		if revealed and index == self._winnerIndex and not low then
			a = if rt < 0.16 then outQuad(rt / 0.16) else lerp(1, 0.4545, outCubic((rt - 0.16) / 0.5))
		end
		place(glow, card.GlowBox)
		setVisible(glow, a > 0.01)
		setAlpha(card.WinGlowGroup, a, force)
	end
	-- M10: the others' pictures darken
	if math.abs(dim - card.DimNow) > 1e-3 or (force and dim > 0) then
		card.DimNow = dim
		local k = 1 - dim
		for _, tint in card.Tints do
			local c = tint.Color
			local value = Color3.new(c.R * k, c.G * k, c.B * k)
			if tint.Image.ImageColor3 ~= value then
				tint.Image.ImageColor3 = value
			end
		end
	end
	-- M15 / I1: the map picture drifts in its overscan (both looks); none without a picture or on low graphics
	for k, picture in card.Pictures do
		local centre = if k == 1 then card.PicturePosition else card.SelPicturePosition
		local sx = if k == 1 then 1 else SEL_DRIFT.X
		local sy = if k == 1 then 1 else SEL_DRIFT.Y
		setVisible(picture, card.PictureShown)
		if card.DriftX > 0 and card.PictureShown and not low then
			local ddx = card.DriftX * sx * math.sin(t * 2 * math.pi / DRIFT_PERIOD_X + card.PhaseX)
			local ddy = card.DriftY * sy * math.cos(t * 2 * math.pi / DRIFT_PERIOD_Y + card.PhaseY)
			setPosition(picture, UDim2.new(centre.X.Scale + ddx, centre.X.Offset, centre.Y.Scale + ddy, centre.Y.Offset))
		else
			setPosition(picture, centre)
		end
	end
	-- the name, the mode tag and REPLAY! fade with the card (dimmed with the losers); E7: REPLAY! sways ±3°, ±4 %
	local contentAlpha = fade * (1 - dim * 0.8)
	local name = card.Name
	if name ~= nil then
		setVisible(name.Frame, contentAlpha > 0.01)
		setAlpha(name.Group, contentAlpha, force)
	end
	local tag = card.Tag
	if tag ~= nil then
		setVisible(tag.Frame, option.Mode ~= "" and contentAlpha > 0.01)
		setAlpha(tag.Group, contentAlpha, force)
	end
	local replay = card.Replay
	if replay ~= nil then
		setVisible(replay.Frame, option.Replay and contentAlpha > 0.01)
		setAlpha(replay.Group, contentAlpha, force)
		setScale(replay.Pose, 1 + 0.04 * math.sin(v * 6.4))
		setRotation(replay.Frame, replay.Rotation + 3 * math.sin(v * 3.2))
	end
	-- M15: a glint crosses each card every 4.5 s (cards 0.6 s apart, a 0.7 s pass); E3: the Selected look's shine, one
	-- 0.52 s Cubic InOut sweep 0.06 s after it is chosen (D18). Low graphics: neither.
	local function sweep(glint: GuiObject?, group: FadeGroup, rest: UDim2, u: number?)
		if glint == nil then
			return
		end
		if u == nil or low then
			setVisible(glint, false)
			return
		end
		setVisible(glint, true)
		setAlpha(group, math.sin(math.pi * u), true)
		setPosition(glint, UDim2.new(-0.25 + inOutCubic(u) * 1.5, 0, rest.Y.Scale, rest.Y.Offset))
	end
	local phase = ((v - 1.6 - (index - 1) * 0.6) % 4.5 + 4.5) % 4.5
	sweep(card.Glint, card.GlintGroup, card.GlintPosition, if v > 1.6 and phase < 0.7 and p < 0.5 then phase / 0.7 else nil)
	local shineAt = card.ShineAt
	local su = if shineAt ~= nil then (t - shineAt - 0.06) / 0.52 else -1
	sweep(card.SelGlint, card.SelGlintGroup, card.SelGlintPosition, if su >= 0 and su < 1 and p > 0.5 then su else nil)
	-- the "+N" splat (V5 / D8)
	self:_drawPlus(card, index, v)
end

]=====] },
{ "region", [=====[
function MapVotingScreenV2._drawBar(self: MapVotingScreenV2, view: ModeView, v: number, force: boolean)]=====], [=====[
function MapVotingScreenV2._drawBurst(self: MapVotingScreenV2, force: boolean)]=====], [=====[
function MapVotingScreenV2._drawBar(self: MapVotingScreenV2, view: ModeView, v: number, force: boolean)
	local p = self._p
	-- M1: the underline draws out from its centre (0.30 Cubic Out, delay 0.12)
	local ou = outCubic((v - 0.12) / 0.3)
	local trackWindow = p.TrackWindow
	if trackWindow ~= nil then
		local key = math.floor(ou * 400 + 0.5)
		if key ~= self._trackKey then
			self._trackKey = key
			trackWindow.Transparency = windowSequence(0.5 - ou / 2, 0.5 + ou / 2)
		end
	end
	setVisible(p.Track, ou > 0.005)
	local fill = p.Fill
	if fill == nil then
		return
	end
	-- M7: the fill opens from the centre over the vote (Linear, from the server's EndsAt - 10)
	local duration = VoteModel.voteSeconds()
	local elapsed, fraction = VoteModel.voteClock(view.EndsAt, self._serverNow, duration)
	local f = if elapsed < 0 then 0 else math.min(fraction, ou)
	-- M7: the last 3 s swell x1.3 tall (0.09 Quad Out -> 0.16 Quad In) with a 35 % flash (0.25 Quad Out);
	-- M8: the lock pops it x1.45 (0.12 Quad Out -> 0.18 Quad In) with a flash (0.30), then it fades (0.30, after 1.2 s)
	local remain = duration - elapsed
	local second = math.floor(elapsed)
	local since = elapsed - second
	local pulse, flash = 1, 0
	if elapsed >= 0 and remain <= 3 and remain > 0 and since < 0.25 then
		pulse = if since < 0.09 then 1 + 0.3 * outQuad(since / 0.09) else 1 + 0.3 * (1 - inQuad((since - 0.09) / 0.16))
		flash = 0.35 * (1 - outQuad(since / 0.25))
	end
	local lockAt = self._lockAt
	local lt = if lockAt ~= nil then self._t - lockAt else -1
	if lockAt ~= nil then
		pulse = if lt < 0.12 then 1 + 0.45 * outQuad(lt / 0.12) elseif lt < 0.3 then 1 + 0.45 * (1 - inQuad((lt - 0.12) / 0.18)) else 1
		flash = if lt < 0.3 then 1 - outQuad(lt / 0.3) else 0
	end
	local alpha = if lockAt ~= nil then 1 - clamp01((lt - 1.2) / 0.3) else 1
	local barFrame, barRest = p.BarFrame, p.BarRest
	if barFrame ~= nil and barRest ~= nil then
		setSize(barFrame, UDim2.new(barRest.Size.X.Scale, barRest.Size.X.Offset, barRest.Size.Y.Scale * pulse, barRest.Size.Y.Offset))
	end
	local window = p.Window
	local key = math.floor(f * 1000 + 0.5)
	if window ~= nil and key ~= self._fillKey then
		self._fillKey = key
		window.Transparency = windowSequence(0.5 - f / 2, 0.5 + f / 2)
	end
	setVisible(fill, f > 0.002 and alpha > 0.01)
	setAlpha(p.FillGroup, alpha, force)
	setAlpha(p.TrackGroup, alpha, force)
	setVisible(p.Flash, flash * alpha > 0.01)
	setAlpha(p.FlashGroup, flash * alpha, force)
	-- M7 / E2: once a second a 120 px white shine sweeps the fill left -> right in 0.25 s (none on low graphics)
	local shine, band = p.Shine, p.Band
	if shine ~= nil and band ~= nil then
		if elapsed >= 1 and lockAt == nil and since < 0.25 and f > 0.05 and not self._low then
			local u = since / 0.25
			local l, r = 0.5 - f / 2, 0.5 + f / 2
			local w = SHINE_PX / BAR_W
			setVisible(shine, true)
			setAlpha(p.ShineGroup, alpha, true)
			band.Transparency = bandSequence(l - w / 2 + u * (r - l + w), w, l, r, 0.85 * math.sin(math.pi * u))
		else
			setVisible(shine, false)
		end
	end
end

-- (PickAMap) D16: the pad hints show while a gamepad is the last input and the vote takes presses (B CLOSE only where it
-- can close), the shown ones laid out centred; they fade in last (0.22, from 0.42 s, M1).
function MapVotingScreenV2._drawHints(self: MapVotingScreenV2, v: number, force: boolean)
	local p = self._p
	local hints = p.Hints
	if hints == nil then
		return
	end
	local pad = self._options.Gamepad
	if pad == nil then
		local ok, kind = pcall(function(): any
			return UserInputService:GetLastInputType()
		end)
		pad = ok and typeof(kind) == "EnumItem" and string.find(tostring(kind), "Gamepad", 1, true) ~= nil
	end
	local alpha = if pad and self:_canPress() and self._count >= 2 then outQuad((v - 0.42) / 0.22) else 0
	setVisible(hints, alpha > 0.01)
	setAlpha(p.HintGroup, alpha, force)
	local key = tostring(self._closable)
	if key == self._hintKey then
		return
	end
	self._hintKey = key
	setVisible(p.Close, self._closable)
	-- lay the shown hints out centred (design px of the PadHints box; 39.7 px apart, as drawn)
	local hintBox = hints.Size
	local boxW = hintBox.X.Scale * self._boardBox.W
	local shown: { GuiObject } = {}
	local total = 0
	for _, part in p.HintParts do
		if part.Visible then
			table.insert(shown, part)
			total += part.Size.X.Scale * boxW
		end
	end
	total += math.max(0, #shown - 1) * 39.7
	local x = (boxW - total) / 2
	for _, part in shown do
		local w = part.Size.X.Scale * boxW
		setPosition(part, UDim2.new((x + w / 2) / boxW, 0, part.Position.Y.Scale, part.Position.Y.Offset))
		x += w + 39.7
	end
end

-- (PickAMap) §6 devices: a phone (under 500 px tall) = the card row fills 94 % of the width with its top at 29.6 % of the
-- height, the title x1.32 of the board with its top at 6.7 %; a TV (10-foot UI) = the board x0.92 (title-safe).
function MapVotingScreenV2._layoutDevice(self: MapVotingScreenV2)
	local p = self._p
	local size = self._gui.AbsoluteSize
	local device = self._options.Device
	if device == nil then
		local tv = false
		pcall(function()
			tv = game:GetService("GuiService"):IsTenFootInterface()
		end)
		device = if tv then "TV" elseif size.Y > 0 and size.Y < PHONE_HEIGHT then "Phone" else "PC"
	end
	local key = string.format("%s:%d:%d", device :: string, math.floor(size.X), math.floor(size.Y))
	if key == p.DeviceKey then
		return
	end
	p.DeviceKey = key
	setScale(p.BoardScale, if device == "TV" then TV_SCALE else 1)
	local phone = device == "Phone"
	local board = p.Board.AbsoluteSize
	local k = if board.X > 0 then board.X / self._boardBox.W else 1 -- screen px per design px
	local rowScale = if phone and k > 0 then math.max(1, PHONE_FILL * size.X / (PHONE_ROW_W * k)) else 1
	local headerScale = if phone then PHONE_HEADER else 1
	for _, scale in p.Phone do
		local parent = scale.Parent
		setScale(scale, if parent == p.Header then headerScale else rowScale)
	end
	local B = self._boardBox
	for _, rest in p.Rests do
		local object = rest.Object
		if object == p.Holder or object == p.Header or object == p.Hints then
			local position = rest.Position
			if phone then
				local cx = position.X.Scale * B.W
				local cy = position.Y.Scale * B.H
				if object == p.Header then
					local h = rest.Size.Y.Scale * B.H
					local top = (PHONE_HEADER_TOP * size.Y - (size.Y - B.H * k) / 2) / k
					cy = top + h / 2 * headerScale
				else
					-- the row (and the hints under it) as one group scaled about the holder's centre: the row centred, its
					-- top at 29.6 % of the height
					local hx, hy = B.W / 2, B.H / 2
					local top = (PHONE_TOP * size.Y - (size.Y - B.H * k) / 2) / k
					local dx = hx - (hx + (PHONE_ROW_X - hx) * rowScale)
					local dy = top - (hy + (PHONE_ROW_TOP - hy) * rowScale)
					cx = hx + (cx - hx) * rowScale + dx
					cy = hy + (cy - hy) * rowScale + dy
				end
				setPosition(object, UDim2.fromScale(cx / B.W, cy / B.H))
			else
				setPosition(object, position)
			end
		end
	end
end

]=====] },
{ "rep", [=====[
	local p = self._p
	setVisible(p.SparkleL, false)
	setVisible(p.SparkleR, false)
	self:_setLabel("VOTING")]=====], [=====[
]=====], [=====[
	local p = self._p
	setVisible(p.SparkleL, false)
	setVisible(p.SparkleR, false)
	for _, card in self._cards do -- (PickAMap) every card back to its Rest look
		card.Sel = 0
		card.SelTarget = 0
		card.SelFrom = 0
		card.SelAt = -math.huge
		card.ShineAt = nil
		card.ShakeAt = nil
		setVisible(card.SelGlint, false)
		setVisible(card.WinGlow, false)
	end
	self._selected = nil
	self._fillKey = nil
	self._trackKey = nil
	self._hintKey = nil
	self:_setLabel("PICK A MAP")]=====] },
{ "rep", [=====[
		Design = MapVotingScreenV2.Design,
		Open = view ~= nil,]=====], [=====[
]=====], [=====[
		Design = MapVotingScreenV2.Design,
		Look = MapVotingScreenV2.Look,
		Selected = self._selected,
		Device = self._p.DeviceKey,
		Hints = self._p.Hints ~= nil and (self._p.Hints :: GuiObject).Visible,
		Open = view ~= nil,]=====] },
{ "rep", [=====[
			Dim = card.DimGroup.Alpha,
			Scale = card.Pose.Scale,]=====], [=====[
]=====], [=====[
			Dim = card.DimNow,
			Selected = card.Sel,
			RestShown = card.RestLook ~= nil and (card.RestLook :: GuiObject).Visible,
			SelectedShown = card.SelLook ~= nil and (card.SelLook :: GuiObject).Visible,
			Glow = card.WinGlowGroup.Alpha,
			Look = if card.Look ~= nil then (card.Look :: UIScale).Scale else 1,
			Scale = card.Pose.Scale,]=====] },
{ "rep", [=====[
		local picture = card.Picture
		if picture ~= nil then
			picture.Image = card.PictureImage
			picture.Position = card.PicturePosition
			picture.Visible = card.PictureVisible
		end]=====], [=====[
]=====], [=====[
		local picture = card.Picture
		if picture ~= nil then
			picture.Image = card.PictureImage
			picture.Position = card.PicturePosition
			picture.Visible = card.PictureVisible
		end
		-- (PickAMap) the looks back to the template's: Rest shown, Selected hidden, the content at rest, colours, glow
		for index, image in card.Pictures do
			if index > 1 then
				image.Image = card.PictureImage
				image.Position = card.SelPicturePosition
				image.Visible = true
			end
		end
		local W, H = CARD.X, CARD.Y
		for _, pair in { { card.RestLook, card.RestBox, true }, { card.SelLook, nil, false } } :: { any } do
			local look = pair[1]
			if look ~= nil then
				if pair[2] ~= nil then
					local b = pair[2]
					look.Position = UDim2.fromScale(b.X / W, b.Y / H)
					look.Size = UDim2.fromScale(b.W / W, b.H / H)
				end
				look.Visible = pair[3]
			end
		end
		setAlpha(card.RestGroup, 1, true)
		setAlpha(card.SelGroup, 1, true)
		if card.Content ~= nil then
			(card.Content :: GuiObject).Position = UDim2.fromScale(0.5, 0.5)
		end
		if card.Look ~= nil then
			(card.Look :: UIScale).Scale = 1
		end
		for _, tint in card.Tints do
			tint.Image.ImageColor3 = tint.Color
		end
		if card.WinGlow ~= nil then
			setAlpha(card.WinGlowGroup, 1, true);
			(card.WinGlow :: GuiObject).Visible = false
		end
		setAlpha(card.SelGlintGroup, 1, true)
		if card.SelGlint ~= nil then
			(card.SelGlint :: GuiObject).Position = card.SelGlintPosition;
			(card.SelGlint :: GuiObject).Visible = false
		end]=====] },
{ "rep", [=====[
	if p.Label ~= nil then
		local label = p.Label :: Unit
		label.Frame.Rotation = label.Rotation
		setText(label.Text, "VOTING")
	end]=====], [=====[
]=====], [=====[
	for _, unit in { p.Label, p.Next } :: { Unit? } do -- (PickAMap) PICK A MAP and NEXT! back as authored
		if unit ~= nil then
			unit.Frame.Rotation = unit.Rotation
			unit.Frame.Position = unit.Position
			setAlpha(unit.Group, 1, true)
		end
	end
	if p.Next ~= nil then
		(p.Next :: Unit).Frame.Visible = false
	end
	setAlpha(p.HintGroup, 1, true)
	for _, scale in p.Phone do
		scale.Scale = 1
	end
	if p.Fill ~= nil and p.Window ~= nil then
		(p.Window :: UIGradient).Transparency = NumberSequence.new(1)
	end]=====] },
}
for n, op in OPS do
	local kind, a, b, new = op[1], op[2], op[3], op[4]
	if kind == 'rep' then
		if count(src, a) ~= 1 then return 'op ' .. n .. ': rep anchor found ' .. count(src, a) .. ' times' end
		local i = string.find(src, a, 1, true)
		src = string.sub(src, 1, i - 1) .. new .. string.sub(src, i + #a)
	elseif kind == 'region' then
		if count(src, a) ~= 1 then return 'op ' .. n .. ': region start found ' .. count(src, a) .. ' times' end
		local i = string.find(src, a, 1, true)
		local j = string.find(src, b, i + #a, true)
		if not j then return 'op ' .. n .. ': region end missing' end
		src = string.sub(src, 1, i - 1) .. new .. string.sub(src, j)
	elseif kind == 'span' then
		local i = string.find(src, a, 1, true)
		local j = string.find(src, b, i, true)
		src = string.sub(src, 1, i - 1) .. new .. string.sub(src, j + #b)
	end
end
if #src ~= 115658 or sum(src) ~= 2029053836 then return 'result mismatch: ' .. #src .. ' ' .. sum(src) end
local fn, err = loadstring(src)
if not fn then return 'compile error: ' .. tostring(err) end
holder.Value = src
return 'push_v3_part2.lua ok: ' .. #src .. ' bytes, sum ' .. sum(src)
