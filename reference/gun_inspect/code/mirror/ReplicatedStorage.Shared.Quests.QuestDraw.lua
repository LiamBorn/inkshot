--!strict
--[[
	QuestDraw — a player's weekly quests (reference/quests/PLAN.md §4.3). Pure: the server passes what it knows.

		QuestDraw.draw(userId, week, context, config?) -> { Slot }    one slot per QuestConfig.Tiers entry
		QuestDraw.replace(slots, index, userId, week, context, config?) -> Slot?   a fresh quest of that slot's tier
		QuestDraw.possible(slot, context) -> boolean     its requirements still hold (mode / pads / owned gun)
		QuestDraw.render(templateId, tier, variant?) -> (string, number)?   the text and the target
		QuestDraw.weapons(context) -> { string }       the guns "$weapon" may pick (owned, in shop order)
		QuestDraw.validateCatalog(config?) -> { string }   problems (empty = fine); a spec runs it
		QuestDraw.seed(userId, week, salt) -> number

	The rules, in order:
	  1. slot i is tier QuestConfig.Tiers[i] (Easy, Medium, Hard);
	  2. a template is eligible for a tier when it is enabled, has a target for it and its Requires hold
	     (Mode in context.Modes, JumpPads = context.JumpPads, Owns in context.Owned); "$weapon" templates expand
	     to one variant per gun the player owns (QuestDraw.weapons), sharing the template's Weight;
	  3. no two slots share a Category;
	  4. last week's templates (context.LastWeek) are avoided while others are eligible (QuestConfig.AvoidLastWeek);
	  5. a weighted pick with Random.new(seed(userId, week, Salt)): the same player and week always get the same
	     draw, whatever order things happen in.
	A slot stores its text, target and reward, so catalog edits never change a quest someone is working on.

	Context = {
		Owned: { [string]: boolean },   -- item ids the player owns
		Modes: { [string]: boolean },   -- modes in the rotation (RotationConfig.Maps[].Modes)
		JumpPads: boolean?,             -- a map with jump pads is in the rotation
		LastWeek: { string }?,          -- template ids drawn last week
	}
	Owner: weekly quests build (lead), 2026-10-10.
]]

local ItemCatalog = require(script.Parent.Parent.Config.ItemCatalog)
local QuestCatalog = require(script.Parent.Parent.Config.QuestCatalog)
local QuestConfig = require(script.Parent.Parent.Config.QuestConfig)

export type Reward = { Kind: string, Amount: number }

export type Slot = {
	Template: string,
	Tier: string,
	Variant: { Weapon: string? },
	Text: string,
	Target: number,
	Progress: number,
	Reward: Reward,
	DoneAt: number, -- unix time it completed, 0 = not yet
	Paid: boolean, -- the reward is in the profile
}

export type Context = {
	Owned: { [string]: boolean },
	Modes: { [string]: boolean },
	JumpPads: boolean?,
	LastWeek: { string }?,
}

type Candidate = { Id: string, Template: QuestCatalog.Template, Variant: { Weapon: string? }, Weight: number }

local QuestDraw = {}

-- Thousands commas: 15000 -> "15,000".
local function commas(n: number): string
	local text = tostring(math.floor(n))
	local sign, digits = string.match(text, "^(%-?)(%d+)$")
	if digits == nil then
		return text
	end
	local out = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
	if string.sub(out, 1, 1) == "," then
		out = string.sub(out, 2)
	end
	return (sign or "") .. out
end
QuestDraw.commas = commas

function QuestDraw.seed(userId: number, week: number, salt: number): number
	local u = math.floor(math.abs(userId)) % 2147483647
	local w = math.floor(math.abs(week)) % 1000003
	local s = math.floor(math.abs(salt)) % 1000003
	return (u * 1000003 + w * 7919 + s * 104729) % 2147483647
end

-- The guns "$weapon" may pick: owned arsenal weapons (not subs), in shop order.
function QuestDraw.weapons(context: Context): { string }
	local list: { string } = {}
	for _, id in ItemCatalog.Arsenal do
		local item = ItemCatalog.Items[id]
		if item ~= nil and item.Kind == "Weapon" and not item.Hidden and context.Owned[id] == true then
			table.insert(list, id)
		end
	end
	return list
