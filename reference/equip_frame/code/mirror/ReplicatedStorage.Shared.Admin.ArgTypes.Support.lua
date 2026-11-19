--!strict
--[[
	ArgTypes.Support: helpers shared by the ArgType modules (types, wire checks, UTF-8 chunking, targets,
	catalog lists). Not an ArgType itself: ArgTypes never returns it.
	Owner: shared helper, admin panel 2026-10-08. CONTRACT.md §5.

	Pure: every lookup comes from the `env` table the caller passes (CONTRACT §5); nothing here reaches
	into a service or the DataModel. Player objects are read only through .UserId / .Name / .DisplayName,
	so plain-table fake players work.
]]

local AdminProtocol = require(script.Parent.Parent.AdminProtocol)

local Support = {}

-- A suggestion row. `Aliases` (extra words the fuzzy match may use) and `Reason` (why a Dim row can't
-- be taken) are optional additions to CONTRACT §5's Row.
export type Row = {
	Label: string,
	Value: any,
	Dim: boolean?,
	Reason: string?,
	Aliases: { string }?,
}

-- { Kind = "Player", Player, UserId, Name } | { Kind = "Bot", CombatantId, Name }
export type Target = {
	Kind: string,
	Player: any?,
	UserId: number?,
	CombatantId: number?,
	Name: string,
}

export type TeamInfo = { Id: number, Name: string }
export type BotInfo = { Id: number, Name: string, TeamId: number? }

export type Env = {
	Caller: any?, -- server: the remote's player
	LocalPlayer: any?, -- client
	Players: { any }?,
	Teams: { TeamInfo }?,
	Bots: { BotInfo }?,
	IsDeployed: ((any) -> boolean)?,
	TeamOf: ((any) -> number?)?,
	IsAdmin: ((number) -> boolean)?,
	ItemCatalog: any?,
	MapInfo: any?,
	ModeCatalog: any?,
	Catalog: any?,
}

export type ArgType = {
	Prompt: string,
	Rest: boolean,
	Suggest: (text: string, def: any, env: any) -> { Row },
	Encode: (value: any, def: any, slots: number?) -> (any, string?),
	Parse: (raw: any, def: any, env: any) -> (boolean, any),
}

Support.MaxBytes = AdminProtocol.MaxArgBytes
Support.MaxArgs = AdminProtocol.MaxArgs
Support.MaxTargets = AdminProtocol.MaxTargets

function Support.options(def: any): { [string]: any }
	if type(def) == "table" and type(def.Options) == "table" then
		return def.Options
	end
	return {}
end

function Support.trim(text: string): string
	return (string.match(text, "^%s*(.-)%s*$") or "") :: string
end

-- A wire string: a Luau string of at most `maxBytes` bytes (default 64) that is valid UTF-8.
function Support.isWireString(value: any, maxBytes: number?): boolean
	return type(value) == "string" and #value <= (maxBytes or Support.MaxBytes) and utf8.len(value) ~= nil
end

function Support.isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function Support.isInteger(value: any): boolean
	return Support.isFiniteNumber(value) and value == math.floor(value)
end

-- Splits valid UTF-8 `text` into chunks of at most `maxBytes` bytes, never inside a character. Every
-- chunk is valid UTF-8 and table.concat(chunks) == text. "" gives {}.
function Support.splitUtf8(text: string, maxBytes: number?): { string }
	local limit = maxBytes or Support.MaxBytes
	local chunks: { string } = {}
	local start = 1
	local size = #text
	while start <= size do
		local stop = math.min(start + limit - 1, size)
		-- Back off while the byte after the cut is a continuation byte (10xxxxxx).
		while stop < size and stop >= start do
			local nextByte = string.byte(text, stop + 1)
			if nextByte < 0x80 or nextByte >= 0xC0 then
				break
			end
			stop -= 1
		end
		if stop < start then
			stop = math.min(start + limit - 1, size) -- unreachable for valid UTF-8 and limit >= 4
		end
		table.insert(chunks, string.sub(text, start, stop))
		start = stop + 1
	end
	return chunks
end

