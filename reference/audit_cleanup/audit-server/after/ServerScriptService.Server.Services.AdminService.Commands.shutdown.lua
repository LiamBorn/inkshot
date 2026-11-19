--!strict
--[[
	Commands/shutdown: warns everyone, then closes the server (admin dashboard 2026-10-14, PLAN §5.2 N15).
	The message (Text, Span; default "The server is shutting down") goes through the FilterBroadcast effect (a filter
	failure refuses: the server stays up). Then FireAll sends Notify { Kind = "AdminAnnouncement" (AdminProtocol),
	Text = "Server closing in 10 s: <message>", Data = { From, Shutdown = true, Seconds = 10, EndsAt = server time } },
	the banner AdminController shows, and COUNTDOWN seconds later every player in the server is kicked with the
	filtered message (the Kick effect); anyone who joins after that is kicked too. Once per server.
	Confirm (a yes / no prompt) and StudioDryRun: in Studio it only reports what it would do.
	Specs pass ctx.Services.ShutdownClock = { Delay(seconds, fn), OnJoin(fn), Players() } (live: task.delay,
	Players.PlayerAdded, Players:GetPlayers()), so a spec never sees the real players (Team Create lists them in Edit).
	Args: [message] + the confirm flag. Owner: commands helper. Contract: reference/admin_dashboard/build/CONTRACT.md §5.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local COUNTDOWN = 10 -- seconds between the warning and the kicks
local DEFAULT_MESSAGE = "The server is shutting down"
local MAX_MESSAGE = 200 -- characters

-- One shutdown per server (keyed by the effects table, so a spec's fakes never block the live command).
local closing: { [any]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function announcementKind(): string
	local ok, kind = pcall(function(): any
		return (require :: any)((ReplicatedStorage :: any).Shared.Admin.AdminProtocol).Notify.Announcement
	end)
	return if ok and type(kind) == "string" then kind else "AdminAnnouncement"
end

local function clockOf(ctx: any): any
	local services = ctx.Services
	local fake = if type(services) == "table" then services.ShutdownClock else nil
	if type(fake) == "table" then
		return fake
	end
	return {
		Delay = function(seconds: number, fn: () -> ())
			task.delay(seconds, fn)
		end,
		OnJoin = function(fn: (player: Player) -> ())
			Players.PlayerAdded:Connect(fn)
		end,
		Players = function(): { any }
			return Players:GetPlayers()
		end,
	}
end

-- Everyone in the server now (the clock's list), plus the dispatch-time list.
local function everyone(ctx: any, clock: any): { any }
	local list: { any } = {}
	local seen: { [any]: boolean } = {}
	local env = ctx.Env
	local sources: { { any } } = { clock.Players() }
	if type(env) == "table" and type(env.Players) == "table" then
		table.insert(sources, env.Players)
	end
	for _, source in sources do
		for _, player in source do
			local key = if type(player) == "table" or typeof(player) == "Instance" then player.UserId else nil
			if key ~= nil and not seen[key] then
				seen[key] = true
				table.insert(list, player)
			end
		end
	end
	return list
end

return {
	Name = "shutdown",
	Group = "Moderation",
	Description = "Warn everyone, then close the server after 10 s",
	Order = 530,
	Confirm = true,
	StudioDryRun = true,
	Args = {
		{
			Name = "message",
			Type = "Text",
			Optional = true,
			Default = DEFAULT_MESSAGE,
			Options = { Span = true, MaxLength = MAX_MESSAGE },
		},
	},
	Run = function(ctx: any, message: string?): any
		local text = if type(message) == "string" and message ~= "" then message else DEFAULT_MESSAGE
		if ctx.DryRun then
			return ctx.Ok('Studio dry run: would warn everyone, then close the server in %d s ("%s")', COUNTDOWN, text)
		end
		local effects = ctx.Effects
		if type(effects) ~= "table" or type(effects.FilterBroadcast) ~= "function" or type(effects.FireAll) ~= "function" or type(effects.Kick) ~= "function" then
			return ctx.Fail("Shutdown isn't available")
		end
		if closing[effects] then
			return ctx.Fail("The server is already closing")
		end
		local caller = ctx.Caller
		local called, ok, filtered = pcall(effects.FilterBroadcast, text, caller.UserId)
		if not called or ok ~= true or type(filtered) ~= "string" or string.match(filtered, "^%s*$") ~= nil then
			ctx.Log("shutdown not started: the filter failed (%s)", tostring(if called then filtered else ok))
			return ctx.Fail("Couldn't filter the message, so the server stays up")
		end
		closing[effects] = true
		local from = if type(caller.DisplayName) == "string" and caller.DisplayName ~= "" then caller.DisplayName else "Admin"
		local sent = pcall(effects.FireAll, {
			Kind = announcementKind(),
			Text = string.format("Server closing in %d s: %s", COUNTDOWN, filtered),
			Data = { From = from, Shutdown = true, Seconds = COUNTDOWN, EndsAt = Workspace:GetServerTimeNow() + COUNTDOWN },
		})
		if not sent then
			ctx.Log("the shutdown warning could not be sent")
		end
		local clock = clockOf(ctx)
		-- (audit 2026-11-13, Lows: server_meta#50) after the warning, everyone's save is asked for (DataService:RequestSave
		-- moves their autosave to the next tick, about 2 s, and never yields), so the saves run during the countdown, not
		-- only as the kicks' leave saves. Without a DataService to ask (a spec's fakes) this is skipped
		local found, data = pcall(function(): any
			return ctx.Services.DataService
		end)
		if found and type(data) == "table" and type(data.RequestSave) == "function" then
			for _, player in everyone(ctx, clock) do
				pcall(data.RequestSave, data, player)
			end
		end
		local function kick(player: any)
			local kicked, problem = pcall(effects.Kick, player, filtered)
			if not kicked then
				ctx.Log("couldn't kick %s: %s", tostring(player.Name), tostring(problem))
			end
		end
		clock.Delay(COUNTDOWN, function()
			clock.OnJoin(kick)
			for _, player in everyone(ctx, clock) do
				kick(player)
			end
		end)
		ctx.Log("closing the server in %d s: %s", COUNTDOWN, text)
		return ctx.Ok("Closing the server in %d s: everyone was warned", COUNTDOWN)
	end,
}
