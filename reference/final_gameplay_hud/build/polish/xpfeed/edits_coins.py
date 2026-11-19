# Final.Coins edits for the 10-27 polish XP Feed (Style = "XP" on Screen.CoinFeed): exact old -> new pairs, in order.
# With Style absent / "Goo" every branch is the code as it was.
EDITS = [
    (
        """	as today (a RewardGranted folds them into the profile). A grant mid-match (a quest, B5) shows the same way.
""",
        """	as today (a RewardGranted folds them into the profile). A grant mid-match (a quest, B5) shows the same way.
	(2026-10-27 polish, build/polish/CONTRACT.md, record build/polish/xpfeed/CHANGES.md) Screen.CoinFeed attribute Style =
	"XP": Final.XPFeed shows the coin lines, so the orange line (the plate, its line, the bonus and history rows) stays
	hidden; the pill and the flying coins work as before, the coins leaving the XP line's number (the origin Final sets
	with SetCoinOrigin, asked again as they leave; else the coin feed's centre), timed like the XP lines (Screen.XPFeed's
	Stagger apart, Clear + XPFlyAfter after their line lands: the preview's). Absent / "Goo" = the orange line, unchanged.
""",
    ),
    (
        """	  :Step(frame, info?)              frame { Dt?, Now, Device? } (or a number = now); info { Visible?, MapOpen? }
""",
        """	  :Step(frame, info?)              frame { Dt?, Now, Device? } (or a number = now); info { Visible?, MapOpen? }
	  :SetCoinOrigin(fn?)              (2026-10-27 polish, Style = "XP") fn(kind?, key?) -> (Vector2? design px, key?):
	                                   where a line's coins leave (Final wires Final.XPFeed:CoinOriginDesign)
""",
    ),
    (
        """Coins.FlyGap = 0.06
""",
        """Coins.FlyGap = 0.06
-- (2026-10-27 polish) Style = "XP": a line's coins leave this long after its XP line shows (the preview's XP_CLEAR + 0.32)
Coins.XPFlyAfter = 0.32
""",
    ),
    (
        """local function launch(self: any, amount: number, x: number, y: number, at: number, group: any, main: boolean)
	local n = Coins.coinCount(amount)
	for i = 0, n - 1 do
		table.insert(self._flying, {
			At = at + Coins.FlyDelay + i * Coins.FlyGap,
			X = x,
			Y = y,
			Amount = if i == n - 1 then amount else 0, -- the last one carries the line's coins to the pill
			I = i,
			Landed = false,
			Group = group,
			Main = main,
		})
	end
end""",
        """local function launch(self: any, amount: number, x: number, y: number, at: number, group: any, main: boolean, kind: string?, key: any?)
	local n = Coins.coinCount(amount)
	-- (2026-10-27 polish) Style = "XP": they leave once their XP line has shown and counted up (Clear + XPFlyAfter)
	local delay = if self._xp then self._xpClear + Coins.XPFlyAfter else Coins.FlyDelay
	for i = 0, n - 1 do
		table.insert(self._flying, {
			At = at + delay + i * Coins.FlyGap,
			X = x,
			Y = y,
			Amount = if i == n - 1 then amount else 0, -- the last one carries the line's coins to the pill
			I = i,
			Landed = false,
			Group = group,
			Main = main,
			Kind = kind, -- (Style = "XP") the XP line they leave: asked again as they leave
			Key = key,
			Started = false,
		})
	end
end

-- (2026-10-27 polish) Style = "XP": where a line's coins leave: the XP Feed line's number (the origin Final sets), else
-- the coin feed's centre; design px, and the XP line's key
local function xpOrigin(self: any, kind: string?): (number, number, any?)
	local origin = self._origin
	if origin ~= nil then
		local ok, point, key = pcall(origin, kind, nil)
		if ok and typeof(point) == "Vector2" then
			return point.X, point.Y, key
		end
	end
	local box = self._feedBox :: Box
	return box.X + box.W / 2, box.Y + box.H / 2, nil
end""",
    ),
    (
        """		self._group = g
		local x, y = mainCoin(self, g)
		launch(self, amount, x, y, at, g, true)
	else""",
        """		self._group = g
		if self._xp then
			local x, y, key = xpOrigin(self, entry.Kind)
			launch(self, amount, x, y, at, g, true, entry.Kind, key)
		else
			local x, y = mainCoin(self, g)
			launch(self, amount, x, y, at, g, true)
		end
	else""",
    ),
    (
        """		g.PulseAt = at
		if self._phone then -- (D29) no bonus lines: the coins leave the main line's coin""",
        """		g.PulseAt = at
		if self._xp then -- (2026-10-27 polish) the XP line's number
			local x, y, key = xpOrigin(self, entry.Kind)
			launch(self, amount, x, y, at, g, false, entry.Kind, key)
		elseif self._phone then -- (D29) no bonus lines: the coins leave the main line's coin""",
    ),
    (
        """			Due = at + (index - 1) * Coins.Stagger,""",
        """			Due = at + (index - 1) * (if s._xp then s._xpStagger else Coins.Stagger), -- (2026-10-27 polish) XP: as its lines""",
    ),
    (
        """	g.Reason, g.Plain = Coins.reasonFor("Splat", name, ink, nil, self._kit.rich)
	local x, y = mainCoin(self, g)""",
        """	g.Reason, g.Plain = Coins.reasonFor("Splat", name, ink, nil, self._kit.rich)
	if self._xp then
		return -- (2026-10-27 polish) the coins leave the XP line, which carries no name
	end
	local x, y = mainCoin(self, g)""",
    ),
    (
        """	resolveNames(self, now)
	trackBalance(self, now)
""",
        """	resolveNames(self, now)
	trackBalance(self, now)
	-- (2026-10-27 polish) Style = "XP": a coin leaves where its XP line's number is as it leaves (the line may have
	-- stepped up since it landed); a line already gone keeps the spot it had
	if self._xp and self._origin ~= nil then
		for _, flying in self._flying do
			if not flying.Started and now >= flying.At then
				flying.Started = true
				local ok, point = pcall(self._origin, flying.Kind, flying.Key)
				if ok and typeof(point) == "Vector2" then
					flying.X = point.X
					flying.Y = point.Y
				end
			end
		end
	end
""",
    ),
    (
        """	local feed = self._feed :: GuiObject
	setVisible(feed, not self._mapOpen) -- (M7) the live rule: the player's own parts step aside under the open map
	local kit = self._kit
	local g = self._group""",
        """	local feed = self._feed :: GuiObject
	-- (M7) the live rule: the player's own parts step aside under the open map; (2026-10-27 polish) Style = "XP": the XP
	-- Feed shows the lines, the orange line stays hidden
	setVisible(feed, not self._mapOpen and not self._xp)
	local kit = self._kit
	local g = if self._xp then nil else self._group""",
    ),
    (
        """		_sprites = {},
		_inspect = {},
	}, Coins)
	bindFeed(self)
	bindPill(self)
""",
        """		_sprites = {},
		_inspect = {},
		_xp = false, -- (2026-10-27 polish) Style = "XP"
		_xpStagger = 0.18,
		_xpClear = 0.1,
		_origin = nil :: any,
	}, Coins)
	bindFeed(self)
	bindPill(self)
	-- (2026-10-27 polish) Style = "XP" on the template's coin feed: Final.XPFeed shows the lines (their timing from
	-- Screen.XPFeed: Stagger apart, each showing Clear after it lands)
	do
		local me: any = self
		local root = screen :: Instance
		local styled = root:FindFirstChild("CoinFeed")
		me._xp = styled ~= nil and styled:GetAttribute("Style") == "XP"
		local xpFeed = root:FindFirstChild("XPFeed")
		if xpFeed ~= nil then
			local stagger, clear = xpFeed:GetAttribute("Stagger"), xpFeed:GetAttribute("Clear")
			me._xpStagger = if type(stagger) == "number" then stagger else 0.18
			me._xpClear = if type(clear) == "number" then clear else 0.1
		end
	end
""",
    ),
    (
        """function Coins.OnEvent(self: Coins, name: string, payload: any, now: number?)""",
        """-- (2026-10-27 polish, XP8) where a Style = "XP" feed's flying coins leave: fn(kind?, key?) -> (Vector2?, key?) in design
-- px (Final wires Final.XPFeed:CoinOriginDesign); nil = the coin feed's centre
function Coins.SetCoinOrigin(self: Coins, fn: ((string?, any?) -> (Vector2?, any?))?)
	(self :: any)._origin = fn
end

function Coins.OnEvent(self: Coins, name: string, payload: any, now: number?)""",
    ),
    (
        """	out.HasReward = s._group ~= nil
""",
        """	out.HasReward = s._group ~= nil
	out.Style = if s._xp then "XP" else "Goo" -- (2026-10-27 polish)
	out.CoinOrigin = s._origin ~= nil
""",
    ),
]
