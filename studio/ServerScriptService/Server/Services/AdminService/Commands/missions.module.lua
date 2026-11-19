--!strict
--[[
	Commands/missions — the Missions screen's test tools (Missions build, ms-systems, 2026-11-04;
	reference/missions/build/CONTRACT.md §6). Contract: reference/admin_panel/CONTRACT.md §4.2 (definition), §4.5 (ctx),
	§5 (Player, Number, Choice).

	  complete n   MissionsService:Complete(player, n): daily slot n reaches its target (the Quest Completed banner with
	               "Claim it in Missions"); nothing is paid until the player CLAIMs it (D3)
	  set n v      MissionsService:SetProgress(player, n, v): daily slot n's progress (clamped to 0..target)
	  xp v         MissionsService:AddXp(player, v): season-track XP (a tier every MissionsConfig.Track.TierXp)
	  newday       MissionsService:NewDay(player): today from scratch (progress and claims cleared, RESET usable)
	  resetuse     MissionsService:ResetUse(player): RESET usable again today
	A claimed slot can't be set or completed again. Players only, no bots. In Studio this writes the Studio profile store
	(or the Studio mock), and the result says so.
	Run gets the ACTIVE args only, in order (AdminService: Shared/Admin/ArgWalk, then Run(ctx, ...)), so xp's amount
	comes where set's slot does (fixed 2026-11-05: "xp v" always failed with "Pick an amount of XP").
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MissionsConfig = require(ReplicatedStorage.Shared.Config.MissionsConfig)

local MAX_PROGRESS = 1000000
local MAX_XP = 100000

local REASONS: { [string]: string } = {
	BadSlot = "has no daily mission in that slot",
	AlreadyClaimed = "already claimed that mission",
	Disabled = "missions are switched off (MissionsConfig.Enabled)",
	NotLoaded = "profile isn't loaded yet",
	NotReady = "missions aren't ready yet",
	Released = "is leaving the server",
	LockLost = "profile is locked by another server",
	BadArgs = "bad slot or amount",
}

local function reasonText(reason: any): string
	local text = if reason == nil then "unknown error" else tostring(reason)
	return REASONS[text] or text
end

-- " (Studio profile store)" in Studio: the data commands say which store they wrote.
local function storeNote(ctx: any): string
	if not ctx.IsStudio then
		return ""
	end
	local kind: any = nil
	pcall(function()
		kind = ctx.Services.DataService:GetStoreKind()
	end)
	return if kind == "Mock" then " (Studio mock store)" else " (Studio profile store)"
end

-- `first` / `second` are the values after the action: "complete 3" -> (3), "set 4 5" -> (4, 5), "xp 100" -> (100).
-- A caller that passes every arg (nil for xp's inactive slot) works too.
local function run(ctx: any, target: any, action: any, first: any, second: any): any
	local slot: any = nil
	local value: any = nil
	if action == "complete" or action == "set" then
		slot, value = first, second
	elseif action == "xp" then
		value = if first ~= nil then first else second
	end
	if type(target) ~= "table" or target.Kind ~= "Player" or target.Player == nil then
		return ctx.Fail("Pick a player")
	end
	local service = ctx.Services.MissionsService
	if service == nil then
		return ctx.Fail("Missions aren't available")
	end
	local player = target.Player
	local who = ctx.Describe(target)
	local whose = if who == "you" then "your" else who .. "'s"
	local where = storeNote(ctx)
	local ok, why
	if action == "complete" or action == "set" then
		if type(slot) ~= "number" or slot ~= slot or slot < 1 or slot > MissionsConfig.SlotsPerDay then
			return ctx.Fail("Pick a daily slot from 1 to %d", MissionsConfig.SlotsPerDay)
		end
		slot = math.floor(slot)
		if action == "complete" then
			ok, why = service:Complete(player, slot)
		else
			if type(value) ~= "number" or value ~= value or value < 0 or value > MAX_PROGRESS then
				return ctx.Fail("Pick a progress from 0 to %d", MAX_PROGRESS)
			end
			ok, why = service:SetProgress(player, slot, value)
		end
		if not ok then
			return ctx.Fail("Couldn't change %s daily mission %d: %s %s", whose, slot, target.Name, reasonText(why))
		end
		local stored = service:Get(player)
		local entry = if type(stored) == "table" and type(stored.Daily) == "table" then stored.Daily[slot] else nil
		if entry == nil then
			return ctx.Ok("Changed %s daily mission %d%s", whose, slot, where)
		end
		return ctx.Ok(
			"Set %s daily mission %d to %s/%s (%s)%s%s",
			whose,
			slot,
			tostring(entry.Progress),
			tostring(entry.Target),
			tostring(entry.Text),
			if entry.Progress >= entry.Target then ": done, claim it in Missions" else "",
			where
		)
	elseif action == "xp" then
		if type(value) ~= "number" or value ~= value or value < 1 or value > MAX_XP then
			return ctx.Fail("Pick an amount of XP from 1 to %d", MAX_XP)
		end
		ok, why = service:AddXp(player, math.floor(value))
		if not ok then
			return ctx.Fail("Couldn't add track XP for %s: %s", target.Name, reasonText(why))
		end
		local view = service:View(player)
		local track = if type(view) == "table" then view.Track else nil
		if type(track) == "table" then
			return ctx.Ok(
				"Added %d track XP to %s: tier %d/%d, %d claimable%s",
				math.floor(value),
				who,
				track.Tier,
				track.Tiers,
				track.Claimable,
				where
			)
		end
		return ctx.Ok("Added %d track XP to %s%s", math.floor(value), who, where)
	elseif action == "newday" then
		ok, why = service:NewDay(player)
		if not ok then
			return ctx.Fail("Couldn't start %s day again: %s", whose, reasonText(why))
		end
		return ctx.Ok("Started %s missions day again: progress and claims cleared, RESET usable%s", whose, where)
	elseif action == "resetuse" then
		ok, why = service:ResetUse(player)
		if not ok then
			return ctx.Fail("Couldn't give %s RESET back: %s", target.Name, reasonText(why))
		end
		return ctx.Ok("RESET is usable again for %s today%s", who, where)
	end
	return ctx.Fail("Pick complete, set, xp, newday or resetuse")
end

return {
	Name = "missions",
	Group = "Data",
	Description = "Missions test tools: finish or set a daily mission, add track XP, start the day again, give RESET back",
	Order = 446,
	Args = {
		{ Name = "player", Type = "Player" },
		{ Name = "action", Type = "Choice", Options = { Choices = { "complete", "set", "xp", "newday", "resetuse" } } },
		{
			Name = "slot",
			Type = "Number",
			When = { Arg = "action", Is = { "complete", "set" } },
			Options = { Min = 1, Max = MissionsConfig.SlotsPerDay, Integer = true, Presets = { 1, 2, 3, 4, 5, 6 } },
		},
		{
			Name = "amount",
			Type = "Number",
			When = { Arg = "action", Is = { "set", "xp" } },
			Options = { Min = 0, Max = MAX_PROGRESS, Integer = true, Presets = { 0, 50, 200, 1000 } },
		},
	},
	Run = run,
}