-- The name shown for a player: DisplayName, else Name, else "Player <id>".
function Support.nameOf(player: any): string
	local display = player.DisplayName
	if type(display) == "string" and display ~= "" then
		return display
	end
	local name = player.Name
	if type(name) == "string" and name ~= "" then
		return name
	end
	return "Player " .. tostring(player.UserId)
end

function Support.caller(env: any): any
	if type(env) ~= "table" then
		return nil
	end
	return env.Caller or env.LocalPlayer
end

local function list(env: any, key: string): { any }
	if type(env) == "table" and type(env[key]) == "table" then
		return env[key]
	end
	return {}
end
Support.list = list

-- Deployed in the running round. Fails closed: no env.IsDeployed means nobody is deployed.
function Support.isDeployed(env: any, player: any): boolean
	local isDeployed = if type(env) == "table" then env.IsDeployed else nil
	if type(isDeployed) ~= "function" then
		return false
	end
	return isDeployed(player) == true
end

function Support.teamOf(env: any, player: any): number?
	local teamOf = if type(env) == "table" then env.TeamOf else nil
	if type(teamOf) ~= "function" then
		return nil
	end
	local id = teamOf(player)
	return if type(id) == "number" then id else nil
end

function Support.playerTarget(player: any): Target
	return { Kind = "Player", Player = player, UserId = player.UserId, Name = Support.nameOf(player) }
end

function Support.botTarget(bot: BotInfo): Target
	return { Kind = "Bot", CombatantId = bot.Id, Name = bot.Name }
end

function Support.findPlayer(env: any, userId: number): any
	for _, player in list(env, "Players") do
		if player.UserId == userId then
			return player
		end
	end
	return nil
end

function Support.findBot(env: any, id: number): BotInfo?
	for _, bot in list(env, "Bots") do
		if bot.Id == id then
			return bot
		end
	end
	return nil
end

function Support.findTeam(env: any, id: number): TeamInfo?
	for _, team in list(env, "Teams") do
		if team.Id == id then
			return team
		end
	end
	return nil
end

-- "u:<UserId>" -> ("u", id), "b:<CombatantId>" -> ("b", id); positive integers without leading zeros.
function Support.idToken(token: string): (string?, number?)
	local kind, digits = string.match(token, "^([ub]):([1-9]%d*)$")
	if kind == nil or digits == nil or #digits > 15 then
		return nil, nil
	end
	return kind, tonumber(digits)
end

-- The u: / b: token of a Target, a Player (or fake player table), or nil.
function Support.tokenOf(target: any): string?
	local userId: any = nil
	if typeof(target) == "Instance" then
		local ok, value = pcall(function(): any
			return (target :: any).UserId
		end)
		userId = if ok then value else nil
	elseif type(target) == "table" then
		if target.Kind == "Bot" then
			return if Support.isInteger(target.CombatantId) and target.CombatantId > 0
				then "b:" .. string.format("%d", target.CombatantId)
				else nil
		end
		userId = target.UserId
	end
	if Support.isInteger(userId) and userId > 0 then
		return "u:" .. string.format("%d", userId)
	end
	return nil
end

-- Players first deployed, then the lobby; each group by name (case-insensitive), then UserId.
function Support.sortedPlayers(env: any): { any }
	local players = table.clone(list(env, "Players"))
	local deployed: { [any]: boolean } = {}
	for _, player in players do
		deployed[player] = Support.isDeployed(env, player)
	end
	table.sort(players, function(a: any, b: any): boolean
		if deployed[a] ~= deployed[b] then
			return deployed[a] == true
		end
		local an, bn = string.lower(Support.nameOf(a)), string.lower(Support.nameOf(b))
		if an ~= bn then
			return an < bn
		end
		return (a.UserId or 0) < (b.UserId or 0)
	end)
	return players
end

function Support.playerRow(env: any, player: any, needsBody: boolean): Row
	local label = Support.nameOf(player)
	local aliases: { string } = {}
	if type(player.Name) == "string" and player.Name ~= label then
		table.insert(aliases, player.Name)
	end
	local row: Row = { Label = label, Value = "u:" .. string.format("%d", player.UserId), Aliases = aliases }
	if needsBody and not Support.isDeployed(env, player) then
		row.Dim = true
		row.Reason = label .. " isn't in the round"
	end
	return row
