--!strict
--[[
	Showroom.Range.Meter — the Test Range's DPS meter (FinalWeapons PLAN §5f R9, wf-range 2026-11-04). Pure.
	DAMAGE PER SECOND = the damage since your first hit ÷ the time since it (at least 1 s); TOTAL DAMAGE counts every
	hit's damage; HEADSHOTS counts head-zone hits. T (reset) puts all three back to 0.

	  Meter.new() -> Meter     meter:Add(amount, head, now)     meter:Read(now) -> Reading     meter:Reset()
	  Meter.dps(total, firstAt?, now) -> number
	Owner: wf-range (FinalWeapons build).
]]

export type Reading = { Dps: number, Total: number, Heads: number }

export type Meter = {
	Add: (self: Meter, amount: number, head: boolean?, now: number) -> (),
	Read: (self: Meter, now: number) -> Reading,
	Reset: (self: Meter) -> (),
}

local Meter = {}

Meter.MinWindow = 1 -- seconds: the DPS divides by at least this

function Meter.dps(total: number, firstAt: number?, now: number): number
	if firstAt == nil or total <= 0 then
		return 0
	end
	return total / math.max(Meter.MinWindow, now - firstAt)
end

function Meter.new(): Meter
	local total = 0
	local heads = 0
	local firstAt: number? = nil
	local self = {} :: Meter

	function self.Add(_self: Meter, amount: number, head: boolean?, now: number)
		if type(amount) ~= "number" or amount ~= amount or amount <= 0 then
			return
		end
		if firstAt == nil then
			firstAt = now
		end
		total += amount
		if head == true then
			heads += 1
		end
	end

	function self.Read(_self: Meter, now: number): Reading
		return { Dps = Meter.dps(total, firstAt, now), Total = total, Heads = heads }
	end

	function self.Reset(_self: Meter)
		total, heads, firstAt = 0, 0, nil
	end

	return self
end

return table.freeze(Meter)
