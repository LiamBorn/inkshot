--!strict
--[[
	Commands/nametags: name tags above every character (players and bots). Roblox's own name displays stay off
	(DisplayDistanceType None); AdminController.NameTags draws these tags instead.
	* who = me (default): only the calling admin sees them. Sets the Player attribute AdminNameTags
	  (Keys.PlayerAttributes) on the caller: a tag over every other character, drawn through walls out to
	  1000 studs, so the admin can find people.
	* who = everyone: every player sees ordinary tags. Sets the attribute NameTagsForAll (Keys.AdminAttributes)
	  on ReplicatedStorage. Walls hide these tags (no wallhack), they reach 150 studs, and an enemy swimming
	  hidden in its ink gets none (EnemyBars' rule).
	state: on | off | toggle (default toggle). Off clears the attribute.
	Nothing is saved. Both switches live only in the running server: runtime attributes never reach the place
	file, so a new server always starts with them off (no reset needed; requiring this module has no side effects).
	Specs pass a stand-in for ReplicatedStorage as ctx.Services.NameTagsHost.
	Owner: nametags helper, admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md §4.2, §4.7, §5.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)

local MINE = Keys.PlayerAttributes.AdminNameTags
local FOR_ALL = Keys.AdminAttributes.NameTagsForAll

-- Where the server-wide switch lives: ReplicatedStorage, or the stand-in a spec passes.
local function hostOf(ctx: any): Instance
	local services = ctx.Services
	local standIn = if type(services) == "table" then services.NameTagsHost else nil
	return if typeof(standIn) == "Instance" then standIn else ReplicatedStorage
end

local function switch(state: string, was: boolean): boolean
	if state == "on" then
		return true
	elseif state == "off" then
		return false
	end
	return not was
end

local function word(on: boolean): string
	return if on then "on" else "off"
end

return {
	Name = "nametags",
	Aliases = { "names", "tags" },
	Group = "Tools",
	Description = "Name tags above everyone (me: through walls, for you only)",
	Order = 930,
	Args = {
		{
			Name = "state",
			Type = "Choice",
			Optional = true,
			Default = "toggle",
			Options = { Choices = { "on", "off", "toggle" } },
		},
		{
			Name = "who",
			Type = "Choice",
			Optional = true,
			Default = "me",
			Options = { Choices = { "me", "everyone" } },
		},
	},
	Run = function(ctx: any, state: string?, who: string?): any
		local wanted = state or "toggle"
		if who == "everyone" then
			local host = hostOf(ctx)
			local was = host:GetAttribute(FOR_ALL) == true
			local on = switch(wanted, was)
			host:SetAttribute(FOR_ALL, if on then true else nil)
			if on == was then
				return ctx.Ok("Name tags are already %s for everyone", word(on))
			end
			return ctx.Ok("Name tags %s for everyone", word(on))
		end
		local caller = ctx.Caller
		local was = caller:GetAttribute(MINE) == true
		local on = switch(wanted, was)
		caller:SetAttribute(MINE, if on then true else nil)
		if on == was then
			return ctx.Ok("Name tags are already %s for you", word(on))
		end
		if on then
			return ctx.Ok("Name tags on for you (through walls)")
		end
		if hostOf(ctx):GetAttribute(FOR_ALL) == true then
			return ctx.Ok("Name tags off for you (everyone's tags are still on)")
		end
		return ctx.Ok("Name tags off for you")
	end,
}