end

function Support.botRows(env: any): { Row }
	local rows: { Row } = {}
	local bots = table.clone(list(env, "Bots"))
	table.sort(bots, function(a: BotInfo, b: BotInfo): boolean
		return a.Id < b.Id
	end)
	for _, bot in bots do
		table.insert(rows, { Label = bot.Name, Value = "b:" .. string.format("%d", bot.Id), Aliases = { "bot" } })
	end
	return rows
end

-- The row for what the user typed (types whose list is unknown on this side), or nil for empty text.
function Support.typedRow(text: string): Row?
	local typed = Support.trim(text)
	if typed == "" then
		return nil
	end
	if not Support.isWireString(typed) then
		return { Label = typed, Value = typed, Dim = true, Reason = "Too long" }
	end
	return { Label = typed, Value = typed }
end

-- An id wire value: a non-empty wire string. Returns the id or nil.
function Support.idString(value: any): string?
	if type(value) ~= "string" then
		return nil
	end
	local id = Support.trim(value)
	if id == "" or not Support.isWireString(id) then
		return nil
	end
	return id
end

-- ItemCatalog.Items / .Skins as tables (nil when no catalog is in the env).
function Support.items(env: any): ({ [string]: any }?, { [string]: any })
	local catalog = if type(env) == "table" then env.ItemCatalog else nil
	if type(catalog) ~= "table" or type(catalog.Items) ~= "table" then
		return nil, {}
	end
	local skins = if type(catalog.Skins) == "table" then catalog.Skins else {}
	return catalog.Items, skins
end

-- Catalog entries sorted: visible before Hidden, then SortOrder, then Id.
function Support.sortEntries(entries: { any })
	table.sort(entries, function(a: any, b: any): boolean
		local ah, bh = a.Hidden == true, b.Hidden == true
		if ah ~= bh then
			return not ah
		end
		local ao, bo = tonumber(a.SortOrder) or 0, tonumber(b.SortOrder) or 0
		if ao ~= bo then
			return ao < bo
		end
		return tostring(a.Id) < tostring(b.Id)
	end)
end

function Support.entryRow(entry: any): Row
	local aliases: { string } = {}
	for _, key in { "DisplayName", "ShortName" } do
		local value = entry[key]
		if type(value) == "string" and value ~= "" and value ~= entry.Id and table.find(aliases, value) == nil then
			table.insert(aliases, value)
		end
	end
	return { Label = entry.Id, Value = entry.Id, Aliases = aliases }
end

-- Map records from env.MapInfo: a list or an id-keyed table of { Id, DisplayName, SupportedModes, IsTestMap }.
function Support.maps(env: any): { any }?
	local source = if type(env) == "table" then env.MapInfo else nil
	if type(source) ~= "table" then
		return nil
	end
	local maps: { any } = {}
	for key, info in source do
		if type(info) == "table" then
			local id = if type(info.Id) == "string" then info.Id elseif type(key) == "string" then key else nil
			if id ~= nil then
				table.insert(maps, {
					Id = id,
					DisplayName = info.DisplayName,
					Hidden = info.IsTestMap == true,
					SortOrder = 0,
				})
			end
		end
	end
	Support.sortEntries(maps)
	return maps
end

-- Mode entries from env.ModeCatalog: the ModeCatalog module (GetAll(true)) or a list of its entries.
function Support.modes(env: any): { any }?
	local source = if type(env) == "table" then env.ModeCatalog else nil
	if type(source) ~= "table" then
		return nil
	end
	local entries: { any } = {}
	local all = if type(source.GetAll) == "function" then source.GetAll(true) else source
	for _, entry in all do
		if type(entry) == "table" and type(entry.Id) == "string" then
			table.insert(entries, entry)
		end
	end
	Support.sortEntries(entries)
	return entries
end

