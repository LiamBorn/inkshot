--!strict
--[[
	InkPredictor — the local combatant's predicted ink tank for the weapon's fire gate and reticle.

	The server's Ink attribute (quantised, <= 10 Hz) lags our own spends by about one round trip, so the
	prediction is: serverInk - (spends made after the attribute update minus one RTT). Spends older
	than that are assumed to be included in the server value. The server stays authoritative: a shot
	the server refuses for lack of ink only costs a cosmetic tracer.

		local ink = InkPredictor.new(clock?)
		ink:SetServerInk(value)             -- on every Ink attribute change
		ink:Spend(amount)
		ink:Get(rtt): number
	Owner: Chat 07.
]]

type Spend = { Time: number, Amount: number }

local HISTORY = 2 -- seconds of spends kept
local MARGIN = 0.05 -- seconds of slack on the RTT estimate

local InkPredictor = {}
InkPredictor.__index = InkPredictor

type Fields = {
	_clock: () -> number,
	_server: number,
	_serverTime: number,
	_spends: { Spend },
}

export type Predictor = typeof(setmetatable({} :: Fields, InkPredictor))

function InkPredictor.new(clock: (() -> number)?): Predictor
	return setmetatable({
		_clock = clock or os.clock,
		_server = 0,
		_serverTime = -math.huge,
		_spends = {},
	} :: Fields, InkPredictor)
end

function InkPredictor.SetServerInk(self: Predictor, value: number)
	if type(value) ~= "number" or value ~= value then
		return
	end
	self._server = value
	self._serverTime = self._clock()
end

function InkPredictor.Spend(self: Predictor, amount: number)
	local now = self._clock()
	table.insert(self._spends, { Time = now, Amount = amount })
	-- Forget old spends.
	local spends = self._spends
	while #spends > 0 and now - spends[1].Time > HISTORY do
		table.remove(spends, 1)
	end
end

function InkPredictor.Get(self: Predictor, rtt: number?): number
	local cutoff = self._serverTime - (rtt or 0) - MARGIN
	local pending = 0
	for _, spend in self._spends do
		if spend.Time > cutoff then
			pending += spend.Amount
		end
	end
	return math.max(0, self._server - pending)
end

function InkPredictor.GetServerInk(self: Predictor): number
	return self._server
end

function InkPredictor.Reset(self: Predictor)
	table.clear(self._spends)
end

return InkPredictor
