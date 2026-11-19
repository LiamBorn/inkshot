--!strict
--[[
	GameplayHUDNew.RoundEnd — (2026-11-18, the FinalV5 build, piece E "round": reference/gameplay_ui_build/CONTRACT.md;
	plan reference/gameplay_ui_plan/PLAN.md §1, §5 M16-M19, E3, E4, §8 D14-D17; record reference/gameplay_ui_build/round/
	CHANGES.md) the Duel round end on the FinalV5 match HUD: ROUND WON / LOST / DRAW in place of the announcement band's
	"ROUND OVER!" / "ROUND DRAW!" row, WON's green edge glow + light streaks + speed lines, and MATCH POINT at the start of
	a round that can decide the duel. Frame-stepped (no TweenService): every pose is a function of the event's time.
	Built only where the template has Screen.RoundEnd (FinalV5): any other template gets nil and keeps the band's rows.
	Hosted by GameplayHUDNew.Final.Roster: that binder has the store, gets every MatchHud event (MatchHud -> GameplayHUDNew
	:OnEvent -> Final -> its children, before MatchHud's own toast) and draws the top 10 this fades.

	  ROUND WON / LOST / DRAW (M16, M17, D14)  the Duel's Notify Banner RoundOver: WinnerTeamId vs your team (0 = drawn). The
	                          small "ROUND" (#3D3141 at 72 %) fades in 0.1 s Quad Out from +0.12 s over the big word, which
	                          is there at once at x2.4 and slams to x1 in 0.14 s Quad In. Big word looks (UIGradient top ->
	                          bottom, UIStroke 6.5 and a shadow copy 1.5 / 4.5 px off in the edge colour):
	                            WON  #5EFBC2 -> #45D2F6, #0E4C4E     LOST #FF9AA8 -> #F83F54, #5C1322
	                            DRAW #F2F3F5 -> #A3A8B5, #2B2F38
	  WON's flash (E3, E4)    Overlays.RoundFlash (under the HUD, D16): Glow (#1ED769 edge glow) at once, held 0.25 s, gone
	                          in 1.4 s Linear; Streaks at once, UIScale 1 -> 1.06 in 0.6 s Quad Out, gone in 0.6 s Quad In
	                          from +0.08 s; SpeedLines at 10 %, gone in 0.8 s Quad Out from +0.1 s (they grow half as much).
	  the hold (M18)          the words stay until the respawn wipe covers the screen: the HUD away for HiddenGap s while
	                          they hold (your death screen, its wipe) ends them at once. A splatted viewer sees none (the
	                          death screen hides the HUD; your splat this round, from CombatantEliminated). A survivor gets
	                          no wipe between Duel rounds (MatchMachine re-spawns a living fighter without one): the words
	                          go at the next RoundStart (at most 12 s), when the duel ends (a phase past FinalPhase: the
	                          match end's FINISH! / TIME'S UP! takes over; 0.3 s Quad Out) or after HoldMax s (0.3 s).
	  MATCH POINT (M19, D15)  PointDelay s after a RoundStart (lead, 2026-11-18: once MatchTripController's "ROUND n" stamp
	                          and its GO! are gone) while a side needs one more round win (TeamScores against ScoreLimit - 1; and
	                          in sudden death, where the next round win decides): small "MATCH" + big "POINT" in WON's
	                          colours, the big word UIScale 1.3 -> 1 in 0.15 s Back Out, the small one in over 0.12 s, held
	                          2.6 s, gone in 0.3 s Quad Out. That RoundStart's "ROUND n" band row is not shown (the words
	                          sit where the band does).
	  the band (shared spot)  a banner taken here is noted on the Screen frame (RoundEndTook = its text, RoundEndTookAt = the
	                          MatchHud clock): HudCallouts:Notify skips that toast. RoundEndSpot = true while the words show:
	                          HudCallouts adds it to SpotCallout, so the band's rows give way as they do for a call-out.
	  the top 10 (D17)        :TopFade(now): 1 -> 0 in 0.15 s while the words show (ROUND ... and MATCH POINT: both sit on
	                          the row), back after; a cover (M18) brings it back at once. Final.Roster multiplies it in.
	Hidden while the big map is open (the top bar's rule); the times run on.

	  RoundEnd.new(ctx) -> RoundEnd?   ctx { Root | Screen (the Screen frame), Gui?, Store }; nil without Screen.RoundEnd
	  :OnEvent(name, payload, now)     Notify Banner RoundOver / RoundStart; CombatantEliminated (your splat this round)
	  :Step(now, info?)                info { MapOpen? }
	  :TopFade(now) -> number          :Reset()   :Inspect()   :Destroy()
	  pure: outcome, matchPoint, wordsPose, flashPose, livePhase
	Template (reference/gameplay_ui_build/round/template_round.lua): Screen.RoundEnd { Small (TextLabel), Big { Pose
	(UIScale), Shadow (TextLabel + UIStroke), Text (TextLabel + UIGradient "Gradient" + UIStroke "Edge") } } and
	Overlays.RoundFlash { Glow, SpeedLines { Pose }, Streaks { Pose } } (ImageLabels).
]]

local RoundEnd = {}
RoundEnd.__index = RoundEnd

-- the words (M16, M17)
RoundEnd.SlamFrom, RoundEnd.SlamTime = 2.4, 0.14 -- the big word x2.4 -> x1, Quad In
RoundEnd.SmallDelay, RoundEnd.SmallTime = 0.12, 0.1 -- the small word fades in (Quad Out)
RoundEnd.SmallAlpha = 0.72 -- #3D3141 at 72 %
-- MATCH POINT (M19)
RoundEnd.PointFrom, RoundEnd.PointTime = 1.3, 0.15 -- x1.3 -> x1, Back Out
RoundEnd.PointSmallTime = 0.12
RoundEnd.PointHold, RoundEnd.PointFade = 2.6, 0.3 -- held, then gone (Quad Out)
-- (2026-11-18, the lead, after the live Duel) the words wait this long after the RoundStart: at once, MatchTripController's
-- "ROUND n" stamp (RoundBeforeGo 1.15 s, then GO! held GoHold 0.85 s, then its dry-away) covered "POINT" with its splat
RoundEnd.PointDelay = 2.2
-- the hold (M18)
RoundEnd.Fade = 0.3 -- the words' way out when no cover comes (Quad Out)
RoundEnd.HoldMax = 14 -- s at most (the Duel's next round starts within 12 s)
RoundEnd.HiddenGap = 0.75 -- s the HUD was away while the words held: a cover came (they are gone)
RoundEnd.TopFadeTime = 0.15 -- D17
-- the flash (E3, E4)
RoundEnd.GlowHold, RoundEnd.GlowFade = 0.25, 1.4
RoundEnd.StreakGrow, RoundEnd.StreakGrowTime = 1.06, 0.6
RoundEnd.StreakFadeDelay, RoundEnd.StreakFadeTime = 0.08, 0.6
RoundEnd.LinesAlpha, RoundEnd.LinesDelay, RoundEnd.LinesFadeTime = 0.1, 0.1, 0.8
RoundEnd.FlashEnd = 1.65 -- s: the whole flash is gone
RoundEnd.TookWindow = 1 -- s the band's toast may follow the banner it was taken for

export type Kind = "Won" | "Lost" | "Draw" | "Point"
export type Look = { Small: string, Word: string, Top: Color3, Bottom: Color3, Edge: Color3 }

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

RoundEnd.Looks = table.freeze({
	Won = table.freeze({ Small = "ROUND", Word = "WON", Top = hex("#5EFBC2"), Bottom = hex("#45D2F6"), Edge = hex("#0E4C4E") }),
	Lost = table.freeze({ Small = "ROUND", Word = "LOST", Top = hex("#FF9AA8"), Bottom = hex("#F83F54"), Edge = hex("#5C1322") }),
	Draw = table.freeze({ Small = "ROUND", Word = "DRAW", Top = hex("#F2F3F5"), Bottom = hex("#A3A8B5"), Edge = hex("#2B2F38") }),
	Point = table.freeze({ Small = "MATCH", Word = "POINT", Top = hex("#5EFBC2"), Bottom = hex("#45D2F6"), Edge = hex("#0E4C4E") }),
})

-- the Screen frame's attributes (HudCallouts reads them)
local SPOT, TOOK, TOOK_AT = "RoundEndSpot", "RoundEndTook", "RoundEndTookAt"
local LIVE: { [string]: boolean } = { Playing = true, FinalPhase = true }

------------------------------------------------------------------------------------------------
-- Pure
------------------------------------------------------------------------------------------------

local function clamp01(x: number): number
	if x ~= x then
		return 0
	end
	return math.clamp(x, 0, 1)
end
local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end
local function quadIn(u: number): number
	return u * u
end
local function quadOut(u: number): number
	return 1 - (1 - u) * (1 - u)
end
local function backOut(u: number): number
	local k = 1.70158
	return 1 + (k + 1) * (u - 1) ^ 3 + k * (u - 1) ^ 2
end

-- Your round: "Won" (your team won it), "Lost", "Draw" (WinnerTeamId 0); nil without a team of yours or a winner field.
function RoundEnd.outcome(winnerTeamId: any, myTeam: number?): Kind?
	if type(winnerTeamId) ~= "number" or winnerTeamId ~= winnerTeamId or myTeam == nil or myTeam <= 0 then
		return nil
	end
	if winnerTeamId == 0 then
		return "Draw"
	end
	return if winnerTeamId == myTeam then "Won" else "Lost"
end

-- A side needs one more round win (D15): a team score at ScoreLimit - 1 (none past it), or sudden death.
function RoundEnd.matchPoint(scores: { [number]: number }?, limit: number?, overtime: boolean?): boolean
	if type(limit) ~= "number" or limit < 1 then
		return false
	end
	local near = overtime == true
	for _, score in scores or {} do
		if type(score) == "number" then
			if score >= limit then
				return false -- decided: no next round
			elseif score == limit - 1 then
				near = true
			end
		end
	end
	return near
end

-- The rounds run in this match phase (Playing / FinalPhase; nil = no phase known, a preview).
function RoundEnd.livePhase(phase: string?): boolean
	return phase == nil or LIVE[phase] == true
end

-- The words `age` s after they began: the big word's scale, the small word's share of its alpha, the group's alpha.
-- `kind` "Point" = MATCH POINT (it fades on its own after its hold); `endAge` = s into a fade-out (nil: holding).
function RoundEnd.wordsPose(kind: string, age: number, endAge: number?): (number, number, number)
	if age ~= age or age < 0 then
		return 1, 0, 0
	end
	local scale, small, alpha
	if kind == "Point" then
		scale = lerp(RoundEnd.PointFrom, 1, backOut(clamp01(age / RoundEnd.PointTime)))
		small = quadOut(clamp01(age / RoundEnd.PointSmallTime))
		alpha = if age < RoundEnd.PointHold then 1 else 1 - quadOut(clamp01((age - RoundEnd.PointHold) / RoundEnd.PointFade))
	else
		scale = lerp(RoundEnd.SlamFrom, 1, quadIn(clamp01(age / RoundEnd.SlamTime)))
		small = quadOut(clamp01((age - RoundEnd.SmallDelay) / RoundEnd.SmallTime))
		alpha = 1
	end
	if endAge ~= nil then
		alpha *= 1 - quadOut(clamp01(endAge / RoundEnd.Fade))
	end
	return scale, small, alpha
end

-- WON's flash `age` s in: the glow's alpha, the speed lines' alpha and scale, the streaks' alpha and scale.
function RoundEnd.flashPose(age: number): (number, number, number, number, number)
	if age ~= age or age < 0 or age >= RoundEnd.FlashEnd then
		return 0, 0, 1, 0, 1
	end
	local glow = if age < RoundEnd.GlowHold then 1 else 1 - clamp01((age - RoundEnd.GlowHold) / RoundEnd.GlowFade)
	local grow = lerp(1, RoundEnd.StreakGrow, quadOut(clamp01(age / RoundEnd.StreakGrowTime)))
	local streaks = if age < RoundEnd.StreakFadeDelay
		then 1
		else 1 - quadIn(clamp01((age - RoundEnd.StreakFadeDelay) / RoundEnd.StreakFadeTime))
	local lines = RoundEnd.LinesAlpha
		* (if age < RoundEnd.LinesDelay then 1 else 1 - quadOut(clamp01((age - RoundEnd.LinesDelay) / RoundEnd.LinesFadeTime)))
	return glow, lines, 1 + (grow - 1) * 0.5, streaks, grow
end

------------------------------------------------------------------------------------------------
-- The binder
------------------------------------------------------------------------------------------------

type Showing = {
	Kind: Kind,
	At: number, -- the words began (the MatchHud clock)
	EndAt: number?, -- a fade-out began (no cover came)
	Round: number?,
}

type Fields = {
	_root: Instance,
	_store: any,
	_section: GuiObject,
	_small: TextLabel?,
	_bigPose: UIScale?,
	_text: TextLabel?,
	_shadow: TextLabel?,
	_gradient: UIGradient?,
	_edge: UIStroke?,
	_shadowEdge: UIStroke?,
	_flash: GuiObject?,
	_glow: ImageLabel?,
	_lines: ImageLabel?,
	_linesPose: UIScale?,
	_streaks: ImageLabel?,
	_streaksPose: UIScale?,
	_showing: Showing?,
	_flashAt: number?,
	_lastStep: number?,
	_topFrom: number,
	_topTo: number,
	_topAt: number,
	_kindShown: string, -- the look written last ("": none)
	_alpha: number, -- the words' alpha drawn last
	_scale: number,
	_smallAlpha: number,
	_flashLook: { number },
	_splatAt: number?, -- your splat (CombatantEliminated) this round
	_roundAt: number?, -- the last RoundStart
	_pointAt: number?, -- (lead) MATCH POINT begins then (PointDelay after its RoundStart)
	_pointRound: number?,
	_ended: string?, -- why the words went last
	_took: number,
	_now: number,
	_mapOpen: boolean,
}

export type RoundEnd = typeof(setmetatable({} :: Fields, RoundEnd))

local function setVisible(g: GuiObject?, on: boolean)
	if g ~= nil and g.Visible ~= on then
		g.Visible = on
	end
end
local function setScale(s: UIScale?, value: number)
	local v = math.max(value, 0.001)
	if s ~= nil and math.abs(s.Scale - v) > 1e-4 then
		s.Scale = v
	end
end
local function setTextAlpha(label: TextLabel?, transparency: number)
	if label ~= nil and math.abs(label.TextTransparency - transparency) > 1e-3 then
		label.TextTransparency = transparency
	end
end
local function setStrokeAlpha(edge: UIStroke?, transparency: number)
	if edge ~= nil and math.abs(edge.Transparency - transparency) > 1e-3 then
		edge.Transparency = transparency
	end
end
-- a full-screen picture at `alpha` of its own (hidden at 0)
local function setImage(image: ImageLabel?, alpha: number)
	if image == nil then
		return
	end
	local on = alpha > 0.0005
	if on and math.abs(image.ImageTransparency - (1 - alpha)) > 1e-4 then
		image.ImageTransparency = 1 - alpha
	end
	setVisible(image, on)
end
local function setAttr(root: Instance, name: string, value: any)
	if root:GetAttribute(name) ~= value then
		root:SetAttribute(name, value)
	end
end
local function textLabel(node: Instance?, name: string): TextLabel?
	local found = if node ~= nil then node:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("TextLabel") then found else nil
end
local function child(node: Instance?, name: string, class: string): any
	local found = if node ~= nil then node:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA(class) then found else nil
end
local function firstOf(node: Instance?, class: string): any
	return if node ~= nil then node:FindFirstChildOfClass(class) else nil
end

function RoundEnd.new(ctx: any): RoundEnd?
	local root: Instance? = if ctx ~= nil then (ctx.Root or ctx.Screen or ctx.screen) else nil
	local store = if ctx ~= nil then (ctx.Store or ctx.store) else nil
	if root == nil or store == nil then
		return nil
	end
	-- (the switch) the FinalV5 template's Screen.RoundEnd; without it the band keeps its rows
	local section = (root :: Instance):FindFirstChild("RoundEnd")
	if section == nil or not section:IsA("GuiObject") then
		return nil
	end
	local gui: Instance? = ctx.Gui or ctx.gui or (root :: Instance):FindFirstAncestorWhichIsA("LayerCollector")
	local overlays = if gui ~= nil then gui:FindFirstChild("Overlays") else nil
	local flash = child(overlays, "RoundFlash", "GuiObject")
	local big = (section :: Instance):FindFirstChild("Big")
	local text = textLabel(big, "Text")
	local shadow = textLabel(big, "Shadow")
	local lines = child(flash, "SpeedLines", "ImageLabel")
	local streaks = child(flash, "Streaks", "ImageLabel")
	local self = setmetatable({
		_root = root :: Instance,
		_store = store,
		_section = section :: GuiObject,
		_small = textLabel(section, "Small"),
		_bigPose = child(big, "Pose", "UIScale"),
		_text = text,
		_shadow = shadow,
		_gradient = firstOf(text, "UIGradient"),
		_edge = firstOf(text, "UIStroke"),
		_shadowEdge = firstOf(shadow, "UIStroke"),
		_flash = flash,
		_glow = child(flash, "Glow", "ImageLabel"),
		_lines = lines,
		_linesPose = child(lines, "Pose", "UIScale"),
		_streaks = streaks,
		_streaksPose = child(streaks, "Pose", "UIScale"),
		_showing = nil,
		_flashAt = nil,
		_lastStep = nil,
		_topFrom = 1,
		_topTo = 1,
		_topAt = -math.huge,
		_kindShown = "",
		_alpha = 0,
		_scale = 1,
		_smallAlpha = 0,
		_flashLook = { 0, 0, 1, 0, 1 },
		_splatAt = nil,
		_roundAt = nil,
		_pointAt = nil,
		_pointRound = nil,
		_ended = nil,
		_took = 0,
		_now = 0,
		_mapOpen = false,
	} :: Fields, RoundEnd)
	self:Reset()
	return self
end

-- The top 10's share now (D17): 1 -> 0 in TopFadeTime while the words show, back after.
function RoundEnd.TopFade(self: RoundEnd, now: number): number
	return lerp(self._topFrom, self._topTo, quadOut(clamp01((now - self._topAt) / RoundEnd.TopFadeTime)))
end

local function aimTop(self: RoundEnd, target: number, now: number, instant: boolean?)
	if instant then
		self._topFrom, self._topTo, self._topAt = target, target, -math.huge
		return
	end
	if self._topTo == target then
		return
	end
	self._topFrom = self:TopFade(now)
	self._topTo = target
	self._topAt = now
end

-- The band's toast for this banner is not shown (HudCallouts:Notify reads it within TookWindow).
local function take(self: RoundEnd, text: any, now: number)
	if type(text) ~= "string" or text == "" then
		return
	end
	self._took += 1
	setAttr(self._root, TOOK, text)
	setAttr(self._root, TOOK_AT, now)
end

-- The words go: at once (a cover, the next round, a reset) or over Fade (`fade`: the duel ended, HoldMax).
local function finish(self: RoundEnd, now: number, reason: string, instantTop: boolean?)
	local showing = self._showing
	if showing == nil then
		return
	end
	self._showing = nil
	self._ended = reason
	aimTop(self, 1, now, instantTop)
	if reason == "Cover" then
		self._flashAt = nil -- under the cover the flash is over too
	end
end

local function begin(self: RoundEnd, kind: Kind, now: number, round: number?)
	self._showing = { Kind = kind, At = now, EndAt = nil, Round = round }
	self._ended = nil
	if kind == "Won" then
		self._flashAt = now
	end
	aimTop(self, 0, now)
	setAttr(self._root, SPOT, true)
end

local function bannerText(payload: { [string]: any }, data: { [string]: any }): string?
	local text = payload.Text or data.Text
	return if type(text) == "string" and text ~= "" then text else nil
end

local function localTeam(store: any): number
	local ok, team = pcall(function(): any
		return store:LocalTeam()
	end)
	return if ok and type(team) == "number" then team else 0
end

local function localId(store: any): number?
	local player = if type(store) == "table" then store.Player else nil
	return if type(player) == "table" and type(player.CombatantId) == "number" then player.CombatantId else nil
end

local function onRoundOver(self: RoundEnd, payload: { [string]: any }, data: { [string]: any }, now: number)
	local store = self._store
	local kind = RoundEnd.outcome(data.WinnerTeamId, localTeam(store))
	if kind == nil then
		return -- not your duel (no team): the band shows its row as before
	end
	self._pointAt = nil -- (lead) a MATCH POINT still waiting is dropped
	take(self, bannerText(payload, data), now) -- (D14) the words replace the band's ROUND OVER! / ROUND DRAW!
	finish(self, now, "Replaced") -- (a MATCH POINT still up: the top 10 stays out for the new words)
	local match = if type(store.Match) == "table" then store.Match else {}
	-- your splat this round: the death screen hides the HUD and its respawn wipe would take the words (M18): none
	local splatted = self._splatAt ~= nil
	if splatted or not RoundEnd.livePhase(match.Phase) then
		self._ended = if splatted then "Splatted" else "MatchEnd"
		return
	end
	begin(self, kind, now, tonumber(data.Round))
end

local function onRoundStart(self: RoundEnd, payload: { [string]: any }, data: { [string]: any }, now: number)
	self._roundAt = now
	self._splatAt = nil
	self._pointAt = nil
	local store = self._store
	local match = if type(store.Match) == "table" then store.Match else {}
	local point = localTeam(store) > 0 and RoundEnd.matchPoint(match.TeamScores, match.ScoreLimit, match.Overtime)
	-- (M18) a survivor's words go as the next round starts (the top 10 back at once, unless MATCH POINT follows)
	finish(self, now, "RoundStart", not point)
	if not point then
		return
	end
	take(self, bannerText(payload, data), now) -- the band's "ROUND n" row would sit under the words
	-- (2026-11-18, the lead) the words wait PointDelay s for the "ROUND n" stamp and GO! (Step begins them)
	self._pointAt, self._pointRound = now + RoundEnd.PointDelay, tonumber(data.Round)
end

function RoundEnd.OnEvent(self: RoundEnd, name: string, payload: any, now: number?)
	local at = if type(now) == "number" then now else self._now
	if type(payload) ~= "table" then
		return
	end
	if name == "CombatantEliminated" then
		local me = localId(self._store)
		if me ~= nil and payload.VictimId == me then
			self._splatAt = at
		end
		return
	end
	if name ~= "Notify" or payload.Kind ~= "Banner" then
		return
	end
	local data: { [string]: any } = if type(payload.Data) == "table" then payload.Data else {}
	if data.Id == "RoundOver" then
		onRoundOver(self, payload, data, at)
	elseif data.Id == "RoundStart" then
		onRoundStart(self, payload, data, at)
	end
end

-- Writes the words' look (texts and colours) for `kind`.
local function writeLook(self: RoundEnd, kind: Kind)
	if self._kindShown == kind then
		return
	end
	self._kindShown = kind
	local look = (RoundEnd.Looks :: any)[kind] :: Look
	for _, label in { self._text, self._shadow } do
		if label ~= nil and label.Text ~= look.Word then
			label.Text = look.Word
		end
	end
	local small = self._small
	if small ~= nil and small.Text ~= look.Small then
		small.Text = look.Small
	end
	local gradient = self._gradient
	if gradient ~= nil then
		gradient.Color = ColorSequence.new(look.Top, look.Bottom)
	end
	for _, edge in { self._edge, self._shadowEdge } do
		if edge ~= nil and edge.Color ~= look.Edge then
			edge.Color = look.Edge
		end
	end
	local shadow = self._shadow
	if shadow ~= nil and shadow.TextColor3 ~= look.Edge then
		shadow.TextColor3 = look.Edge
	end
end

local function drawWords(self: RoundEnd, now: number)
	local showing = self._showing
	if showing == nil or self._mapOpen then
		self._alpha = 0
		setVisible(self._section, false)
		return
	end
	writeLook(self, showing.Kind)
	local endAge = if showing.EndAt ~= nil then now - (showing.EndAt :: number) else nil
	local scale, small, alpha = RoundEnd.wordsPose(showing.Kind, now - showing.At, endAge)
	self._alpha, self._scale, self._smallAlpha = alpha, scale, small
	setScale(self._bigPose, scale)
	setTextAlpha(self._small, 1 - RoundEnd.SmallAlpha * small * alpha)
	setTextAlpha(self._text, 1 - alpha)
	setTextAlpha(self._shadow, 1 - alpha)
	setStrokeAlpha(self._edge, 1 - alpha)
	setStrokeAlpha(self._shadowEdge, 1 - alpha)
	setVisible(self._section, alpha > 0.002)
end

local function drawFlash(self: RoundEnd, now: number)
	local at = self._flashAt
	local glow, lines, linesScale, streaks, streaksScale = 0, 0, 1, 0, 1
	if at ~= nil then
		if now - at >= RoundEnd.FlashEnd then
			self._flashAt = nil
		elseif not self._mapOpen then
			glow, lines, linesScale, streaks, streaksScale = RoundEnd.flashPose(now - at)
		end
	end
	local look = self._flashLook
	look[1], look[2], look[3], look[4], look[5] = glow, lines, linesScale, streaks, streaksScale
	setImage(self._glow, glow)
	setImage(self._lines, lines)
	setImage(self._streaks, streaks)
	setScale(self._linesPose, linesScale)
	setScale(self._streaksPose, streaksScale)
	setVisible(self._flash, glow > 0.0005 or lines > 0.0005 or streaks > 0.0005)
end

function RoundEnd.Step(self: RoundEnd, now: number, info: any)
	self._now = now
	self._mapOpen = type(info) == "table" and info.MapOpen == true
	local last = self._lastStep
	self._lastStep = now
	local pointAt = self._pointAt
	if pointAt ~= nil and now >= pointAt - 1e-9 then
		self._pointAt = nil -- (lead) MATCH POINT's wait is over: it begins at its time
		begin(self, "Point", pointAt, self._pointRound)
	end
	local showing = self._showing
	if showing ~= nil then
		local store = self._store
		local match = if type(store.Match) == "table" then store.Match else {}
		if last ~= nil and now - math.max(last, showing.At) > RoundEnd.HiddenGap then
			-- (M18) the HUD was away while the words held: your death screen and the wipe that covered it
			finish(self, now, "Cover", true)
		elseif showing.Kind == "Point" then
			if now - showing.At >= RoundEnd.PointHold + RoundEnd.PointFade then
				finish(self, now, "Time")
			end
		else
			if showing.EndAt == nil then
				if not RoundEnd.livePhase(match.Phase) then
					showing.EndAt = now
					self._ended = "MatchEnd"
				elseif now - showing.At >= RoundEnd.HoldMax then
					showing.EndAt = now
					self._ended = "HoldMax"
				end
			end
			if showing.EndAt ~= nil and now - (showing.EndAt :: number) >= RoundEnd.Fade then
				local reason = self._ended or "Time"
				finish(self, now, reason)
			end
		end
	end
	drawWords(self, now)
	drawFlash(self, now)
	setAttr(self._root, SPOT, if self._showing ~= nil then true else nil)
end

-- A new match / source: nothing showing, the top 10 back, the band free.
function RoundEnd.Reset(self: RoundEnd)
	self._showing = nil
	self._flashAt = nil
	self._splatAt = nil
	self._roundAt = nil
	self._pointAt = nil
	self._lastStep = nil
	self._kindShown = ""
	self._alpha = 0
	aimTop(self, 1, 0, true)
	setVisible(self._section, false)
	for _, image in { self._glow, self._lines, self._streaks } do
		setImage(image, 0)
	end
	setVisible(self._flash, false)
	local root = self._root
	setAttr(root, SPOT, nil)
	setAttr(root, TOOK, nil)
	setAttr(root, TOOK_AT, nil)
end

local function round3(x: number): number
	return math.floor(x * 1000 + 0.5) / 1000
end

function RoundEnd.Inspect(self: RoundEnd): { [string]: any }
	local showing = self._showing
	local look = self._flashLook
	local text = self._text
	return {
		Kind = if showing ~= nil then showing.Kind else nil,
		Word = if text ~= nil and showing ~= nil then text.Text else nil,
		Small = if self._small ~= nil and showing ~= nil then (self._small :: TextLabel).Text else nil,
		Round = if showing ~= nil then showing.Round else nil,
		Shown = self._section.Visible,
		Alpha = round3(self._alpha),
		Scale = round3(self._scale),
		SmallAlpha = round3(self._smallAlpha),
		Ending = showing ~= nil and showing.EndAt ~= nil,
		Ended = self._ended,
		Flash = {
			Shown = self._flash ~= nil and (self._flash :: GuiObject).Visible,
			Glow = round3(look[1]),
			Lines = round3(look[2]),
			LinesScale = round3(look[3]),
			Streaks = round3(look[4]),
			StreaksScale = round3(look[5]),
		},
		TopFade = round3(self:TopFade(self._now)),
		Spot = self._root:GetAttribute(SPOT) == true,
		Took = self._took,
		PointAt = self._pointAt, -- (lead) MATCH POINT waiting to begin
		Gradient = if self._gradient ~= nil then (self._gradient :: UIGradient).Color.Keypoints[1].Value:ToHex() else nil,
		Edge = if self._edge ~= nil then (self._edge :: UIStroke).Color:ToHex() else nil,
	}
end

function RoundEnd.Destroy(self: RoundEnd)
	self:Reset()
end

return RoundEnd
