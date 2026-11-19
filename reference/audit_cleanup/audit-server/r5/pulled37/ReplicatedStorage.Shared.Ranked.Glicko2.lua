--!strict
--[[
	Glicko2 — Mark Glickman's Glicko-2 rating system ("Example of the Glicko-2 system", 2012/2022).

	Ratings are passed and returned on the Glicko scale (rating ~1500, deviation RD ~350,
	volatility ~0.06); the maths runs on the Glicko-2 scale (mu = (r - 1500) / Scale,
	phi = RD / Scale). One call = one rating period against `opponents` (a ranked match is one
	period). The volatility step uses the paper's Illinois iteration.
	Pure (no services, no state). Owner: Chat 22.
]]

export type Rating = {
	Rating: number,
	Rd: number,
	Volatility: number,
}

export type Opponent = {
	Rating: number,
	Rd: number,
	Score: number, -- 1 win, 0.5 draw, 0 loss (from the rated player's point of view)
}

export type Options = {
	Tau: number,
	Scale: number?, -- default 173.7178
	Tolerance: number?, -- default 1e-6
}

local Glicko2 = {}

local BASE = 1500
local DEFAULT_SCALE = 173.7178
local PI_SQUARED = math.pi * math.pi
local MAX_ITERATIONS = 100
local MIN_INFORMATION = 1e-12

-- g(phi): discounts an opponent's result by their uncertainty.
function Glicko2.g(phi: number): number
	return 1 / math.sqrt(1 + 3 * phi * phi / PI_SQUARED)
end

-- Expected score of a player at `mu` against an opponent at (`muJ`, `phiJ`) (Glicko-2 scale).
function Glicko2.expected(mu: number, muJ: number, phiJ: number): number
	return 1 / (1 + math.exp(-Glicko2.g(phiJ) * (mu - muJ)))
end

-- Expected score on the Glicko scale (menus, matchmaking diagnostics).
function Glicko2.expectedScore(rating: number, opponentRating: number, opponentRd: number, scale: number?): number
	local s = scale or DEFAULT_SCALE
	return Glicko2.expected((rating - BASE) / s, (opponentRating - BASE) / s, opponentRd / s)
end

-- Step 5: the new volatility (Illinois algorithm on f(x) = 0).
local function newVolatility(sigma: number, phi: number, v: number, delta: number, tau: number, tolerance: number): number
	local a = math.log(sigma * sigma)
	local phiSquared = phi * phi
	local deltaSquared = delta * delta
	local tauSquared = tau * tau
	local function f(x: number): number
		local ex = math.exp(x)
		local denominator = phiSquared + v + ex
		return ex * (deltaSquared - phiSquared - v - ex) / (2 * denominator * denominator) - (x - a) / tauSquared
	end

	local lower = a
	local upper: number
	if deltaSquared > phiSquared + v then
		upper = math.log(deltaSquared - phiSquared - v)
	else
		local k = 1
		while f(a - k * tau) < 0 and k < MAX_ITERATIONS do
			k += 1
		end
		upper = a - k * tau
	end

	local fLower, fUpper = f(lower), f(upper)
	local iterations = 0
	while math.abs(upper - lower) > tolerance and iterations < MAX_ITERATIONS do
		local c = lower + (lower - upper) * fLower / (fUpper - fLower)
		local fC = f(c)
		if fC * fUpper <= 0 then
			lower, fLower = upper, fUpper
		else
			fLower /= 2
		end
		upper, fUpper = c, fC
		iterations += 1
	end
	return math.exp(lower / 2)
end

--[[
	One rating period. With no opponents only the deviation grows (the paper's inactive player:
	phi' = sqrt(phi^2 + sigma^2)). Never modifies its arguments.
]]
function Glicko2.update(player: Rating, opponents: { Opponent }, options: Options): Rating
	local scale = options.Scale or DEFAULT_SCALE
	local tolerance = options.Tolerance or 1e-6
	local mu = (player.Rating - BASE) / scale
	local phi = player.Rd / scale
	local sigma = player.Volatility

	if #opponents == 0 then
		local phiStar = math.sqrt(phi * phi + sigma * sigma)
		return { Rating = player.Rating, Rd = phiStar * scale, Volatility = sigma }
	end

	local information = 0
	local improvement = 0
	for _, opponent in opponents do
		local muJ = (opponent.Rating - BASE) / scale
		local phiJ = opponent.Rd / scale
		local gJ = Glicko2.g(phiJ)
		local e = Glicko2.expected(mu, muJ, phiJ)
		information += gJ * gJ * e * (1 - e)
		improvement += gJ * (opponent.Score - e)
	end
	local v = 1 / math.max(information, MIN_INFORMATION)
	local delta = v * improvement

	local sigmaPrime = newVolatility(sigma, phi, v, delta, options.Tau, tolerance)
	local phiStar = math.sqrt(phi * phi + sigmaPrime * sigmaPrime)
	local phiPrime = 1 / math.sqrt(1 / (phiStar * phiStar) + 1 / v)
	local muPrime = mu + phiPrime * phiPrime * improvement
	return {
		Rating = muPrime * scale + BASE,
		Rd = phiPrime * scale,
		Volatility = sigmaPrime,
	}
end

--[[
	`periods` empty rating periods (inactivity): RD grows as sqrt(RD^2 + periods * sigma^2 * Scale^2),
	never above `maxRd`.
]]
function Glicko2.decay(player: Rating, periods: number, maxRd: number, scale: number?): Rating
	local s = scale or DEFAULT_SCALE
	if periods <= 0 then
		return { Rating = player.Rating, Rd = player.Rd, Volatility = player.Volatility }
	end
	local phi = player.Rd / s
	local grown = math.sqrt(phi * phi + periods * player.Volatility * player.Volatility) * s
	return { Rating = player.Rating, Rd = math.min(maxRd, grown), Volatility = player.Volatility }
end

return table.freeze(Glicko2)
