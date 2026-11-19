--!strict
--[[
	QuestMatch — how much a quest event moves a quest slot (reference/quests/PLAN.md §4.4). Pure.
	QuestService turns server events into QuestEvents (one per player) and feeds every slot of that player.

		QuestMatch.amount(slot, event) -> number          what the event adds (0 = not this quest's event)
		QuestMatch.advance(slot, event, roundValue?) -> (progress, roundValue)
		    Week scope: progress + amount, capped at the target.
		    Round scope: roundValue + amount (this round so far); progress = the best round, capped.
		QuestMatch.done(slot) -> boolean                   progress reached the target
		QuestMatch.scope(slot) -> "Week" | "Round"

	QuestEvent = {
		Source: string,       -- QuestCatalog.Sources key
		Amount: number?,      -- default 1 (Damage HP, Turf points, Score, Coins)
		WeaponId: string?,    -- the splat's EliminationEvent.WeaponId
		SubWeaponId: string?, -- the splat's EliminationEvent.SubWeaponId (a grenade splat has no WeaponId)
		Headshot: boolean?,
		Distance: number?,    -- studs from the killer to the victim at the splat
		ModeId: string?,      -- the round's mode (Win)
	}
	Owner: weekly quests build (lead), 2026-10-10.
]]

local QuestCatalog = require(script.Parent.Parent.Config.QuestCatalog)

export type QuestEvent = {
	Source: string,
	Amount: number?,
	WeaponId: string?,
	SubWeaponId: string?,
	Headshot: boolean?,
	Distance: number?,
	ModeId: string?,
}

type SlotLike = {
	Template: string,
	Variant: { Weapon: string? }?,
	Target: number,
	Progress: number,
}

local QuestMatch = {}

local function whole(value: any): number
	if type(value) == "number" and value == value and value ~= math.huge and value > 0 then
		return math.floor(value)
	end
	return 0
end

function QuestMatch.scope(slot: SlotLike): "Week" | "Round"
	local template = QuestCatalog.Templates[slot.Template]
	return if template ~= nil and template.Scope == "Round" then "Round" else "Week"
end

function QuestMatch.amount(slot: SlotLike, event: QuestEvent): number
	local template = QuestCatalog.Templates[slot.Template]
	if template == nil or template.Source ~= event.Source then
		return 0
	end
	local filter = template.Filter
	if filter ~= nil then
		if filter.Weapon ~= nil then
			local wanted = if filter.Weapon == "$weapon" then (slot.Variant and slot.Variant.Weapon) else filter.Weapon
			if wanted == nil or event.WeaponId ~= wanted then
				return 0
			end
		end
		if filter.SubWeapon ~= nil and event.SubWeaponId ~= filter.SubWeapon then
			return 0
		end
		if filter.Headshot == true and event.Headshot ~= true then
			return 0
		end
		if filter.MinDistance ~= nil and (event.Distance or 0) < filter.MinDistance then
			return 0
		end
		if filter.Mode ~= nil and event.ModeId ~= filter.Mode then
			return 0
		end
	end
	if event.Amount == nil then
		return 1
	end
	return whole(event.Amount)
end

function QuestMatch.advance(slot: SlotLike, event: QuestEvent, roundValue: number?): (number, number)
	local progress = math.clamp(whole(slot.Progress), 0, slot.Target)
	local round = whole(roundValue)
	local add = QuestMatch.amount(slot, event)
	if add <= 0 then
		return progress, round
	end
	if QuestMatch.scope(slot) == "Round" then
		round += add
		return math.min(slot.Target, math.max(progress, round)), round
	end
	return math.min(slot.Target, progress + add), round
end

function QuestMatch.done(slot: SlotLike): boolean
	return slot.Target > 0 and slot.Progress >= slot.Target
end

return table.freeze(QuestMatch)
