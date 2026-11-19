--!strict
--[[
	Commands/pausetimer: pause or resume the match clock (admin dashboard 2026-10-14, PLAN §5.2 N14).
	MatchService:PauseClock() / :ResumeClock() -> (ok, reason?) and :IsClockPaused() (the match helper's API; it
	moves the round's end and sets the ReplicatedStorage attribute MatchClockPaused). Feature-detected: until the API
	exists the command answers "Not available yet". A refusal reason becomes plain text.
	Args: [state = on | off | toggle] (on = paused; toggle flips it). Owner: commands helper.
	Contract: reference/admin_dashboard/build/CONTRACT.md §3, §5.
]]

local REASONS: { [string]: string } = {
	NotRunning = "No match is running",
	NoMatch = "No match is running",
	Busy = "The round is changing phase: try again in a moment",
	NotLive = "The clock only pauses while the round is being played",
	Overtime = "Overtime can't be paused",
}

local function word(paused: boolean): string
	return if paused then "paused" else "running"
end

return {
	Name = "pausetimer",
	Group = "Match",
	Description = "Pause or resume the match clock",
	Order = 285,
	Args = {
		{ Name = "state", Type = "Choice", Optional = true, Default = "toggle", Options = { Choices = { "on", "off", "toggle" } } },
	},
	Run = function(ctx: any, state: string?): any
		local match = ctx.Services.MatchService
		if
			type(match) ~= "table"
			or type(match.PauseClock) ~= "function"
			or type(match.ResumeClock) ~= "function"
			or type(match.IsClockPaused) ~= "function"
		then
			return ctx.Fail("Not available yet: the match clock can't be paused")
		end
		local paused = match:IsClockPaused() == true
		local wanted = if state == "on" then true elseif state == "off" then false else not paused
		if wanted == paused then
			return ctx.Ok("The match clock is already %s", word(paused))
		end
		local ok, reason
		if wanted then
			ok, reason = match:PauseClock()
		else
			ok, reason = match:ResumeClock()
		end
		if ok ~= true and reason ~= "AlreadyPaused" and reason ~= "NotPaused" then
			local text = if type(reason) == "string" then REASONS[reason] else nil
			return ctx.Fail("%s", text or string.format("Couldn't %s the match clock", if wanted then "pause" else "resume"))
		end
		return ctx.Ok("%s", if wanted then "Match clock paused" else "Match clock running again")
	end,
}
