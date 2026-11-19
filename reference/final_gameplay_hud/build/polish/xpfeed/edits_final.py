# Final (GameplayHUDNew.Final) edits for the 10-27 polish XP Feed: exact old -> new pairs, applied in order.
EDITS = [
    (
        """	Children (sessions, CONTRACT.md): Roster (the top 10), Announce (the announcement plate + ability banner), Coins (the
	coin feed + currency pill). Each is optional: a missing or failing child leaves the others running.""",
        """	Children (sessions, CONTRACT.md): Roster (the top 10), Announce (the announcement plate + ability banner), Coins (the
	coin feed + currency pill), XPFeed (2026-10-27 polish, build/polish/CONTRACT.md: the XP Feed lines that replace the
	orange coin line on a Screen.CoinFeed with Style = "XP"; Coins' flying coins then leave its lines, wired in new()).
	Each is optional: a missing or failing child leaves the others running.""",
    ),
    (
        """local Coins: any = optional(script:FindFirstChild("Coins"))
""",
        """local Coins: any = optional(script:FindFirstChild("Coins"))
-- (2026-10-27 polish) the XP Feed (Final.XPFeed): it binds only on a Style = "XP" coin feed
local XPFeed: any = optional(script:FindFirstChild("XPFeed"))
""",
    ),
    (
        """	for _, entry in { { "Roster", Roster }, { "Announce", Announce }, { "Coins", Coins } } do
		local name, module = entry[1] :: string, entry[2]
		if module ~= nil and type(module.new) == "function" then
			local ok, built = pcall(module.new, childCtx)
			if ok and built ~= nil then
				table.insert(s._children, { Name = name, Binder = built })
			elseif not ok then
				warn("[GameplayHUDNew.Final] " .. name .. ".new: " .. tostring(built))
			end
		end
	end
	return self
end""",
        """	-- (2026-10-27 polish) XPFeed before Coins: it takes each reward line and steps first, so a line's coins find it
	for _, entry in { { "Roster", Roster }, { "Announce", Announce }, { "XPFeed", XPFeed }, { "Coins", Coins } } do
		local name, module = entry[1] :: string, entry[2]
		if module ~= nil and type(module.new) == "function" then
			local ok, built = pcall(module.new, childCtx)
			if ok and built ~= nil then
				table.insert(s._children, { Name = name, Binder = built })
			elseif not ok then
				warn("[GameplayHUDNew.Final] " .. name .. ".new: " .. tostring(built))
			end
		end
	end
	-- (2026-10-27 polish, XP8) the flying coins leave the XP Feed line's number (design px); without an XP Feed they
	-- keep the coin feed's spots
	local xpFeed, coinFeed = nil, nil
	for _, c in s._children do
		if c.Name == "XPFeed" then
			xpFeed = c.Binder
		elseif c.Name == "Coins" then
			coinFeed = c.Binder
		end
	end
	if xpFeed ~= nil and coinFeed ~= nil and type(coinFeed.SetCoinOrigin) == "function" and type(xpFeed.CoinOriginDesign) == "function" then
		local feed: any = xpFeed
		local ok, err = pcall(coinFeed.SetCoinOrigin, coinFeed, function(kind: string?, key: any?): (Vector2?, any?)
			return feed:CoinOriginDesign(kind, key)
		end)
		if not ok then
			warn("[GameplayHUDNew.Final] Coins:SetCoinOrigin: " .. tostring(err))
		end
	end
	return self
end""",
    ),
    (
        """function Final.OnReward(self: any, lines: { any }, now: number?)
	local coins = childNamed(self, "Coins")
	if coins ~= nil and type(coins.OnReward) == "function" then
		local ok, err = pcall(coins.OnReward, coins, lines, now or self._now)
		if not ok then
			warn("[GameplayHUDNew.Final] Coins:OnReward: " .. tostring(err))
		end
	end
end""",
        """-- the coins the viewer earned: (2026-10-27 polish) the XP Feed's lines first, then the coin feed (its line or, on an XP
-- feed, only its flying coins and the pill)
function Final.OnReward(self: any, lines: { any }, now: number?)
	for _, name in { "XPFeed", "Coins" } do
		local child = childNamed(self, name)
		if child ~= nil and type(child.OnReward) == "function" then
			local ok, err = pcall(child.OnReward, child, lines, now or self._now)
			if not ok then
				warn("[GameplayHUDNew.Final] " .. name .. ":OnReward: " .. tostring(err))
			end
		end
	end
end""",
    ),
]
