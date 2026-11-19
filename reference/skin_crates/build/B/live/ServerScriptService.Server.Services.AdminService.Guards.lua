--!strict
--[[
	Guards — built-in per-command checks, re-run on the server for every request (CONTRACT §4.6,
	PLAN §7b; Cmdr's BuiltInGuards). A command lists them in its `Guards` field:

		Guards = { Guards.MaxTargets(1, 50), Guards.NotAdmin(1) },

	Each constructor returns fn(ctx) -> (string?, number?): a string refuses the command with that
	text, and the number (when given) is the 1-based active-arg index at fault, which the dispatcher
	sends as AdminResult Data.Arg so the panel reopens that prompt (admin panel 2026-10-08, client
	request). `i` is the position of the argument in ctx.Args (the parsed values of the active args). A Target is
	{ Kind = "Player", Player, UserId, Name } or { Kind = "Bot", CombatantId, Name }; an argument may
	hold one Target or a list of them. Guards run after the BeforeRun hooks, in order, and must not
	yield (they only read ctx).

		MaxTargets(i, n)     at most n targets (and at least one)
		MaxTextLength(i, n)  text of at most n characters
		NonEmptyText(i)      text that is not blank
		NotSelf(i)           no target is the caller
		HasBody(i?)          every target (the caller when i is nil) is deployed in the round
		NotAdmin(i)          no target is on the admin list
	Owner: server helper, admin panel 2026-10-08.
]]

export type Guard = (ctx: any) -> (string?, number?)

local Guards = {}

-- One Target or a list of Targets, as a list (empty for anything else).
function Guards.targetsOf(value: any): { any }
	if type(value) ~= "table" then
		return {}
	end
	if value.Kind == "Player" or value.Kind == "Bot" then
		return { value }
	end
	local out = {}
	for _, item in value do
		if type(item) == "table" and (item.Kind == "Player" or item.Kind == "Bot") then
			table.insert(out, item)
		end
	end
	return out
end

local function nameOf(target: any): string
	return if type(target.Name) == "string" then target.Name else "someone"
end

local function isCaller(ctx: any, target: any): boolean
	return target.Kind == "Player" and target.Player ~= nil and target.Player == ctx.Caller
end

-- Whether a target (or a Player) is in the round. Bots only exist in rounds.
function Guards.hasBody(ctx: any, target: any): boolean
	if type(target) ~= "table" then
		return false
	end
	if target.Kind == "Bot" then
		return type(target.CombatantId) == "number"
	end
	local player = if target.Kind == "Player" then target.Player else target
	local env = ctx.Env
	local isDeployed = if type(env) == "table" then env.IsDeployed else nil
	if type(isDeployed) ~= "function" or player == nil then
		return false
	end
	local ok, deployed = pcall(isDeployed, player)
	return ok and deployed == true
end

-- Whether a Player target is on the admin list (by its UserId, or its Player's UserId).
function Guards.isAdminTarget(admins: any, target: any): boolean
	if admins == nil or type(target) ~= "table" or target.Kind ~= "Player" then
		return false
	end
	if admins:Is(target.UserId) then
		return true
	end
	return target.Player ~= nil and admins:IsPlayer(target.Player)
end

local function textOf(value: any): string?
	return if type(value) == "string" then value else nil
end

local function lengthOf(text: string): number
	return utf8.len(text) or #text
end

function Guards.MaxTargets(i: number, n: number): Guard
	return function(ctx: any): (string?, number?)
		local targets = Guards.targetsOf(ctx.Args[i])
		if #targets == 0 then
			return "Pick at least one target", i
		end
		if #targets > n then
			return string.format("Too many targets (%d, at most %d)", #targets, n), i
		end
		return nil
	end
end

function Guards.MaxTextLength(i: number, n: number): Guard
	return function(ctx: any): (string?, number?)
		local text = textOf(ctx.Args[i])
		if text ~= nil and lengthOf(text) > n then
			return string.format("That text is too long (at most %d characters)", n), i
		end
		return nil
	end
end

function Guards.NonEmptyText(i: number): Guard
	return function(ctx: any): (string?, number?)
		local text = textOf(ctx.Args[i])
		if text == nil or string.match(text, "^%s*$") ~= nil then
			return "The text can't be empty", i
		end
		return nil
	end
end

function Guards.NotSelf(i: number): Guard
	return function(ctx: any): (string?, number?)
		for _, target in Guards.targetsOf(ctx.Args[i]) do
			if isCaller(ctx, target) then
				return "You can't target yourself", i
			end
		end
		return nil
	end
end

function Guards.HasBody(i: number?): Guard
	return function(ctx: any): (string?, number?)
		if i == nil then
			if not Guards.hasBody(ctx, ctx.Caller) then
				return "You need to be in the round" -- the caller, not an arg: no index
			end
			return nil
		end
		for _, target in Guards.targetsOf(ctx.Args[i]) do
			if not Guards.hasBody(ctx, target) then
				local reason = if isCaller(ctx, target)
					then "You need to be in the round"
					else string.format("%s isn't in the round", nameOf(target))
				return reason, i
			end
		end
		return nil
	end
end

function Guards.NotAdmin(i: number): Guard
	return function(ctx: any): (string?, number?)
		local admins = ctx.Admins
		for _, target in Guards.targetsOf(ctx.Args[i]) do
			if Guards.isAdminTarget(admins, target) then
				return string.format("%s is an admin", nameOf(target)), i
			end
		end
		return nil
	end
end

return table.freeze(Guards)
