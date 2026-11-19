--!strict
--[[
	Context — the `ctx` table passed to hooks, guards and Run (CONTRACT §4.5, PLAN §5.3).

	Context.new(fields) -> ctx, with:
		Caller: Player            the remote's player (never taken from an argument)
		CallerId: number?         the caller's CombatantId (nil when they have none)
		Command                   the (frozen) definition
		Args: { any }             the parsed values of the active args, in order
		Raw: { any }              the wire args as received (after the confirm flag is taken off)
		IsStudio: boolean, DryRun: boolean (StudioDryRun commands in Studio: report, don't act)
		Ok(fmt, ...) / Fail(fmt, ...) / Lines(text, { lines }) -> Result
		Describe(targets) -> "you" | "<name>" | "everyone" | "3 players" | "2 bots"
		Services                  lazy table of the game's service modules (specs swap it)
		Actions                   AdminService.Actions (CONTRACT §6) or nil while it doesn't exist
		Admins, Audit, Log(fmt, ...) (Info level)
		-- additive (admin panel 2026-10-08, server helper):
		Effects                   the current AdminService effects (Kick, Ban, FilterBroadcast, FireAll, ...)
		Env                       the server ArgTypes env (CONTRACT §5)
		Limits                    AdminConfig.Limits
		Catalog() -> CatalogData  what the panel shows (help)
		CombatantOf(target) -> number?   a Target's (or Player's) CombatantId
		Result                    set before the AfterRun hooks run

	Result = { Ok: boolean, Text: string, Lines: { string }?, Arg: number? }. Arg (refusals only) is the
	1-based active-arg index at fault; AdminService sends it as AdminResult Data.Arg. Context.normalize
	turns whatever Run returned into one (nil -> Ok "Done", a string -> Ok text).
	Owner: server helper, admin panel 2026-10-08.
]]

export type Result = { Ok: boolean, Text: string, Lines: { string }?, Arg: number? }

local Context = {}

local MAX_TEXT = 200 -- bytes in a result's Text
local MAX_LINE = 120 -- bytes per result line
local DEFAULT_LINES = 8

local function clip(text: string, limit: number): string
	if #text <= limit then
		return text
	end
	-- cut on a UTF-8 boundary
	local cut = limit - 3
	while cut > 0 do
		local byte = string.byte(text, cut + 1)
		if byte == nil or byte < 0x80 or byte >= 0xC0 then
			break
		end
		cut -= 1
	end
	return string.sub(text, 1, cut) .. "..."
end

-- string.format that never throws (a bad format shows the raw text).
function Context.format(fmt: any, ...: any): string
	local text = if type(fmt) == "string" then fmt else tostring(fmt)
	if select("#", ...) == 0 then
		return text
	end
	local ok, formatted = pcall(string.format, text, ...)
	if ok then
		return formatted
	end
	local parts = { text }
	for index = 1, select("#", ...) do
		table.insert(parts, tostring((select(index, ...))))
	end
	return table.concat(parts, " ")
end

