--!strict
--[[
	Accolades — the award titles of the top-5 line-up (reference/match_end/PLAN.md §7.1, CONTRACT.md §4): each
	top-5 player shows up to MatchEndConfig.Awards.MaxPerPlayer titles they earned, best first ("Mercenary" /
	"Got 14 kills!"). The list is plain data (decided D8; it avoids Nintendo terms), so titles, reasons and
	thresholds can change at any time.

	The server picks each player's awards once (MatchService/MatchMachine builds MatchResults.Showcase) and sends
	the ids with the number each reason shows; clients only call describe(id, value).

	Best first: the MVP title always leads. The others are ordered by how far the player went past the award's
	bar (value / Min; for "at most" rules such as Survivor: (Max + 1) / (value + 1)), ties in list order. "Top5"
	is the fallback when nothing else qualifies, so every player has at least one title.

	Weapon classes (Sharpshooter, Demolisher, Close Quarters count splats per class): the game tells its guns apart
	by their WeaponConfig blocks (the shop's tabs sort the same guns: ShopModel Rifles / Snipers / Shotguns /
	Misc). A Charger is a "Sniper", a Blaster with Blaster.Rocket a "Rocket", a Shooter firing Pellets a
	"Shotgun", a SemiAuto Shooter a "Pistol", any other Shooter a "Rifle", other archetypes go by their archetype
	name; SubWeaponConfig bombs are "Grenade". Accolades.WeaponClasses is that map for every weapon and sub id
	(built once from the configs: the one place the classes live); WeaponKills ids map through it.

		Accolades.List                          -- the award table (data)
		Accolades.WeaponClasses                 -- { [itemId]: class }
		Accolades.classOf(itemId) -> string?
		Accolades.classKills(weaponKills?) -> { [class]: number }
		Accolades.pick(stats, max?) -> ({ string }, { number })   -- ids best first + each reason's number
		Accolades.describe(id, value) -> (title, reason)          -- unknown id -> ("", "")

	Pure: no services, no instances. Owner: match end build, helper A, 2026-10-09 (CONTRACT.md §4).
]]

local MatchEndConfig = require(script.Parent.Parent.Config.MatchEndConfig)
local SubWeaponConfig = require(script.Parent.Parent.Config.SubWeaponConfig)
local WeaponConfig = require(script.Parent.Parent.Config.WeaponConfig)

export type AwardStats = {
	Kills: number,
	Deaths: number,
	Assists: number,
	Captures: number,
	Returns: number,
	Headshots: number,
	Dominations: number,
	BestStreak: number,
	Score: number,
	IsMvp: boolean,
	ClassKills: { [string]: number }?, -- splats per weapon class ("Sniper", "Shotgun", "Rocket", ...)
}

export type Award = {
	Id: string,
	Title: string,
	Reason: string, -- with one %d for the value, or none
	One: string?, -- the reason when the value is exactly 1 (singular)
	Stat: string?, -- the AwardStats field the rule reads and the reason shows
	Class: string?, -- a weapon class: the rule reads ClassKills[Class]
	Min: number?, -- qualifies when the value >= Min
	Max: number?, -- qualifies when the value <= Max ...
	MinKills: number?, -- ... and Kills >= MinKills
	Mvp: boolean?, -- qualifies when IsMvp (the value shown is the Score)
	Fallback: boolean?, -- given only when nothing else qualifies
}

local Accolades = {}

-- PLAN.md §7.1 (decided D8). The order breaks ties in "best first".
Accolades.List = table.freeze({
	table.freeze({ Id = "Mvp", Title = "MVP", Reason = "Top score!", Stat = "Score", Mvp = true }),
	table.freeze({ Id = "Mercenary", Title = "Mercenary", Reason = "Got %d kills!", Stat = "Kills", Min = 5 }),
	table.freeze({ Id = "TeamPlayer", Title = "Team Player", Reason = "%d assists!", Stat = "Assists", Min = 4 }),
	table.freeze({
		Id = "FlagRunner",
		Title = "Flag Runner",
		Reason = "Captured %d flags!",
		One = "Captured 1 flag!",
		Stat = "Captures",
		Min = 1,
	}),
	table.freeze({ Id = "FlagGuardian", Title = "Flag Guardian", Reason = "Returned %d flags!", Stat = "Returns", Min = 2 }),
	table.freeze({ Id = "Headhunter", Title = "Headhunter", Reason = "%d headshot kills!", Stat = "Headshots", Min = 3 }),
	table.freeze({ Id = "Unstoppable", Title = "Unstoppable", Reason = "%d kill streak!", Stat = "BestStreak", Min = 5 }),
	table.freeze({ Id = "Dominator", Title = "Dominator", Reason = "Dominated %d times!", Stat = "Dominations", Min = 2 }),
	table.freeze({
		Id = "Survivor",
		Title = "Survivor",
		Reason = "Only %d deaths!",
		One = "Only 1 death!",
		Stat = "Deaths",
		Max = 2,
		MinKills = 3,
	}),
	table.freeze({ Id = "Sharpshooter", Title = "Sharpshooter", Reason = "%d sniper kills!", Class = "Sniper", Min = 3 }),
	table.freeze({ Id = "Demolisher", Title = "Demolisher", Reason = "%d rocket kills!", Class = "Rocket", Min = 3 }),
	table.freeze({ Id = "CloseQuarters", Title = "Close Quarters", Reason = "%d shotgun kills!", Class = "Shotgun", Min = 3 }),
	table.freeze({ Id = "Top5", Title = "Top 5", Reason = "Top 5 finish!", Fallback = true }),
} :: { Award })

Accolades.FallbackId = "Top5"

local BY_ID: { [string]: Award } = {}
for _, award in Accolades.List do
	BY_ID[award.Id] = award
