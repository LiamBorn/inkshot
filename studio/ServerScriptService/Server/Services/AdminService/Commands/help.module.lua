--!strict
--[[
	Commands/help — every command by group, or what one command does and what it asks for (PLAN §6
	Moderation and tools). Reads the same catalog the panel gets (ctx.Catalog()).
	Owner: server helper, admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md §4.2.
]]

local GROUPS = require(script.Parent.Parent.Registry).GroupOrder -- (audit 2026-11-12, modular) the one list: AdminService.Registry

local function find(commands: { any }, query: string): any
	for _, entry in commands do
		if entry.Name == query then
			return entry
		end
	end
	for _, entry in commands do
		if type(entry.Aliases) == "table" and table.find(entry.Aliases, query) ~= nil then
			return entry
		end
	end
	return nil
end

local function promptOf(arg: any): string
	local label = tostring(arg.Name)
	if arg.Optional then
		if arg.Default ~= nil then
			return string.format("[%s = %s]", label, tostring(arg.Default))
		end
		return "[" .. label .. "]"
	end
	return label
end

return {
	Name = "help",
	Aliases = { "cmds", "commands" },
	Group = "Tools",
	Description = "What a command does and what it asks for",
	Order = 900,
	Args = {
		{ Name = "command", Type = "Text", Optional = true },
	},
	Run = function(ctx: any, query: string?): any
		local catalog = ctx.Catalog()
		local commands: { any } = catalog.Commands
		local wanted = if type(query) == "string" then string.lower((string.gsub(query, "^%s*(.-)%s*$", "%1"))) else ""
		if wanted == "" then
			local lines: { string } = {}
			for _, group in GROUPS do
				local names: { string } = {}
				for _, entry in commands do
					if entry.Group == group then
						table.insert(names, entry.Name)
					end
				end
				if #names > 0 then
					table.sort(names)
					table.insert(lines, group .. ": " .. table.concat(names, ", "))
				end
			end
			return ctx.Lines(string.format("%d commands (help <command> for one)", #commands), lines)
		end
		local entry = find(commands, wanted)
		if entry == nil then
			return ctx.Fail("No command called %s", wanted)
		end
		local prompts: { string } = {}
		for _, arg in entry.Args do
			table.insert(prompts, promptOf(arg))
		end
		local lines: { string } = { entry.Description }
		table.insert(lines, if #prompts > 0 then "Asks for: " .. table.concat(prompts, ", ") else "Asks for nothing")
		if type(entry.Aliases) == "table" and #entry.Aliases > 0 then
			table.insert(lines, "Also: " .. table.concat(entry.Aliases, ", "))
		end
		if entry.Confirm then
			table.insert(lines, "Asks you to confirm")
		end
		if entry.StudioDryRun then
			table.insert(lines, "Studio: only reports what it would do")
		end
		return ctx.Lines(string.format("%s (%s)", entry.Name, entry.Group), lines)
	end,
}
