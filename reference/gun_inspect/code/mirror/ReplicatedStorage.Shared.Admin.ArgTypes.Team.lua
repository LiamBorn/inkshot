--!strict
--[[
	ArgType Team: a team of the running match (env.Teams = { { Id, Name } }, from the
	ReplicatedStorage.Teams.<TeamId> folders: Keys.TeamAttributes TeamId / DisplayName).
	Owner: shared helper, admin panel 2026-10-08. CONTRACT.md §5.

	Wire: the TeamId (a number). Parsed: the TeamId. Suggest: the teams by id, Label = the team's name.
	Parse refuses non-integers and ids that are not in env.Teams.
]]

local Support = require(script.Parent.Support)

local Team: Support.ArgType = {
	Prompt = "team",
	Rest = false,
	Suggest = function(_text: string, _def: any, env: any): { Support.Row }
		local teams = table.clone(Support.list(env, "Teams"))
		table.sort(teams, function(a: any, b: any): boolean
			return a.Id < b.Id
		end)
		local rows: { Support.Row } = {}
		for _, team in teams do
			table.insert(rows, { Label = team.Name, Value = team.Id, Aliases = { string.format("%d", team.Id), "team " .. team.Name } })
		end
		return rows
	end,
	Encode = function(value: any, _def: any, _slots: number?): (any, string?)
		if Support.isInteger(value) then
			return value
		end
		if type(value) == "string" then
			local digits = string.match(Support.trim(value), "^%d+$")
			if digits ~= nil and #digits <= 9 then
				return tonumber(digits)
			end
		end
		return nil, "Pick a team"
	end,
	Parse = function(raw: any, _def: any, env: any): (boolean, any)
		if not Support.isInteger(raw) then
			return false, "Pick a team"
		end
		if Support.findTeam(env, raw) == nil then
			return false, "Unknown team"
		end
		return true, raw
	end,
}

return table.freeze(Team)
