--!strict
--[[
	Missions/MissionsDraw — a player's daily challenges (reference/missions/PLAN.md §4, D2 / D4; build/CONTRACT.md §3).
	Pure: the server passes what it knows. A daily slot = a Shared/Config/QuestCatalog template at MissionsConfig.Tier's
	target (Easy), so the weekly quests' counting (Shared/Quests/QuestMatch) counts it as is.

		MissionsDraw.draw(userId, day, context, config?) -> { Slot }      MissionsConfig.SlotsPerDay slots
		MissionsDraw.redraw(slots, indices, userId, day, context, config?) -> { [number]: Slot }?
		    RESET (D4): a fresh slot for each index, never a template that is in `slots` now (so every redrawn row
		    changes); nil when the pool can't fill them all (nothing is changed then)
		MissionsDraw.fill(slots, userId, day, context, config?) -> number  tops `slots` up to SlotsPerDay (a slot dropped
		                                                                   by a repair); returns how many it added
		MissionsDraw.swap(slots, index, userId, day, context, config?) -> Slot?   a fresh slot for an impossible one
		MissionsDraw.possible(slot, context) -> boolean     its requirements still hold (mode / pads / owned gun)
		MissionsDraw.candidates(context, config?) -> { Candidate }   everything a draw may pick, in a fixed order
		MissionsDraw.makeSlot(templateId, variant, config?) -> Slot?
		MissionsDraw.validate(config?) -> { string }        problems (empty = fine); a spec runs it

	The rules (the weekly draw's, Shared/Quests/QuestDraw, made daily):
	  1. a template is eligible when it is enabled, has a target for MissionsConfig.Tier, counts over the whole day
	     (Scope "Round" templates are left out: the dailies keep no per-round values) and its Requires hold (Mode in
	     context.Modes, JumpPads = context.JumpPads, Owns in context.Owned); "$weapon" templates expand to one variant
	     per gun the player owns (QuestDraw.weapons), sharing the template's Weight;
	  2. no template twice in one day (the variants of a "$weapon" template count as that template);
	  3. the least-used categories go first, so a day spreads over Splats / Weapon / Teamwork / Paint / Match ...;
	  4. yesterday's templates (context.LastDay) are avoided while others are eligible (MissionsConfig.AvoidYesterday);
	  5. a weighted pick with Random.new(QuestDraw.seed(userId, day, Salt)): the same player and day always get the same
	     draw, whatever order things happen in. RESET, top-ups and swaps use their own streams.
	A slot stores its text, target and reward, so catalog edits never change a challenge someone is working on.

	Context = { Owned: { [itemId]: true }, Modes: { [modeId]: true }, JumpPads: boolean?, LastDay: { string }? }
	(QuestService/QuestTracker.contextOf builds the first three from a profile and the rotation.)
	Owner: Missions build, ms-systems (2026-11-04).
]]

local ItemCatalog = require(game:GetService("ReplicatedStorage").Shared.Config.ItemCatalog) -- (audit 2026-11-13, round 4: shared#37) server only
local MissionsConfig = require(game:GetService("ReplicatedStorage").Shared.Config.MissionsConfig) -- (audit 2026-11-13, round 4: shared#37) server only
local QuestCatalog = require(game:GetService("ReplicatedStorage").Shared.Config.QuestCatalog) -- (audit 2026-11-13, round 4: shared#37) server only
local QuestDraw = require(game:GetService("ReplicatedStorage").Shared.Quests.QuestDraw) -- (audit 2026-11-13, round 4: shared#37) server only

export type Slot = {
	Template: string,
	Variant: { Weapon: string? },
	Text: string,
	Target: number,
	Progress: number,
	DoneAt: number, -- unix time it reached its target, 0 = not yet
	Claimed: boolean, -- its reward is in the profile (D3: paid only by a CLAIM)
	Coins: number,
	Gems: number,
}

export type Context = {
	Owned: { [string]: boolean },
	Modes: { [string]: boolean },
	JumpPads: boolean?,
	LastDay: { string }?,
}

export type Candidate = { Id: string, Category: string, Variant: { Weapon: string? }, Weight: number }

local MissionsDraw = {}

local STREAM_RESET = 7919
local STREAM_FILL = 104729
local STREAM_SWAP = 31

local function cfgOf(config: any?): any
	return config or MissionsConfig
end

local function requiresHold(template: QuestCatalog.Template, context: Context): boolean
	local requires = template.Requires
	if requires == nil then
		return true
	end
	if requires.Mode ~= nil and context.Modes[requires.Mode] ~= true then
		return false
	end
	if requires.JumpPads == true and context.JumpPads ~= true then
		return false
	end
	if requires.Owns ~= nil and context.Owned[requires.Owns] ~= true then
		return false
	end
	return true
end

local function eligible(template: QuestCatalog.Template, tier: string): boolean
	return template.Enabled ~= false and template.Targets[tier] ~= nil and template.Scope ~= "Round"
end

-- Everything a draw may pick for this context, in a fixed (catalog id) order.
function MissionsDraw.candidates(context: Context, config: any?): { Candidate }
	local cfg = cfgOf(config)
	local list: { Candidate } = {}
	for _, id in QuestCatalog.Ids do
		local template = QuestCatalog.Templates[id]
		if eligible(template, cfg.Tier) and requiresHold(template, context) then
			if template.Filter ~= nil and template.Filter.Weapon == "$weapon" then
				local guns = QuestDraw.weapons(context :: any)
				for _, gun in guns do
					table.insert(list, { Id = id, Category = template.Category, Variant = { Weapon = gun }, Weight = template.Weight / #guns })
				end
			else
				table.insert(list, { Id = id, Category = template.Category, Variant = {}, Weight = template.Weight })
			end
		end
	end
	return list
end

function MissionsDraw.makeSlot(templateId: string, variant: { Weapon: string? }?, config: any?): Slot?
	local cfg = cfgOf(config)
	local text, target = QuestDraw.render(templateId, cfg.Tier, variant)
	if text == nil or target == nil then
		return nil
	end
	return {
		Template = templateId,
		Variant = { Weapon = if variant ~= nil then variant.Weapon else nil },
		Text = text,
		Target = target,
		Progress = 0,
		DoneAt = 0,
		Claimed = false,
		Coins = math.max(0, math.floor(cfg.DailyReward.Coins or 0)),
		Gems = math.max(0, math.floor(cfg.DailyReward.Gems or 0)),
	}
end

-- A weighted pick among the candidates of the least-used categories.
local function pick(pool: { Candidate }, categories: { [string]: number }, rng: Random): Candidate?
	if #pool == 0 then
		return nil
	end
	local least = math.huge
	for _, entry in pool do
		least = math.min(least, categories[entry.Category] or 0)
	end
	local narrowed: { Candidate } = {}
	local total = 0
	for _, entry in pool do
		if (categories[entry.Category] or 0) == least then
			table.insert(narrowed, entry)
			total += math.max(0, entry.Weight)
		end
	end
	if total <= 0 then
		return narrowed[1]
	end
	local roll = rng:NextNumber() * total
	for _, entry in narrowed do
		roll -= math.max(0, entry.Weight)
		if roll < 0 then
			return entry
		end
	end
	return narrowed[#narrowed]
end

-- The candidates not using a template in `used` (nor in `avoid` while that leaves any).
local function poolOf(all: { Candidate }, used: { [string]: boolean }, avoid: { [string]: boolean }): { Candidate }
	local pool: { Candidate } = {}
	for _, entry in all do
		if not used[entry.Id] and not avoid[entry.Id] then
			table.insert(pool, entry)
		end
	end
	if #pool == 0 and next(avoid) ~= nil then
		for _, entry in all do
			if not used[entry.Id] then
				table.insert(pool, entry)
			end
		end
	end
	return pool
end

local function avoidOf(context: Context, cfg: any): { [string]: boolean }
	local avoid: { [string]: boolean } = {}
	if cfg.AvoidYesterday and context.LastDay ~= nil then
		for _, id in context.LastDay do
			avoid[id] = true
		end
	end
	return avoid
end

local function categoryOf(templateId: string): string
	local template = QuestCatalog.Templates[templateId]
	return if template ~= nil then template.Category else "?"
end

-- Draws `count` slots, never a template in `used` (which it extends), counting `categories`.
local function drawSome(
	count: number,
	all: { Candidate },
	used: { [string]: boolean },
	categories: { [string]: number },
	avoid: { [string]: boolean },
	rng: Random,
	cfg: any
): { Slot }
	local out: { Slot } = {}
	for _ = 1, count do
		local entry = pick(poolOf(all, used, avoid), categories, rng)
		if entry == nil then
			break
		end
		local slot = MissionsDraw.makeSlot(entry.Id, entry.Variant, cfg)
		used[entry.Id] = true
		if slot ~= nil then
			categories[entry.Category] = (categories[entry.Category] or 0) + 1
			table.insert(out, slot)
		end
	end
	return out
end

function MissionsDraw.draw(userId: number, day: number, context: Context, config: any?): { Slot }
	local cfg = cfgOf(config)
	local rng = Random.new(QuestDraw.seed(userId, day, cfg.Salt))
	return drawSome(math.max(0, math.floor(cfg.SlotsPerDay)), MissionsDraw.candidates(context, cfg), {}, {}, avoidOf(context, cfg), rng, cfg)
end

function MissionsDraw.redraw(slots: { Slot }, indices: { number }, userId: number, day: number, context: Context, config: any?): { [number]: Slot }?
	local cfg = cfgOf(config)
	local used: { [string]: boolean } = {}
	local categories: { [string]: number } = {}
	local replacing: { [number]: boolean } = {}
	for _, index in indices do
		replacing[index] = true
	end
	for index, slot in slots do
		used[slot.Template] = true -- the replaced ones too: a redrawn row always changes
		if not replacing[index] then
			local category = categoryOf(slot.Template)
			categories[category] = (categories[category] or 0) + 1
		end
	end
	local rng = Random.new(QuestDraw.seed(userId, day, cfg.Salt + STREAM_RESET))
	local fresh = drawSome(#indices, MissionsDraw.candidates(context, cfg), used, categories, avoidOf(context, cfg), rng, cfg)
	if #fresh < #indices then
		return nil
	end
	local out: { [number]: Slot } = {}
	for position, index in indices do
		out[index] = fresh[position]
	end
	return out
end

function MissionsDraw.fill(slots: { Slot }, userId: number, day: number, context: Context, config: any?): number
	local cfg = cfgOf(config)
	local missing = math.floor(cfg.SlotsPerDay) - #slots
	if missing <= 0 then
		return 0
	end
	local used: { [string]: boolean } = {}
	local categories: { [string]: number } = {}
	for _, slot in slots do
		used[slot.Template] = true
		local category = categoryOf(slot.Template)
		categories[category] = (categories[category] or 0) + 1
	end
	local rng = Random.new(QuestDraw.seed(userId, day, cfg.Salt + STREAM_FILL + #slots))
	local fresh = drawSome(missing, MissionsDraw.candidates(context, cfg), used, categories, avoidOf(context, cfg), rng, cfg)
	for _, slot in fresh do
		table.insert(slots, slot)
	end
	return #fresh
end

function MissionsDraw.possible(slot: Slot, context: Context): boolean
	local template = QuestCatalog.Templates[slot.Template]
	if template == nil or template.Enabled == false then
		return false
	end
	if not requiresHold(template, context) then
		return false
	end
	local weapon = slot.Variant and slot.Variant.Weapon
	if weapon ~= nil and context.Owned[weapon] ~= true then
		return false
	end
	return true
end

function MissionsDraw.swap(slots: { Slot }, index: number, userId: number, day: number, context: Context, config: any?): Slot?
	local cfg = cfgOf(config)
	local used: { [string]: boolean } = {}
	local categories: { [string]: number } = {}
	for i, slot in slots do
		used[slot.Template] = true
		if i ~= index then
			local category = categoryOf(slot.Template)
			categories[category] = (categories[category] or 0) + 1
		end
	end
	local rng = Random.new(QuestDraw.seed(userId, day, cfg.Salt + STREAM_SWAP * index + 3))
	return drawSome(1, MissionsDraw.candidates(context, cfg), used, categories, avoidOf(context, cfg), rng, cfg)[1]
end

function MissionsDraw.validate(config: any?): { string }
	local cfg = cfgOf(config)
	local problems: { string } = {}
	local function problem(text: string)
		table.insert(problems, text)
	end
	if type(cfg.SlotsPerDay) ~= "number" or cfg.SlotsPerDay < 1 or cfg.SlotsPerDay ~= math.floor(cfg.SlotsPerDay) then
		problem("MissionsConfig.SlotsPerDay must be a whole number >= 1")
	end
	local reward = cfg.DailyReward
	if type(reward) ~= "table" or type(reward.Coins) ~= "number" or reward.Coins < 0 or type(reward.Gems) ~= "number" or reward.Gems < 0 then
		problem("MissionsConfig.DailyReward must be { Coins >= 0, Gems >= 0 }")
	end
	-- every text a daily slot can show fits the stored text (80) and has no placeholder left
	local allGuns: { [string]: boolean } = {}
	for _, id in ItemCatalog.Arsenal do
		local item = ItemCatalog.Items[id]
		if item ~= nil and item.Kind == "Weapon" then
			allGuns[id] = true
		end
	end
	local everything: Context = { Owned = allGuns, Modes = { TeamDeathmatch = true, CaptureTheFlag = true }, JumpPads = true }
	for _, entry in MissionsDraw.candidates(everything, cfg) do
		local slot = MissionsDraw.makeSlot(entry.Id, entry.Variant, cfg)
		if slot == nil then
			problem(entry.Id .. ": no " .. tostring(cfg.Tier) .. " target")
		elseif #slot.Text > 80 or string.find(slot.Text, "{", 1, true) then
			problem(entry.Id .. ": bad text " .. slot.Text)
		end
	end
	-- a brand-new player (starter items only, no rotation modes, no pads) always gets a full day of distinct templates
	local starter: { [string]: boolean } = {}
	for _, id in ItemCatalog.StarterItems do
		starter[id] = true
	end
	local slots = MissionsDraw.draw(1, 0, { Owned = starter, Modes = {}, JumpPads = false }, cfg)
	if #slots ~= cfg.SlotsPerDay then
		problem("a new player with no rotation modes gets " .. #slots .. " daily challenges")
	end
	local seen: { [string]: boolean } = {}
	for _, slot in slots do
		if seen[slot.Template] then
			problem("a new player's day repeats " .. slot.Template)
		end
		seen[slot.Template] = true
	end
	return problems
end

return table.freeze(MissionsDraw)
