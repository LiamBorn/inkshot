-- push RoundEnd.lua (lead fix 2026-11-18): checksum-first, single-match hunks, compile check, UpdateSourceAsync
local SES = game:GetService("ScriptEditorService")
local target = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew.RoundEnd
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local src = target.Source
if #src ~= 25388 or sum(src) ~= 1569530526 then return "before mismatch: " .. #src .. " " .. sum(src) end
local hunks = {
	{ [=[	  MATCH POINT (M19, D15)  at a RoundStart while a side needs one more round win (TeamScores against ScoreLimit - 1; and
]=],
	[=[	  MATCH POINT (M19, D15)  PointDelay s after a RoundStart (lead, 2026-11-18: once MatchTripController's "ROUND n" stamp
	                          and its GO! are gone) while a side needs one more round win (TeamScores against ScoreLimit - 1; and
]=] },
	{ [=[RoundEnd.PointHold, RoundEnd.PointFade = 2.6, 0.3 -- held, then gone (Quad Out)
]=],
	[=[RoundEnd.PointHold, RoundEnd.PointFade = 2.6, 0.3 -- held, then gone (Quad Out)
-- (2026-11-18, the lead, after the live Duel) the words wait this long after the RoundStart: at once, MatchTripController's
-- "ROUND n" stamp (RoundBeforeGo 1.15 s, then GO! held GoHold 0.85 s, then its dry-away) covered "POINT" with its splat
RoundEnd.PointDelay = 2.2
]=] },
	{ [=[	_roundAt: number?, -- the last RoundStart
]=],
	[=[	_roundAt: number?, -- the last RoundStart
	_pointAt: number?, -- (lead) MATCH POINT begins then (PointDelay after its RoundStart)
	_pointRound: number?,
]=] },
	{ [=[		_roundAt = nil,
		_ended = nil,
]=],
	[=[		_roundAt = nil,
		_pointAt = nil,
		_pointRound = nil,
		_ended = nil,
]=] },
	{ [=[	take(self, bannerText(payload, data), now) -- (D14) the words replace the band's ROUND OVER! / ROUND DRAW!
]=],
	[=[	self._pointAt = nil -- (lead) a MATCH POINT still waiting is dropped
	take(self, bannerText(payload, data), now) -- (D14) the words replace the band's ROUND OVER! / ROUND DRAW!
]=] },
	{ [=[	self._roundAt = now
	self._splatAt = nil
]=],
	[=[	self._roundAt = now
	self._splatAt = nil
	self._pointAt = nil
]=] },
	{ [=[	take(self, bannerText(payload, data), now) -- the band's "ROUND n" row would sit under the words
	begin(self, "Point", now, tonumber(data.Round))
end
]=],
	[=[	take(self, bannerText(payload, data), now) -- the band's "ROUND n" row would sit under the words
	-- (2026-11-18, the lead) the words wait PointDelay s for the "ROUND n" stamp and GO! (Step begins them)
	self._pointAt, self._pointRound = now + RoundEnd.PointDelay, tonumber(data.Round)
end
]=] },
	{ [=[	local last = self._lastStep
	self._lastStep = now
	local showing = self._showing
]=],
	[=[	local last = self._lastStep
	self._lastStep = now
	local pointAt = self._pointAt
	if pointAt ~= nil and now >= pointAt - 1e-9 then
		self._pointAt = nil -- (lead) MATCH POINT's wait is over: it begins at its time
		begin(self, "Point", pointAt, self._pointRound)
	end
	local showing = self._showing
]=] },
	{ [=[	self._roundAt = nil
	self._lastStep = nil
]=],
	[=[	self._roundAt = nil
	self._pointAt = nil
	self._lastStep = nil
]=] },
	{ [=[		Took = self._took,
]=],
	[=[		Took = self._took,
		PointAt = self._pointAt, -- (lead) MATCH POINT waiting to begin
]=] },
}
for i, pair in hunks do
	local a = string.find(src, pair[1], 1, true)
	if a == nil then return "hunk " .. i .. " not found" end
	if string.find(src, pair[1], a + 1, true) ~= nil then return "hunk " .. i .. " twice" end
	src = string.sub(src, 1, a - 1) .. pair[2] .. string.sub(src, a + #pair[1])
end
if #src ~= 26473 or sum(src) ~= 2318926051 then return "after mismatch: " .. #src .. " " .. sum(src) end
local ok, err = loadstring(src)
if not ok then return "compile: " .. tostring(err) end
SES:UpdateSourceAsync(target, function() return src end)
local now = target.Source
return "RoundEnd.lua pushed: " .. #now .. " / " .. sum(now) .. (if #now == 26473 and sum(now) == 2318926051 then " (match)" else " (MISMATCH)")
