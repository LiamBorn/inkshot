--!strict
--[[
	ArgType Players: one or more targets (players, and bots with Options.Bots).
	Owner: shared helper, admin panel 2026-10-08. CONTRACT.md §5.

	Wire: "me", "all", "others", "bots" (Options.Bots only), "team:<TeamId>", or "u:<UserId>" /
	"b:<CombatantId>" items joined by commas, at most 64 bytes. Parsed: { Target }, 1..MaxTargets.
	  * "me" = the caller, "all" = every player (not bots), "others" = every player but the caller,
	    "bots" = every bot, "team:<id>" = that team's players (env.TeamOf) plus its bots (Options.Bots).
	  * Needs = "Body": keywords skip lobby players; a lobby player named explicitly (me, an id) refuses.
	Suggest: me, all, others, each team, bots (Options.Bots), then the players (deployed first; Dim in the
	lobby when Needs = "Body"), then each bot (Options.Bots). A keyword row is Dim, with the refusal as its
	Reason, when Parse would refuse it.
]]

local Support = require(script.Parent.Support)

local KEYWORDS = { "me", "all", "others" }
local KEYWORD_ALIASES: { [string]: { string } } = {
	me = { "myself", "self" },
	all = { "everyone", "everybody" },
	others = { "everyone else" },
	bots = { "all bots" },
}

local function keywordRow(value: string, label: string, aliases: { string }, def: any, env: any): Support.Row
	local ok, why = Support.resolveTargets(value, def, env)
	local row: Support.Row = { Label = label, Value = value, Aliases = aliases }
	if not ok then
		row.Dim = true
		row.Reason = why
	end
	return row
end

local function encodeString(value: string, def: any): (any, string?)
	local text = Support.trim(value)
	local lower = string.lower(text)
	if lower == "me" or lower == "all" or lower == "others" then
		return lower
	end
	if lower == "bots" then
		if Support.options(def).Bots ~= true then
			return nil, "Bots can't be picked here"
		end
		return lower
	end
	if string.match(lower, "^team:%d+$") then
		return lower
	end
	if text == "" or #text > Support.MaxBytes then
		return nil, "Pick players"
	end
	for _, item in string.split(text, ",") do
		local kind = Support.idToken(item)
		if kind == nil then
			return nil, "Pick players"
		end
		if kind == "b" and Support.options(def).Bots ~= true then
			return nil, "Bots can't be picked here"
		end
	end
	return text
end

local Players: Support.ArgType = {
	Prompt = "players",
	Rest = false,
	Suggest = function(_text: string, def: any, env: any): { Support.Row }
		local options = Support.options(def)
		local needsBody = type(def) == "table" and def.Needs == "Body"
		local rows: { Support.Row } = {}
		for _, keyword in KEYWORDS do
			table.insert(rows, keywordRow(keyword, keyword, KEYWORD_ALIASES[keyword], def, env))
		end
		local teams = table.clone(Support.list(env, "Teams"))
		table.sort(teams, function(a: any, b: any): boolean
			return a.Id < b.Id
		end)
		for _, team in teams do
			local value = "team:" .. string.format("%d", team.Id)
			table.insert(rows, keywordRow(value, team.Name, { "team " .. team.Name, "team" }, def, env))
		end
		if options.Bots == true then
			table.insert(rows, keywordRow("bots", "bots", KEYWORD_ALIASES.bots, def, env))
		end
		for _, player in Support.sortedPlayers(env) do
			table.insert(rows, Support.playerRow(env, player, needsBody))
		end
		if options.Bots == true then
			for _, row in Support.botRows(env) do
				table.insert(rows, row)
			end
		end
		return rows
	end,
	Encode = function(value: any, def: any, _slots: number?): (any, string?)
		if type(value) == "string" then
			return encodeString(value, def)
		end
		if type(value) ~= "table" and typeof(value) ~= "Instance" then
			return nil, "Pick players"
		end
		local single = Support.tokenOf(value)
		if single ~= nil then
			return encodeString(single, def)
		end
		if type(value) ~= "table" then
			return nil, "Pick players"
		end
		-- A list of targets, players or tokens.
		local tokens: { string } = {}
		for _, item in value :: any do
			local token = if type(item) == "string" then item else Support.tokenOf(item)
			if token == nil or Support.idToken(token) == nil then
				return nil, "Pick players"
			end
			if table.find(tokens, token) == nil then
				table.insert(tokens, token)
			end
		end
		if #tokens == 0 then
			return nil, "Pick players"
		end
		local joined = table.concat(tokens, ",")
		if #joined > Support.MaxBytes then
			return nil, "Too many players for one command; use a keyword or pick fewer"
		end
		return encodeString(joined, def)
	end,
	Parse = function(raw: any, def: any, env: any): (boolean, any)
		if not Support.isWireString(raw) or raw == "" then
			return false, "Pick players"
		end
		return Support.resolveTargets(raw, def, env)
	end,
}

return table.freeze(Players)