function Context.result(ok: boolean, text: string, lines: { string }?, maxLines: number?): Result
	local result: Result = { Ok = ok, Text = clip(text, MAX_TEXT) }
	if lines ~= nil then
		local limit = maxLines or DEFAULT_LINES
		local out: { string } = {}
		for index, line in lines do
			if index > limit then
				break
			end
			if index == limit and #lines > limit then
				table.insert(out, string.format("... %d more", #lines - limit + 1))
				break
			end
			table.insert(out, clip(tostring(line), MAX_LINE))
		end
		result.Lines = out
	end
	return result
end

-- Whatever Run returned, as a Result.
function Context.normalize(value: any, maxLines: number?): Result
	if type(value) == "table" and type(value.Ok) == "boolean" then
		local text = if type(value.Text) == "string" then value.Text else (if value.Ok then "Done" else "Refused")
		local lines = if type(value.Lines) == "table" then value.Lines else nil
		return Context.result(value.Ok, text, lines, maxLines)
	elseif type(value) == "string" then
		return Context.result(true, value, nil)
	end
	return Context.result(true, "Done", nil)
end

local function targetsOf(value: any): { any }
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

function Context.describe(targets: any, caller: any, players: { any }?): string
	local list = targetsOf(targets)
	if #list == 0 then
		return "nobody"
	end
	if #list == 1 then
		local target = list[1]
		if target.Kind == "Player" and caller ~= nil and target.Player == caller then
			return "you"
		end
		return if type(target.Name) == "string" then target.Name else "someone"
	end
	local bots = 0
	local present: { [any]: boolean } = {}
	for _, target in list do
		if target.Kind == "Bot" then
			bots += 1
		elseif target.Player ~= nil then
			present[target.Player] = true
		end
	end
	if players ~= nil and #players > 1 then
		local everyone = true
		for _, player in players do
			if not present[player] then
				everyone = false
				break
			end
		end
		if everyone then
			return "everyone"
		end
	end
	if bots == #list then
		return string.format("%d bots", bots)
	end
	return string.format("%d players", #list)
end

-- A Target's (or a Player's) CombatantId: Actions.CombatantOf when it exists, then CharacterService,
-- then the player's CombatantId attribute.
function Context.combatantOf(target: any, services: any, actions: any): number?
	if type(target) ~= "table" and typeof(target) ~= "Instance" then
		return nil
	end
	local asTarget: any = target
	if typeof(target) == "Instance" or (type(target) == "table" and target.Kind == nil) then
		asTarget = { Kind = "Player", Player = target }
	end
	if asTarget.Kind == "Bot" then
		return if type(asTarget.CombatantId) == "number" then asTarget.CombatantId else nil
	end
	local player = asTarget.Player
	if player == nil then
		return nil
	end
	if actions ~= nil and type(actions.CombatantOf) == "function" then
		local ok, id = pcall(actions.CombatantOf, asTarget)
		if ok and type(id) == "number" then
			return id
		end
	end
	if services ~= nil then
		local ok, id = pcall(function(): any
			local combatant = services.CharacterService:GetCombatantByPlayer(player)
			return if combatant then combatant.Id else nil
		end)
		if ok and type(id) == "number" then
			return id
		end
	end
	local ok, id = pcall(function(): any
		return player:GetAttribute("CombatantId")
	end)
	return if ok and type(id) == "number" then id else nil
end

export type Fields = {
	Caller: any,
	Command: any,
	Args: { any },
	Raw: { any },
	IsStudio: boolean,
	DryRun: boolean,
	Services: any,
	Actions: any,
	Admins: any,
	Audit: any,
	Effects: any,
	Env: any,
	Limits: any,
	Catalog: () -> any,
	Logger: any,
}

function Context.new(fields: Fields): any
	local maxLines = if type(fields.Limits) == "table" and type(fields.Limits.ResultLines) == "number"
		then fields.Limits.ResultLines
		else DEFAULT_LINES
	local commandName = if type(fields.Command) == "table" then tostring(fields.Command.Name) else "?"
	local callerName = "?"
	pcall(function()
		callerName = tostring(fields.Caller.Name)
	end)

	local ctx: any = {
		Caller = fields.Caller,
		Command = fields.Command,
		Args = fields.Args,
		Raw = fields.Raw,
		IsStudio = fields.IsStudio,
		DryRun = fields.DryRun,
		Services = fields.Services,
		Actions = fields.Actions,
		Admins = fields.Admins,
		Audit = fields.Audit,
		Effects = fields.Effects,
		Env = fields.Env,
		Limits = fields.Limits,
		Catalog = fields.Catalog,
	}

	function ctx.Ok(fmt: string, ...: any): Result
		return Context.result(true, Context.format(fmt, ...), nil)
	end

	function ctx.Fail(fmt: string, ...: any): Result
		return Context.result(false, Context.format(fmt, ...), nil)
	end

	function ctx.Lines(text: string, lines: { string }, ok: boolean?): Result
		return Context.result(ok ~= false, Context.format(text), lines, maxLines)
	end

	function ctx.Describe(targets: any): string
		local players = if type(fields.Env) == "table" then fields.Env.Players else nil
		return Context.describe(targets, fields.Caller, players)
	end

	function ctx.CombatantOf(target: any): number?
		return Context.combatantOf(target, fields.Services, fields.Actions)
	end

	function ctx.Log(fmt: string, ...: any)
		local logger = fields.Logger
		if logger ~= nil then
			logger:Info("%s %s: %s", callerName, commandName, Context.format(fmt, ...))
		end
	end

	ctx.CallerId = Context.combatantOf(fields.Caller, fields.Services, fields.Actions)
	return ctx
end

return table.freeze(Context)