--[[
	Resolves a Players wire value (CONTRACT §5) to targets. Returns (true, { Target }) or (false, reason).
	  * "me": the caller. "all": every player. "others": every player but the caller. "bots": every bot
	    (Options.Bots only). "team:<TeamId>": the team's players (env.TeamOf) plus its bots (Options.Bots).
	  * Else "u:<UserId>" / "b:<CombatantId>" items joined by commas (duplicates count once).
	  * Needs = "Body": a lobby player named explicitly ("me", an id) refuses; keywords skip lobby players.
	  * Refuses unknown ids, an empty result and more than AdminProtocol.MaxTargets targets.
]]
function Support.resolveTargets(raw: string, def: any, env: any): (boolean, any)
	local options = Support.options(def)
	local allowBots = options.Bots == true
	local needsBody = type(def) == "table" and def.Needs == "Body"
	local caller = Support.caller(env)
	local players: { any } = {}
	local bots: { BotInfo } = {}
	local explicit = false
	local empty = "Nobody matched"
	local emptyBody = "Nobody is in the round"

	if raw == "me" then
		if caller == nil then
			return false, "Nobody is running this command"
		end
		players = { caller }
		explicit = true
	elseif raw == "all" then
		players = table.clone(list(env, "Players"))
		empty = "There are no players"
	elseif raw == "others" then
		for _, player in list(env, "Players") do
			if caller == nil or player.UserId ~= caller.UserId then
				table.insert(players, player)
			end
		end
		empty = "There are no other players"
		emptyBody = "Nobody else is in the round"
	elseif raw == "bots" then
		if not allowBots then
			return false, "Bots can't be picked here"
		end
		bots = table.clone(list(env, "Bots"))
		empty = "There are no bots"
	elseif string.sub(raw, 1, 5) == "team:" then
		local digits = string.match(raw, "^team:(%d+)$")
		local id = if digits ~= nil and #digits <= 9 then tonumber(digits) else nil
		local team = if id ~= nil then Support.findTeam(env, id) else nil
		if id == nil or team == nil then
			return false, "Unknown team"
		end
		for _, player in list(env, "Players") do
			if Support.teamOf(env, player) == id then
				table.insert(players, player)
			end
		end
		if allowBots then
			for _, bot in list(env, "Bots") do
				if bot.TeamId == id then
					table.insert(bots, bot)
				end
			end
		end
		empty = "Nobody is on " .. team.Name
		emptyBody = "Nobody on " .. team.Name .. " is in the round"
	else
		explicit = true
		local seenPlayers: { [number]: boolean } = {}
		local seenBots: { [number]: boolean } = {}
		for _, item in string.split(raw, ",") do
			local kind, id = Support.idToken(item)
			if kind == nil or id == nil then
				return false, "Unknown player"
			end
			if kind == "u" then
				if not seenPlayers[id] then
					local player = Support.findPlayer(env, id)
					if player == nil then
						return false, "That player isn't in this server"
					end
					seenPlayers[id] = true
					table.insert(players, player)
				end
			else
				if not allowBots then
					return false, "Bots can't be picked here"
				end
				if not seenBots[id] then
					local bot = Support.findBot(env, id)
					if bot == nil then
						return false, "That bot isn't in the round"
					end
					seenBots[id] = true
					table.insert(bots, bot)
				end
			end
		end
	end

	if needsBody then
		local kept: { any } = {}
		for _, player in players do
			if Support.isDeployed(env, player) then
				table.insert(kept, player)
			elseif explicit then
				if caller ~= nil and player.UserId == caller.UserId then
					return false, "You aren't in the round"
				end
				return false, Support.nameOf(player) .. " isn't in the round"
			end
		end
		if #players > 0 and #kept == 0 then
			empty = emptyBody
		end
		players = kept
	end

	local targets: { Target } = {}
	for _, player in players do
		table.insert(targets, Support.playerTarget(player))
	end
	for _, bot in bots do
		table.insert(targets, Support.botTarget(bot))
	end
	if #targets == 0 then
		return false, empty
	end
	if #targets > Support.MaxTargets then
		return false, string.format("Too many targets (%d, at most %d)", #targets, Support.MaxTargets)
	end
	return true, targets
end

function Support.fail(reason: string): (boolean, any)
	return false, reason
end

return table.freeze(Support)
