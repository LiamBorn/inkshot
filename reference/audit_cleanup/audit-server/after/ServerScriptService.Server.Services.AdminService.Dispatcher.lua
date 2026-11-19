--!strict
--[[
	Dispatcher — the request pipeline for one admin command (CONTRACT §4.3, PLAN §7b). Everything the
	client sent is re-checked here; the client's own parse only drives its list.

	Dispatcher.run(deps, caller, name, rawArgs) -> (Result, Definition?, ran: boolean)
	 1. Look the command up by exact name (no aliases, no fuzzy match).
	 2. The caller must be on the admin list (a synchronous lookup; nothing else counts, not Studio).
	    (audit 2026-11-13, decision 5) Their role must have the command's capability (deps.Roles = AdminService.Roles;
	    an Owner has every one).
	 3. Confirm commands: the last wire arg must be `true` (CONTRACT: Args[#active + 1]); it is taken off.
	    (audit 2026-11-13, decision 5) A role that isn't Owner confirms its Economy commands too.
	 4. ArgWalk.active(def.Args, wire) gives the active args (When evaluated on the wire values).
	    A last Text arg with Options.Span takes the remaining string slots, joined (ArgWalk.span).
	 5. Count: more wire args than active args refuses; a missing required arg refuses; a missing
	    optional arg (nil, or "" as a placeholder) takes its Default (a wire value, parsed like one).
	    A skipped optional Span Text sends no strings at all (kick { "u:2", true }): its slot is past
	    the end of the wire args, so it is missing too and takes its Default.
	 6. ArgTypes[Type].Parse(raw, argDef, env) for each; the first failure refuses with its reason.
	    Needs = "Body" is re-checked on the parsed targets.
	 7. BeforeRun hooks in priority order (built-ins: admin list at -100, kick / ban never on an admin
	    at -90), then the command's Guards in order. The first string refuses. Neither may yield.
	 8. (audit 2026-11-13, decision 5) A role that isn't Owner: its Economy command's cost comes off today's totals
	    (Roles:Take; over the limit refuses) right before Run, nothing yielding in between, and goes back if it fails.
	    Run(ctx, ...values) inside pcall. An error answers "Something went wrong" and warns [Admin].
	 9. AfterRun hooks (the audit entry is a built-in one) with ctx.Result set.
	The caller (AdminService) replies with Notify AdminResult. A refusal about one arg (missing, parse
	failure, not in the round, or a guard / hook that returns its index as a second value) carries
	Result.Arg = that 1-based active-arg index (AdminResult Data.Arg: the prompt the panel reopens);
	refusals about no single arg (too many args, confirm, admin check, bugs) leave it out.

	`deps` (built by AdminService.new): Registry, Admins, Roles, Hooks, Limits, Logger, Warn, Audit,
	GetEffects(), GetArgTypes(), GetArgWalk(), GetServices(), GetActions(), GetCatalog(caller?), BuildEnv(caller).
	Owner: server helper, admin panel 2026-10-08.
]]

local Context = require(script.Parent.Context)
local Guards = require(script.Parent.Guards)
local Hooks = require(script.Parent.Hooks)

type Result = Context.Result

local Dispatcher = {}

Dispatcher.NotAdmin = "You're not an admin"
Dispatcher.Unknown = "Unknown command"
Dispatcher.Broken = "Something went wrong"
Dispatcher.NotReady = "Admin commands aren't ready yet"
Dispatcher.MaxWireArgs = 8

local function refuse(text: string, argIndex: number?): Result
	local result = Context.result(false, text, nil)
	if type(argIndex) == "number" and argIndex >= 1 and argIndex == math.floor(argIndex) then
		result.Arg = argIndex
	end
	return result
end

local function isArray(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	local count = 0
	for key in value do
		if type(key) ~= "number" then
			return false
		end
		count += 1
	end
	return count == #value
end

local function isSpan(argDef: any): boolean
	return type(argDef) == "table" and argDef.Type == "Text" and type(argDef.Options) == "table" and argDef.Options.Span == true
end

function Dispatcher.run(deps: any, caller: any, name: any, rawArgs: any): (Result, any, boolean)
	-- 1. exact name
	local def = if type(name) == "string" then deps.Registry:Get(name) else nil
	if def == nil then
		return refuse(Dispatcher.Unknown), nil, false
	end
	-- 2. the admin list
	if not deps.Admins:IsPlayer(caller) then
		return refuse(Dispatcher.NotAdmin), def, false
	end
	-- (audit 2026-11-13, decision 5) the caller's role must have the command's capability (an Owner has every one)
	local roles = deps.Roles
	if roles ~= nil and not roles:Can(caller, def) then
		return refuse(string.format("Your role (%s) can't run %s", roles:RoleOf(caller), def.Name)), def, false
	end
	if rawArgs ~= nil and not isArray(rawArgs) then
		return refuse("Bad arguments"), def, false
	end
	local wire: { any } = if rawArgs ~= nil then table.clone(rawArgs) else {}
	if #wire > Dispatcher.MaxWireArgs then
		return refuse("Too many arguments"), def, false
	end
	-- 3. the confirm flag; (audit 2026-11-13, decision 5) also an Economy command for a role that isn't Owner
	if def.Confirm or (roles ~= nil and roles:NeedsConfirm(caller, def)) then
		if wire[#wire] ~= true then
			return refuse(string.format("Confirm to run %s", def.Name)), def, false
		end
		table.remove(wire)
	end
	local raw = table.clone(wire)

	local defArgs: { any } = def.Args or {}
	local argTypes = deps.GetArgTypes()
	local argWalk = deps.GetArgWalk()
	if #defArgs > 0 and (argTypes == nil or argWalk == nil) then
		return refuse(Dispatcher.NotReady), def, false
	end

	-- 4. active args (+ span)
	local active: { any } = if #defArgs > 0 then argWalk.active(defArgs, wire) else {}
	local last = active[#active]
	if last ~= nil and isSpan(last) and #wire > #active then
		local text, used = argWalk.span(wire, #active)
		if text == nil or used ~= #wire then
			return refuse("Too many arguments"), def, false
		end
		for index = #wire, #active + 1, -1 do
			wire[index] = nil
		end
		wire[#active] = text
	end
	-- 5. count
	if #wire > #active then
		return refuse("Too many arguments"), def, false
	end

	local env = deps.BuildEnv(caller)

	-- 6. parse
	local parsed: { any } = table.create(#active)
	for index, argDef in active do
		local value = wire[index]
		if value == nil or (argDef.Optional == true and value == "") then
			if argDef.Optional ~= true then
				return refuse(string.format("Missing %s", tostring(argDef.Name)), index), def, false
			end
			value = argDef.Default
		end
		if value ~= nil then
			local argType = argTypes[argDef.Type]
			if argType == nil or type(argType.Parse) ~= "function" then
				return refuse(string.format("Can't read %s", tostring(argDef.Name))), def, false
			end
			local status, ok, result = Hooks.callNoYield(argType.Parse, value, argDef, env)
			if status ~= "ok" then
				deps.Warn(string.format("[Admin] %s: parsing %s failed (%s): %s", def.Name, tostring(argDef.Name), status, tostring(ok)))
				return refuse(Dispatcher.Broken), def, false
			end
			if ok ~= true then
				local reason = if type(result) == "string" then result else string.format("Bad %s", tostring(argDef.Name))
				return refuse(reason, index), def, false
			end
			value = result
		end
		parsed[index] = value
	end

	-- Needs = "Body", re-checked on the parsed targets
	local bodyCheck = { Env = env, Caller = caller }
	for index, argDef in active do
		if argDef.Needs == "Body" then
			for _, target in Guards.targetsOf(parsed[index]) do
				if not Guards.hasBody(bodyCheck, target) then
					local who = if target.Kind == "Player" and target.Player == caller then "You aren't" else tostring(target.Name) .. " isn't"
					return refuse(who .. " in the round", index), def, false
				end
			end
		end
	end

	local effects = deps.GetEffects()
	local studio = false
	pcall(function()
		studio = effects.IsStudio() == true
	end)
	local ctx = Context.new({
		Caller = caller,
		Command = def,
		Args = parsed,
		Raw = raw,
		IsStudio = studio,
		DryRun = studio and def.StudioDryRun == true,
		Services = deps.GetServices(),
		Actions = deps.GetActions(),
		Admins = deps.Admins,
		Audit = deps.Audit,
		Effects = effects,
		Env = env,
		Limits = deps.Limits,
		Catalog = function(): any
			return deps.GetCatalog(caller) -- (audit 2026-11-13, decision 5) the caller's role's catalog (an Owner's: the one)
		end,
		Logger = deps.Logger,
	})

	-- 7. hooks, then guards
	local refusal, refusedArg = deps.Hooks:RunBefore(ctx)
	if refusal ~= nil then
		return refuse(refusal, if type(refusedArg) == "number" and refusedArg <= #active then refusedArg else nil), def, false
	end
	for index, guard in def.Guards or {} do
		local status, answer, guardArg = Hooks.callNoYield(guard, ctx)
		if status ~= "ok" then
			deps.Warn(string.format("[Admin] %s: guard %d %s: %s", def.Name, index, status, tostring(answer)))
			return refuse(Dispatcher.Broken), def, false
		end
		if type(answer) == "string" then
			return refuse(answer, if type(guardArg) == "number" and guardArg <= #active then guardArg else nil), def, false
		end
	end

	-- (audit 2026-11-13, decision 5) a role that isn't Owner: its Economy command's cost comes off today's totals here,
	-- after every check and right before Run (nothing yields in between, so two requests can't both slip under the limit)
	local taken: any = nil
	if roles ~= nil and not ctx.DryRun then
		local over: string? = nil
		over, taken = roles:Take(caller, def, parsed)
		if over ~= nil then
			return refuse(over), def, false
		end
	end

	-- 8. run
	local ran, value = pcall(def.Run, ctx, table.unpack(parsed, 1, #active))
	local result: Result
	if ran then
		result = Context.normalize(value, if type(deps.Limits) == "table" then deps.Limits.ResultLines else nil)
	else
		deps.Warn(string.format("[Admin] %s failed: %s", def.Name, tostring(value)))
		result = refuse(Dispatcher.Broken)
	end
	if taken ~= nil and not result.Ok then
		roles:Refund(taken) -- (audit 2026-11-13, decision 5) a command that failed spends nothing of the daily total
	end

	-- 9. after-run hooks (audit)
	ctx.Result = result
	deps.Hooks:RunAfter(ctx)
	return result, def, true
end

return table.freeze(Dispatcher)
