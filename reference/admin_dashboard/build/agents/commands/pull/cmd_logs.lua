--!strict
--[[
	Commands/logs — the last admin actions on this server, newest first (PLAN §6 Moderation and
	tools; AdminService's audit buffer keeps the last AdminConfig.Limits.AuditSize).
	Owner: server helper, admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md §4.2.
]]

local AdminConfig = require(script.Parent.Parent.AdminConfig)

local function ago(seconds: number): string
	if seconds < 60 then
		return string.format("%ds", math.max(0, math.floor(seconds)))
	elseif seconds < 3600 then
		return string.format("%dm", math.floor(seconds / 60))
	elseif seconds < 86400 then
		return string.format("%dh", math.floor(seconds / 3600))
	end
	return string.format("%dd", math.floor(seconds / 86400))
end

return {
	Name = "logs",
	Aliases = { "log", "audit" },
	Group = "Tools",
	Description = "The last admin actions on this server",
	Order = 910,
	Args = {
		{
			Name = "count",
			Type = "Number",
			Optional = true,
			Default = AdminConfig.Limits.ResultLines,
			Options = { Min = 1, Max = AdminConfig.Limits.ResultLines, Integer = true },
		},
	},
	Run = function(ctx: any, count: number?): any
		local entries = ctx.Audit:List(count or AdminConfig.Limits.ResultLines)
		if #entries == 0 then
			return ctx.Ok("No admin actions on this server yet")
		end
		local now = ctx.Effects.Now()
		local lines: { string } = {}
		for _, entry in entries do
			local args = if #entry.Args > 0 then " " .. table.concat(entry.Args, " ") else ""
			table.insert(
				lines,
				string.format(
					"%s ago %s: %s%s%s, %s",
					ago(now - entry.At),
					entry.Name,
					entry.Command,
					args,
					if entry.DryRun then " (dry run)" else "",
					if entry.Ok then "ok" else "failed"
				)
			)
		end
		return ctx.Lines(string.format("Last %d of %d admin actions", #entries, ctx.Audit:Count()), lines)
	end,
}