end

------------------------------------------------------------------------------------------------
-- Weapon classes
------------------------------------------------------------------------------------------------

-- The class of one WeaponConfig weapon entry (see the header).
local function weaponClass(entry: any): string?
	if type(entry) ~= "table" then
		return nil
	end
	local archetype = entry.Archetype
	if archetype == "Charger" then
		return "Sniper"
	end
	if type(entry.Blaster) == "table" and entry.Blaster.Rocket == true then
		return "Rocket"
	end
	if type(entry.Pellets) == "table" then
		return "Shotgun"
	end
	if archetype == "Shooter" then
		return if entry.SemiAuto == true then "Pistol" else "Rifle"
	end
	return if type(archetype) == "string" and archetype ~= "" then archetype else nil
end

local function buildClasses(): { [string]: string }
	local classes: { [string]: string } = {}
	local weapons: any = (WeaponConfig :: any).Weapons
	if type(weapons) == "table" then
		for id, entry in weapons do
			local class = weaponClass(entry)
			if type(id) == "string" and class ~= nil then
				classes[id] = class
			end
		end
	end
	local subs: any = (SubWeaponConfig :: any).Subs
	if type(subs) == "table" then
		for id, entry in subs do
			if type(id) == "string" and type(entry) == "table" and entry.Kind == "Bomb" then
				classes[id] = "Grenade"
			end
		end
	end
	return classes
end

-- { [weapon or sub id]: class }, e.g. InkSniper = "Sniper", InkRPG = "Rocket", InkShotgun = "Shotgun".
Accolades.WeaponClasses = table.freeze(buildClasses())

function Accolades.classOf(itemId: any): string?
	if type(itemId) ~= "string" then
		return nil
	end
	return Accolades.WeaponClasses[itemId]
end

-- A finite number >= 0, else 0.
local function count(value: any): number
	if type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge then
		return math.max(0, value)
	end
	return 0
end

-- Splats per weapon class from a results row's WeaponKills (splats per item id); unknown ids are left out.
function Accolades.classKills(weaponKills: { [string]: number }?): { [string]: number }
	local totals: { [string]: number } = {}
	if type(weaponKills) ~= "table" then
		return totals
	end
	for itemId, splats in weaponKills do
		local class = Accolades.classOf(itemId)
		local amount = count(splats)
		if class ~= nil and amount > 0 then
			totals[class] = (totals[class] or 0) + amount
		end
	end
	return totals
end

------------------------------------------------------------------------------------------------
-- Picking and describing
------------------------------------------------------------------------------------------------

local function whole(value: any): number
	return math.floor(count(value) + 0.5)
end

-- The number an award's rule reads (and its reason shows).
local function valueOf(award: Award, stats: any): number
	if award.Class ~= nil then
		local classKills = stats.ClassKills
		return if type(classKills) == "table" then whole(classKills[award.Class]) else 0
	end
	if award.Stat ~= nil then
		return whole(stats[award.Stat])
	end
	return 0
end

-- How strongly `stats` earns `award` (higher = shown earlier), or nil when it does not qualify.
local function strengthOf(award: Award, value: number, stats: any): number?
	if award.Fallback then
		return nil
	end
	if award.Mvp then
		return if stats.IsMvp == true then math.huge else nil
	end
	local min, max = award.Min, award.Max
	if min ~= nil then
		if min <= 0 or value < min then
			return nil
		end
		return value / min
	end
	if max ~= nil then
		if value > max or whole(stats.Kills) < (award.MinKills or 0) then
			return nil
		end
		return (max + 1) / (value + 1)
	end
	return nil
end

--[[
	The awards `stats` earns, best first (the MVP title leads; the rest by how far past the bar, ties in list
	order), at most `max` (default MatchEndConfig.Awards.MaxPerPlayer, at least 1), and the number each reason
	shows (same order; the MVP's is its Score, Top5's 0). Nothing earned: { "Top5" }, { 0 }.
]]
function Accolades.pick(stats: AwardStats, max: number?): ({ string }, { number })
	local source: any = if type(stats) == "table" then stats else {}
	local limit = math.max(1, math.floor(count(max or MatchEndConfig.Awards.MaxPerPlayer)))
	local earned: { { Id: string, Value: number, Strength: number, Order: number } } = {}
	for index, award in Accolades.List do
		local value = valueOf(award, source)
		local strength = strengthOf(award, value, source)
		if strength ~= nil then
			table.insert(earned, { Id = award.Id, Value = value, Strength = strength, Order = index })
		end
	end
	table.sort(earned, function(a, b): boolean
		if a.Strength ~= b.Strength then
			return a.Strength > b.Strength
		end
		return a.Order < b.Order
	end)
	local ids: { string } = {}
	local values: { number } = {}
	for index = 1, math.min(limit, #earned) do
		table.insert(ids, earned[index].Id)
		table.insert(values, earned[index].Value)
	end
	if #ids == 0 then
		table.insert(ids, Accolades.FallbackId)
		table.insert(values, 0)
	end
	return ids, values
end

--[[
	The title and the reason text of award `id` showing `value` ("Mercenary", "Got 14 kills!"); a reason with no
	number ignores it. An unknown id gives ("", "").
]]
function Accolades.describe(id: string, value: number): (string, string)
	local award = if type(id) == "string" then BY_ID[id] else nil
	if award == nil then
		return "", ""
	end
	local n = whole(value)
	local reason = award.Reason
	if award.One ~= nil and n == 1 then
		reason = award.One
	elseif string.find(reason, "%d", 1, true) ~= nil then
		reason = string.format(reason, n)
	end
	return award.Title, reason
end

return table.freeze(Accolades)
