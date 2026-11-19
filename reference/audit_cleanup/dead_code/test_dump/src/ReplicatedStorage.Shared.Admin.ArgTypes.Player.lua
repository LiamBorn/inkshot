--!strict
--[[
	ArgType Player: one player (or, with Options.Bots, one bot).
	Owner: shared helper, admin panel 2026-10-08. CONTRACT.md §5.

	Wire: "me", "u:<UserId>", or "b:<CombatantId>" (Options.Bots only). Parsed: one Target.
	Suggest: me, then the players (deployed first), then the bots (Options.Bots). With Needs = "Body",
	lobby players (and "me" in the lobby) are Dim. Parse refuses unknown ids, bots without Options.Bots
	and, for Needs = "Body", anyone not deployed in the round.
]]

local Support = require(script.Parent.Support)

local function single(raw: string): boolean
	return raw == "me" or Support.idToken(raw) ~= nil
end

local Player: Support.ArgType = {
	Prompt = "player",
	Rest = false,
	Suggest = function(_text: string, def: any, env: any): { Support.Row }
		local needsBody = type(def) == "table" and def.Needs == "Body"
		local rows: { Support.Row } = {}
		local ok, why = Support.resolveTargets("me", def, env)
		table.insert(rows, { Label = "me", Value = "me", Dim = if ok then nil else true, Reason = if ok then nil else why })
		for _, player in Support.sortedPlayers(env) do
			table.insert(rows, Support.playerRow(env, player, needsBody))
		end
		if Support.options(def).Bots == true then
			for _, row in Support.botRows(env) do
				table.insert(rows, row)
			end
		end
		return rows
	end,
	Encode = function(value: any, def: any, _slots: number?): (any, string?)
		if type(value) == "string" then
			local token = Support.trim(value)
			if string.lower(token) == "me" then
				return "me"
			end
			local kind = Support.idToken(token)
			if kind == "b" and Support.options(def).Bots ~= true then
				return nil, "Bots can't be picked here"
			end
			if kind ~= nil then
				return token
			end
			return nil, "Pick a player"
		end
		local token = Support.tokenOf(value)
		if token == nil then
			return nil, "Pick a player"
		end
		if string.sub(token, 1, 2) == "b:" and Support.options(def).Bots ~= true then
			return nil, "Bots can't be picked here"
		end
		return token
	end,
	Parse = function(raw: any, def: any, env: any): (boolean, any)
		if not Support.isWireString(raw) or not single(raw) then
			return false, "Pick one player"
		end
		local ok, result = Support.resolveTargets(raw, def, env)
		if not ok then
			return false, result
		end
		return true, result[1]
	end,
}

return table.freeze(Player)