end

local function displayName(itemId: string): string
	local item = ItemCatalog.Items[itemId]
	return if item ~= nil then item.DisplayName else itemId
end

function QuestDraw.render(templateId: string, tier: string, variant: { Weapon: string? }?): (string?, number?)
	local template = QuestCatalog.Templates[templateId]
	if template == nil then
		return nil, nil
	end
	local target = template.Targets[tier]
	if target == nil then
		return nil, nil
	end
	local source = if target == 1 and template.TextOne ~= nil then template.TextOne else template.Text
	local text = string.gsub(source, "{n}", commas(target))
	local weapon = if variant ~= nil then variant.Weapon else nil
	if weapon ~= nil then
		text = string.gsub(text, "{weapon}", displayName(weapon))
	end
	return text, target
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

local function usesWeaponVariant(template: QuestCatalog.Template): boolean
	return template.Filter ~= nil and template.Filter.Weapon == "$weapon"
end

-- Every eligible (template, variant) for a tier, in a fixed order.
local function candidates(tier: string, context: Context, used: { [string]: boolean }, avoid: { [string]: boolean }): { Candidate }
	local list: { Candidate } = {}
	for _, id in QuestCatalog.Ids do
		local template = QuestCatalog.Templates[id]
		if template.Enabled ~= false and template.Targets[tier] ~= nil and not used[template.Category] and not avoid[id] then
			if requiresHold(template, context) then
				if usesWeaponVariant(template) then
					local guns = QuestDraw.weapons(context)
					for _, gun in guns do
						table.insert(list, { Id = id, Template = template, Variant = { Weapon = gun }, Weight = template.Weight / #guns })
					end
				else
					table.insert(list, { Id = id, Template = template, Variant = {}, Weight = template.Weight })
				end
			end
		end
	end
	return list
end

local function pick(list: { Candidate }, rng: Random): Candidate?
	local total = 0
	for _, entry in list do
		total += math.max(0, entry.Weight)
	end
	if total <= 0 then
		return list[1]
	end
	local roll = rng:NextNumber() * total
	for _, entry in list do
		roll -= math.max(0, entry.Weight)
		if roll < 0 then
			return entry
		end
	end
	return list[#list]
end

local function makeSlot(entry: Candidate, tier: string, config: any): Slot
	local text, target = QuestDraw.render(entry.Id, tier, entry.Variant)
	local reward: Reward = entry.Template.Reward or config.Rewards[tier]
	return {
		Template = entry.Id,
		Tier = tier,
		Variant = table.clone(entry.Variant),
		Text = text :: string,
		Target = target :: number,
		Progress = 0,
		Reward = { Kind = reward.Kind, Amount = reward.Amount },
		DoneAt = 0,
		Paid = false,
	}
end

-- One slot for `tier`, avoiding `used` categories (and last week's templates while possible).
local function drawOne(tier: string, context: Context, used: { [string]: boolean }, rng: Random, config: any): Slot?
	local avoid: { [string]: boolean } = {}
	if config.AvoidLastWeek and context.LastWeek ~= nil then
		for _, id in context.LastWeek do
			avoid[id] = true
		end
	end
	local list = candidates(tier, context, used, avoid)
	if #list == 0 then
		list = candidates(tier, context, used, {})
	end
	if #list == 0 then
		list = candidates(tier, context, {}, {})
	end
	local entry = pick(list, rng)
	return if entry ~= nil then makeSlot(entry, tier, config) else nil
end

function QuestDraw.draw(userId: number, week: number, context: Context, config: any?): { Slot }
	local cfg: any = config or QuestConfig
	local rng = Random.new(QuestDraw.seed(userId, week, cfg.Salt))
	local used: { [string]: boolean } = {}
	local slots: { Slot } = {}
	for i = 1, cfg.SlotsPerWeek do
		local tier = cfg.Tiers[i] or cfg.Tiers[#cfg.Tiers]
		local slot = drawOne(tier, context, used, rng, cfg)
		if slot == nil then
			break
		end
		used[QuestCatalog.Templates[slot.Template].Category] = true
		table.insert(slots, slot)
	end
	return slots
end

function QuestDraw.possible(slot: Slot, context: Context): boolean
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

function QuestDraw.replace(slots: { Slot }, index: number, userId: number, week: number, context: Context, config: any?): Slot?
	local cfg: any = config or QuestConfig
	local current = slots[index]
	if current == nil then
		return nil
	end
	local used: { [string]: boolean } = {}
	for i, other in slots do
		local template = QuestCatalog.Templates[other.Template]
		if i ~= index and template ~= nil then
			used[template.Category] = true
		end
	end
	-- a different stream than the weekly draw, so the replacement isn't the same pick again
	local rng = Random.new(QuestDraw.seed(userId, week, cfg.Salt + 7 * index + 1))
	local lastWeek = table.clone(context.LastWeek or {})
	table.insert(lastWeek, current.Template)
	local ctx: Context = { Owned = context.Owned, Modes = context.Modes, JumpPads = context.JumpPads, LastWeek = lastWeek }
	return drawOne(current.Tier, ctx, used, rng, cfg)
end

function QuestDraw.validateCatalog(config: any?): { string }
	local cfg: any = config or QuestConfig
	local problems: { string } = {}
	local function problem(text: string)
		table.insert(problems, text)
	end
	local allGuns: { [string]: boolean } = {}
	for _, id in ItemCatalog.Arsenal do
		allGuns[id] = true
	end
	for _, id in QuestCatalog.Ids do
		local template = QuestCatalog.Templates[id]
		if QuestCatalog.Sources[template.Source] == nil then
			problem(id .. ": unknown Source " .. tostring(template.Source))
		end
		if type(template.Category) ~= "string" or template.Category == "" then
			problem(id .. ": no Category")
		end
		if type(template.Weight) ~= "number" or template.Weight <= 0 then
			problem(id .. ": Weight must be > 0")
		end
		local any = false
		for tier, target in template.Targets do
			any = true
			if cfg.Rewards[tier] == nil and template.Reward == nil then
				problem(id .. ": no reward for tier " .. tier)
			end
			if type(target) ~= "number" or target < 1 or target ~= math.floor(target) then
				problem(id .. ": target for " .. tier .. " must be a whole number >= 1")
			end
			if target == 1 and template.TextOne == nil and string.find(template.Text, "{n}", 1, true) then
				problem(id .. " " .. tier .. ": a target of 1 needs a TextOne (\"Win 1 rounds\")")
			end
			-- the longest text this template can make
			local variants: { { Weapon: string? } } = { {} }
			if usesWeaponVariant(template) then
				variants = {}
				for gun in allGuns do
					if ItemCatalog.Items[gun].Kind == "Weapon" then
						table.insert(variants, { Weapon = gun })
					end
				end
			end
			for _, variant in variants do
				local text = QuestDraw.render(id, tier, variant)
				if text == nil or #text > cfg.MaxTextLength then
					problem(string.format("%s %s: text too long (%d > %d): %s", id, tier, if text then #text else -1, cfg.MaxTextLength, tostring(text)))
				elseif string.find(text, "{", 1, true) then
					problem(id .. ": unfilled placeholder in " .. text)
				end
			end
		end
		if not any then
			problem(id .. ": no Targets")
		end
		local reward = template.Reward
		if reward ~= nil and (cfg.RewardKinds[reward.Kind] ~= true or reward.Amount <= 0) then
			problem(id .. ": bad Reward")
		end
	end
	for tier, reward in cfg.Rewards do
		if cfg.RewardKinds[reward.Kind] ~= true or type(reward.Amount) ~= "number" or reward.Amount <= 0 then
			problem("QuestConfig.Rewards." .. tier .. " is not payable")
		end
	end
	-- a brand-new player (starter items only, the narrowest rotation) always gets a full draw
	local starter: { [string]: boolean } = {}
	for _, id in ItemCatalog.StarterItems do
		starter[id] = true
	end
	local slots = QuestDraw.draw(1, 0, { Owned = starter, Modes = {}, JumpPads = false }, cfg)
	if #slots ~= cfg.SlotsPerWeek then
		problem("a new player with no rotation modes gets " .. #slots .. " quests")
	end
	return problems
end

return table.freeze(QuestDraw)
