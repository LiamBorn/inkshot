--!strict
--[[
	Roles — what each admin may run (audit 2026-11-13, decision 5; server_meta#13). Pure: plain tables, no services,
	nothing yields. Being an admin at all is still only AdminConfig.Admins (AdminService.Admins); a role narrows what an
	admin may run.

	Roles.new(config, now?) -> RoleSet
		config  AdminConfig's role fields (AdminService passes AdminConfig itself):
		          Members       { [UserId] = role }; an admin missing from it has DefaultRole
		          Roles         { [role] = { All = true } or { Can = { capability, ... } } }
		          Capabilities  { [command] = capability }; a command not listed needs the capability named after its Group
		          EconomyDaily  { [kind] = the most a day }; a kind without a number allows none
		        nil: every admin is an Owner (spec runtimes built with their own Admins and no Roles). A role name that
		        isn't in Roles (a typo, no DefaultRole) can run nothing.
		now     () -> seconds (AdminService passes effects.Now: os.time); the daily totals reset at UTC midnight
	RoleSet:
		:RoleOf(player) -> string
		:IsOwner(player) -> boolean            a role with All: every command exactly as before (no confirm added, no
		                                       daily total, the one cached catalog)
		:Can(player, def) -> boolean           the role has the command's capability
		:NeedsConfirm(player, def) -> boolean  an Economy command, for a role that isn't Owner
		:Take(player, def, args) -> (refusal?, Taken?)   an Economy command, for a role that isn't Owner: today's totals plus
		                                       this run's cost (Roles.cost) must stay within EconomyDaily, else the refusal
		                                       text; the cost is taken at once (the Dispatcher calls it right before Run)
		:Refund(taken)                         gives a Taken back (the command failed); one from an earlier day is dropped
		:Spent(player) -> Cost                 today's totals (a copy)
		:CatalogFor(player, catalog) -> catalog   an Owner: the same table; another role: a copy with only the commands
		                                       it can run, Confirm = true on its Economy ones
	Roles.capabilityOf(def, config?) -> string   Capabilities[def.Name], else def.Group
	Roles.cost(def, args) -> Cost?   what one run hands out by kind (Coins, Xp, Crates, Items, Levels, Quests); args = the
	                                 parsed ACTIVE args (ctx.Args); bots are never counted; nil = nothing counted
	Roles.day(seconds) -> number     the UTC day
	The daily totals are kept in THIS server's memory, per admin UserId: each server counts its own and a restart clears
	them (no profile field). A command that fails gives its cost back; one that partly worked (2 of 3 players) keeps it.
]]

local Admins = require(script.Parent.Admins)
local Guards = require(script.Parent.Guards)

export type Cost = { [string]: number }
export type Taken = { UserId: number, Day: number, Cost: Cost }

export type RoleSet = {
	RoleOf: (self: RoleSet, player: any) -> string,
	IsOwner: (self: RoleSet, player: any) -> boolean,
	Can: (self: RoleSet, player: any, def: any) -> boolean,
	NeedsConfirm: (self: RoleSet, player: any, def: any) -> boolean,
	Take: (self: RoleSet, player: any, def: any, args: { any }?) -> (string?, Taken?),
	Refund: (self: RoleSet, taken: Taken?) -> (),
	Spent: (self: RoleSet, player: any) -> Cost,
	CatalogFor: (self: RoleSet, player: any, catalog: any) -> any,
}

type Spec = { All: boolean, Can: { [string]: boolean } }
type Ledger = { Day: number, Totals: Cost }

local Roles = {}

Roles.Owner = "Owner" -- every admin's role when there is no role config
Roles.Economy = "Economy" -- the capability a role that isn't Owner confirms and counts (EconomyDaily)
Roles.Kinds = table.freeze({ "Coins", "Xp", "Crates", "Items", "Levels", "Quests" }) -- what Roles.cost counts

local NO_ROLE = "None" -- no DefaultRole: such an admin can run nothing
local SECONDS_PER_DAY = 86400
local LABELS: { [string]: string } = {
	Coins = "coins",
	Xp = "XP",
	Crates = "crates",
	Items = "items",
	Levels = "level changes",
	Quests = "quest changes",
}

-- The players among a parsed Player / Players arg (bots are never paid).
local function playerCount(value: any): number
	local count = 0
	for _, target in Guards.targetsOf(value) do
		if target.Kind == "Player" then
			count += 1
		end
	end
	return count
end

local function amountOf(value: any): number
	if type(value) == "number" and value == value and value > 0 and value < math.huge then
		return math.floor(value)
	end
	return 0
end

-- How many kinds a Choice arg gives: "all" is every other choice of that arg (crate, item).
local function kindsOf(def: any, index: number, choice: any): number
	if choice ~= "all" then
		return 1
	end
	local argDef = if type(def.Args) == "table" then def.Args[index] else nil
	local options = if type(argDef) == "table" then argDef.Options else nil
	local choices = if type(options) == "table" then options.Choices else nil
	return if type(choices) == "table" then math.max(#choices - 1, 1) else 1
end

-- What one run of each economy command hands out (args = its parsed active args, in order). An Economy command missing
-- here (opencrate opens the caller's own crates; craterig is Studio only) counts nothing but still asks to confirm.
local COSTS: { [string]: (def: any, args: { any }) -> Cost? } = {
	give = function(_def: any, args: { any }): Cost?
		local item = args[2]
		local players = playerCount(args[1])
		if type(item) ~= "table" then
			return nil
		elseif item.Kind == "Coins" then
			return { Coins = amountOf(args[3]) * players }
		elseif item.Kind == "Xp" then
			return { Xp = amountOf(args[3]) * players }
		end
		return { Items = players }
	end,
	setlevel = function(_def: any, args: { any }): Cost?
		return { Levels = playerCount(args[1]) }
	end,
	crate = function(def: any, args: { any }): Cost?
		return { Crates = amountOf(args[3]) * playerCount(args[1]) * kindsOf(def, 2, args[2]) }
	end,
	item = function(def: any, args: { any }): Cost?
		return { Items = amountOf(args[3]) * playerCount(args[1]) * kindsOf(def, 2, args[2]) }
	end,
	title = function(_def: any, args: { any }): Cost?
		if args[1] == "none" then
			return nil
		end
		return { Items = playerCount(args[2]) }
	end,
	quest = function(_def: any, _args: { any }): Cost?
		return { Quests = 1 }
	end,
	questweek = function(_def: any, _args: { any }): Cost?
		return { Quests = 1 }
	end,
	missions = function(_def: any, args: { any }): Cost?
		if args[2] == "xp" then
			return { Quests = 1, Xp = amountOf(args[3]) } -- season-track XP counts as XP
		end
		return { Quests = 1 }
	end,
}

function Roles.day(seconds: number): number
	return math.floor(seconds / SECONDS_PER_DAY)
end

function Roles.capabilityOf(def: any, config: any): string
	if type(def) ~= "table" then
		return Roles.Owner
	end
	local capabilities = if type(config) == "table" then config.Capabilities else nil
	local listed = if type(capabilities) == "table" and type(def.Name) == "string" then capabilities[def.Name] else nil
	if type(listed) == "string" then
		return listed
	end
	return if type(def.Group) == "string" then def.Group else Roles.Owner
end

function Roles.cost(def: any, args: { any }?): Cost?
	local rule = if type(def) == "table" and type(def.Name) == "string" then COSTS[def.Name] else nil
	if rule == nil then
		return nil
	end
	local counted = rule(def, args or {})
	if counted == nil then
		return nil
	end
	local out: Cost = {}
	local some = false
	for kind, amount in counted do
		if amount > 0 then
			out[kind] = amount
			some = true
		end
	end
	return if some then out else nil
end

function Roles.new(config: any, now: (() -> number)?): RoleSet
	local open = config == nil -- no role config: every admin is an Owner, as before roles existed
	local members: { [number]: string } = {}
	local specs: { [string]: Spec } = {}
	local daily: { [string]: number } = {}
	local defaultRole = NO_ROLE
	if type(config) == "table" then
		if type(config.Members) == "table" then
			for userId, role in config.Members do
				if type(userId) == "number" and type(role) == "string" then
					members[userId] = role
				end
			end
		end
		if type(config.Roles) == "table" then
			for name, spec in config.Roles do
				if type(name) == "string" and type(spec) == "table" then
					local can: { [string]: boolean } = {}
					if type(spec.Can) == "table" then
						for _, capability in spec.Can do
							if type(capability) == "string" then
								can[capability] = true
							end
						end
					end
					specs[name] = { All = spec.All == true, Can = can }
				end
			end
		end
		if type(config.EconomyDaily) == "table" then
			for kind, most in config.EconomyDaily do
				if type(kind) == "string" and type(most) == "number" and most >= 0 then
					daily[kind] = most
				end
			end
		end
		if type(config.DefaultRole) == "string" then
			defaultRole = config.DefaultRole
		end
	end
	local spent: { [number]: Ledger } = {}

	local function clock(): number
		if now ~= nil then
			local ok, value = pcall(now)
			if ok and type(value) == "number" and value == value then
				return value
			end
		end
		return os.time()
	end

	local function roleOf(player: any): string
		if open then
			return Roles.Owner
		end
		local userId = Admins.userIdOf(player)
		local role = if userId ~= nil then members[userId] else nil
		return role or defaultRole
	end

	local function isOwner(player: any): boolean
		if open then
			return true
		end
		local spec = specs[roleOf(player)]
		return spec ~= nil and spec.All
	end

	local function can(player: any, def: any): boolean
		if open then
			return true
		end
		local spec = specs[roleOf(player)]
		if spec == nil then
			return false
		end
		return spec.All or spec.Can[Roles.capabilityOf(def, config)] == true
	end

	-- An Economy command for a role that isn't Owner: it asks to confirm and counts toward the daily totals.
	local function capped(player: any, def: any): boolean
		return not isOwner(player) and Roles.capabilityOf(def, config) == Roles.Economy
	end

	local function totalsOf(userId: number, day: number): Cost
		local ledger = spent[userId]
		if ledger ~= nil and ledger.Day == day then
			return ledger.Totals
		end
		local fresh: Cost = {}
		spent[userId] = { Day = day, Totals = fresh }
		return fresh
	end

	local set = {} :: RoleSet

	function set.RoleOf(_self: RoleSet, player: any): string
		return roleOf(player)
	end

	function set.IsOwner(_self: RoleSet, player: any): boolean
		return isOwner(player)
	end

	function set.Can(_self: RoleSet, player: any, def: any): boolean
		return can(player, def)
	end

	function set.NeedsConfirm(_self: RoleSet, player: any, def: any): boolean
		return capped(player, def)
	end

	function set.Take(_self: RoleSet, player: any, def: any, args: { any }?): (string?, Taken?)
		if not capped(player, def) then
			return nil, nil
		end
		local cost = Roles.cost(def, args)
		if cost == nil then
			return nil, nil
		end
		local userId = Admins.userIdOf(player)
		if userId == nil then
			return "Couldn't count that toward your daily limit", nil
		end
		local day = Roles.day(clock())
		local totals = totalsOf(userId, day)
		for kind, amount in cost do
			local most = daily[kind] or 0
			local used = totals[kind] or 0
			if used + amount > most then
				local left = math.floor(math.max(most - used, 0))
				return string.format("Over your role's daily limit: %d %s left today (of %d)", left, LABELS[kind] or kind, math.floor(most)), nil
			end
		end
		for kind, amount in cost do
			totals[kind] = (totals[kind] or 0) + amount
		end
		return nil, { UserId = userId, Day = day, Cost = cost }
	end

	function set.Refund(_self: RoleSet, taken: Taken?)
		if taken == nil then
			return
		end
		local ledger = spent[taken.UserId]
		if ledger == nil or ledger.Day ~= taken.Day then
			return -- a new UTC day began: its totals start from zero anyway
		end
		for kind, amount in taken.Cost do
			ledger.Totals[kind] = math.max((ledger.Totals[kind] or 0) - amount, 0)
		end
	end

	function set.Spent(_self: RoleSet, player: any): Cost
		local userId = Admins.userIdOf(player)
		if userId == nil then
			return {}
		end
		return table.clone(totalsOf(userId, Roles.day(clock())))
	end

	function set.CatalogFor(_self: RoleSet, player: any, catalog: any): any
		if isOwner(player) then
			return catalog
		end
		local source: { any } = if type(catalog) == "table" and type(catalog.Commands) == "table" then catalog.Commands else {}
		local commands: { any } = {}
		for _, entry in source do
			if type(entry) == "table" and can(player, entry) then
				local copy = table.clone(entry)
				if capped(player, entry) then
					copy.Confirm = true
				end
				table.insert(commands, copy)
			end
		end
		return { Version = if type(catalog) == "table" then catalog.Version else nil, Commands = commands }
	end

	return table.freeze(set)
end

return table.freeze(Roles)
