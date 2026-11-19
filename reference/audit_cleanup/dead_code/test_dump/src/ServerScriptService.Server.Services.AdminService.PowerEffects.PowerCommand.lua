--!strict
--[[
	AdminService.PowerEffects.PowerCommand: what the admin power commands share (admin dashboard, 2026-10-14).
	Contract: reference/admin_dashboard/build/CONTRACT.md §5; plan: reference/admin_dashboard/PLAN.md §5.2.
	Owner: commands helper. It lives here, not in Commands, because that folder holds only command modules.

	  PowerCommand.flag(spec) -> Definition     infink, explosive, oneshot, bigink, infspecial, fastrespawn, autoaim
	      spec = { Name, Power, Label, Description, Order, Group?, Bots: boolean, Format?: (on, who) -> string }
	      Args: [players = me] [state = toggle]. toggle = off only when every target already has it.
	  PowerCommand.scale(spec) -> Definition    speed, jump, firerate
	      spec = { Name, Power, Label, Description, Order, Group?, Min, Max, Presets }
	      Args: [players = me] [multiplier = 1]. Players only.
	  Helpers: stateArg(), playersArg(bots), switch(state, allOn), inLobby(ctx, target), valueOf(ctx, target, power),
	  set(ctx, target, power, value), lobbySuffix(ctx, lobby, all).

	Powers live on the PLAYER (AdminService.Powers, D2 A): a lobby target (Deployed false, or no combatant) gets the
	power all the same, and the answer says " · starts when you deploy". Bots keep theirs on the combatant
	(Powers.SetForCombatant) and only for the server-side powers (spec.Bots); the client-side ones refuse a bot
	with "Bots can't use <Label>". A target already in the wanted state is not written again (no Changed event).
	Requiring this module has no side effects.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Powers = require(script.Parent.Parent.Powers)
local Guards = require(script.Parent.Parent.Guards)

local DEPLOYED = Keys.PlayerAttributes.Deployed

local PowerCommand = {}

PowerCommand.States = table.freeze({ "on", "off", "toggle" })

function PowerCommand.stateArg(): any
	return { Name = "state", Type = "Choice", Optional = true, Default = "toggle", Options = { Choices = { "on", "off", "toggle" } } }
end

function PowerCommand.playersArg(bots: boolean): any
	local arg: { [string]: any } = { Name = "players", Type = "Players", Optional = true, Default = "me" }
	if bots then
		arg.Options = { Bots = true }
	end
	return arg
end

-- on | off | toggle (nil = toggle) -> the wanted state; toggle is off only when every target already has it.
function PowerCommand.switch(state: string?, allOn: boolean): boolean
	if state == "on" then
		return true
	elseif state == "off" then
		return false
	end
	return not allOn
end

-- A player with no body in the round: Deployed false, or no combatant.
function PowerCommand.inLobby(ctx: any, target: any): boolean
	if type(target) ~= "table" or target.Kind ~= "Player" then
		return false
	end
	local ok, deployed = pcall(function(): any
		return target.Player:GetAttribute(DEPLOYED)
	end)
	if ok and deployed == false then
		return true
	end
	return ctx.CombatantOf(target) == nil
end

-- The power's current value for a target (a player's from their session, a bot's from its combatant).
function PowerCommand.valueOf(ctx: any, target: any, power: string): any
	if target.Kind == "Bot" then
		return Powers.Get(ctx.CombatantOf(target), power)
	end
	return Powers.ForPlayer(target.Player)[power]
end

function PowerCommand.set(ctx: any, target: any, power: string, value: any): boolean
	if target.Kind == "Bot" then
		local id = ctx.CombatantOf(target)
		return id ~= nil and Powers.SetForCombatant(id, power, value)
	end
	return Powers.SetForPlayer(target.Player, power, value)
end

-- " · starts when you deploy" for lobby targets (all of them, or some).
function PowerCommand.lobbySuffix(ctx: any, lobby: { any }, all: { any }): string
	if #lobby == 0 then
		return ""
	end
	local who = ctx.Describe(lobby)
	if #lobby == #all then
		return if who == "you" then " · starts when you deploy" else " · starts when they deploy"
	end
	return " · starts at deploy for " .. who
end

-- Splits targets into those the power can go on and the refused ones (with why).
local function eligibleTargets(ctx: any, targets: { any }, label: string, bots: boolean): ({ any }, { string })
	local eligible: { any } = {}
	local skipped: { string } = {}
	for _, target in targets do
		if target.Kind == "Bot" then
			if not bots then
				table.insert(skipped, string.format("Bots can't use %s", label))
			elseif ctx.CombatantOf(target) == nil then
				table.insert(skipped, string.format("%s left the round", tostring(target.Name)))
			else
				table.insert(eligible, target)
			end
		elseif target.Kind == "Player" and target.Player ~= nil then
			table.insert(eligible, target)
		else
			table.insert(skipped, "Unknown player")
		end
	end
	return eligible, skipped
end

local function withSkipped(text: string, skipped: { string }): string
	if #skipped > 0 then
		return text .. string.format(" (%d skipped: %s)", #skipped, skipped[1])
	end
	return text
end

export type FlagSpec = {
	Name: string,
	Power: string,
	Label: string,
	Description: string,
	Order: number,
	Group: string?,
	Bots: boolean,
	Format: ((on: boolean, who: string) -> string)?,
}

function PowerCommand.runFlag(ctx: any, spec: FlagSpec, targets: { any }, state: string?): any
	local eligible, skipped = eligibleTargets(ctx, targets, spec.Label, spec.Bots)
	if #eligible == 0 then
		return ctx.Fail("%s", skipped[1] or "Nobody to change")
	end
	local allOn = true
	for _, target in eligible do
		if PowerCommand.valueOf(ctx, target, spec.Power) ~= true then
			allOn = false
			break
		end
	end
	local on = PowerCommand.switch(state, allOn)
	local lobby: { any } = {}
	for _, target in eligible do
		if (PowerCommand.valueOf(ctx, target, spec.Power) == true) ~= on then
			PowerCommand.set(ctx, target, spec.Power, on)
		end
		if on and PowerCommand.inLobby(ctx, target) then
			table.insert(lobby, target)
		end
	end
	local who = ctx.Describe(eligible)
	local text = if spec.Format ~= nil
		then spec.Format(on, who)
		else string.format("%s %s: %s", spec.Label, if on then "on" else "off", who)
	return ctx.Ok("%s", withSkipped(text .. PowerCommand.lobbySuffix(ctx, lobby, eligible), skipped))
end

function PowerCommand.flag(spec: FlagSpec): any
	return {
		Name = spec.Name,
		Group = spec.Group or "Players",
		Description = spec.Description,
		Order = spec.Order,
		Args = { PowerCommand.playersArg(spec.Bots), PowerCommand.stateArg() },
		Guards = { Guards.MaxTargets(1, 50) },
		Run = function(ctx: any, targets: { any }, state: string?): any
			return PowerCommand.runFlag(ctx, spec, targets, state)
		end,
	}
end

export type ScaleSpec = {
	Name: string,
	Power: string,
	Label: string,
	Description: string,
	Order: number,
	Group: string?,
	Min: number,
	Max: number,
	Presets: { number },
}

function PowerCommand.runScale(ctx: any, spec: ScaleSpec, targets: { any }, multiplier: number?): any
	local eligible, skipped = eligibleTargets(ctx, targets, spec.Label, false)
	if #eligible == 0 then
		return ctx.Fail("%s", skipped[1] or "Nobody to change")
	end
	local wanted = if type(multiplier) == "number" and multiplier == multiplier then multiplier else 1
	wanted = math.clamp(wanted, spec.Min, spec.Max)
	local lobby: { any } = {}
	for _, target in eligible do
		local current = PowerCommand.valueOf(ctx, target, spec.Power)
		local was = if type(current) == "number" then current else 1
		if math.abs(was - wanted) > 1e-6 then
			PowerCommand.set(ctx, target, spec.Power, wanted)
		end
		if math.abs(wanted - 1) > 1e-6 and PowerCommand.inLobby(ctx, target) then
			table.insert(lobby, target)
		end
	end
	local text = string.format("%s %.2fx: %s", spec.Label, wanted, ctx.Describe(eligible))
	return ctx.Ok("%s", withSkipped(text .. PowerCommand.lobbySuffix(ctx, lobby, eligible), skipped))
end

function PowerCommand.scale(spec: ScaleSpec): any
	return {
		Name = spec.Name,
		Group = spec.Group or "Players",
		Description = spec.Description,
		Order = spec.Order,
		Args = {
			PowerCommand.playersArg(false),
			{
				Name = "multiplier",
				Type = "Number",
				Optional = true,
				Default = 1,
				Options = { Min = spec.Min, Max = spec.Max, Presets = table.clone(spec.Presets) },
			},
		},
		Guards = { Guards.MaxTargets(1, 50) },
		Run = function(ctx: any, targets: { any }, multiplier: number?): any
			return PowerCommand.runScale(ctx, spec, targets, multiplier)
		end,
	}
end

return table.freeze(PowerCommand)
