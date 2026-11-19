--!strict
--[[
	AdminDashboardController.DashModel: the dashboard's pure logic (admin dashboard, 2026-10-14).
	No instances are created here; everything comes in through `ctx`, so specs can drive it with plain tables.
	Record: reference/admin_dashboard/build/CHANGES.md.

	ctx = {
		Catalog: { CatalogEntry }        AdminController:GetCatalog() (Name, Args = { ArgDef }, Confirm?)
		Env: { [string]: any }           AdminController:BuildEnv() (the ArgTypes client env)
		ArgTypes: { [string]: ArgType }  Shared.Admin.ArgTypes
		Target: { Wire: any, Label: string, UserId: number?, Kind: "Me"|"Group"|"Player"|"Bot"|"None" }
		Stored: { [string]: any }        values other rows stored (Reason, ban Length)
		Lobby: boolean                   the local player isn't deployed
		MaxArgs, MaxBytes: number?       AdminProtocol's DebugCommand limits (default 8 args, 64 bytes each)
	}
	Public:
		DashModel.entry(ctx, name) -> CatalogEntry?
		DashModel.resolve(ctx, send, values) -> ({ { Command, Args } }?, why?)   values: { state, value, text }
		DashModel.options(ctx, row) -> { { Label, Value, Wire, Header? } }        a dropdown / target list
		DashModel.targetFrom(option, onePlayer) -> Target
		DashModel.formatValue(row, v) -> string
		DashModel.snap(row, v) -> number
		DashModel.reply(row, ok, text, ctx) -> string                             the toast text
]]

local DashModel = {}

export type Target = { Wire: any, Label: string, UserId: number?, Kind: string }
export type Request = { Command: string, Args: { any } }

function DashModel.entry(ctx: any, name: string): any
	for _, e in ctx.Catalog or {} do
		if type(e) == "table" and e.Name == name then
			return e
		end
	end
	return nil
end

-- One Send ({ cmd, args }) or a list of them -> a list.
local function sends(send: any): { any }
	if type(send) ~= "table" then
		return {}
	end
	if type(send[1]) == "string" then
		return { send }
	end
	return send
end

local function playersToken(target: Target): any
	if target.Kind == "Player" and target.UserId then
		return "u:" .. tostring(target.UserId)
	end
	return target.Wire
end

-- (review fix 2026-10-14) typed text goes on the wire like the "\" bar sends it: a Text argument through its own
-- ArgType (a Span reason / announcement becomes chunks of at most 64 bytes); any other string over the
-- DebugCommand limit is refused here, because the server drops it unanswered and reports the sender.
local function pushText(ctx: any, e: any, args: { any }, text: string): string?
	local def = e and e.Args and e.Args[#args + 1]
	local T = def and def.Type == "Text" and ctx.ArgTypes and ctx.ArgTypes.Text
	if T and type(T.Encode) == "function" then
		local slots = (ctx.MaxArgs or 8) - #args - (if e.Confirm == true then 1 else 0)
		local ok, wire, why = pcall(T.Encode, text, def, slots)
		if not ok or wire == nil then
			return if ok and type(why) == "string" then why else "Couldn't send that text"
		end
		if type(wire) == "table" then
			for _, chunk in wire do
				table.insert(args, chunk)
			end
		else
			table.insert(args, wire)
		end
		return nil
	end
	if #text > (ctx.MaxBytes or 64) then
		return "That's too long"
	end
	table.insert(args, text)
	return nil
end

function DashModel.resolve(ctx: any, send: any, values: { [string]: any }): ({ Request }?, string?)
	local out: { Request } = {}
	local target: Target = ctx.Target or { Wire = "me", Label = "you", Kind = "Me" }
	for _, s in sends(send) do
		local name = s[1]
		local args: { any } = {}
		local e = DashModel.entry(ctx, name)
		if e == nil then
			return nil, string.format("The server has no %q command yet", name)
		end
		for _, a in s[2] or {} do
			if type(a) == "string" and string.sub(a, 1, 1) == "$" then
				local key = string.sub(a, 2)
				if key == "target" then
					if target.Kind == "None" then
						return nil, "Pick a player first"
					end
					table.insert(args, if target.Kind == "Player" then playersToken(target) else target.Wire)
				elseif key == "players" then
					if target.Kind == "None" then
						return nil, "Pick a player first"
					end
					table.insert(args, playersToken(target))
				elseif key == "player" then
					-- the Player argument's wire: "me", "u:<UserId>" or a bot's "b:<CombatantId>" (ArgTypes.Player)
					if target.Kind == "Me" then
						table.insert(args, "me")
					elseif target.Kind == "Player" and target.UserId then
						table.insert(args, "u:" .. tostring(target.UserId))
					elseif target.Kind == "Bot" and type(target.Wire) == "string" then
						table.insert(args, target.Wire)
					else
						return nil, "Pick one player first"
					end
				elseif key == "state" then
					table.insert(args, if values.state then "on" else "off")
				elseif key == "value" then
					if values.value == nil then
						return nil, "Pick a value first"
					end
					table.insert(args, values.value)
				elseif key == "text" then
					local t = values.text
					if type(t) ~= "string" or t == "" then
						return nil, "Type something first"
					end
					local why = pushText(ctx, e, args, t)
					if why then
						return nil, why
					end
				else
					local stored = (ctx.Stored or {})[key]
					if type(stored) == "string" and string.find(stored, "%S") then
						local why = pushText(ctx, e, args, stored)
						if why then
							return nil, why
						end
					elseif stored ~= nil and type(stored) ~= "string" then
						table.insert(args, stored)
					end -- an empty optional (reason) is left out
				end
			else
				table.insert(args, a)
			end
		end
		if e.Confirm == true then
			table.insert(args, true)
		end
		table.insert(out, { Command = name, Args = args })
	end
	return out, nil
end

-- The suggestion rows of a command's argument, encoded to wire values.
local function argRows(ctx: any, cmd: string, index: number): { any }
	local e = DashModel.entry(ctx, cmd)
	local def = e and e.Args and e.Args[index]
	if def == nil then
		return {}
	end
	local T = ctx.ArgTypes and ctx.ArgTypes[def.Type]
	if T == nil or type(T.Suggest) ~= "function" then
		return {}
	end
	local ok, rows = pcall(T.Suggest, "", def, ctx.Env or {})
	if not ok or type(rows) ~= "table" then
		return {}
	end
	local KEYWORDS = { me = "You", all = "Everyone", others = "Others", bots = "All bots" }
	local out = {}
	for _, r in rows do
		if type(r) == "table" and not r.Dim then
			local label = tostring(r.Label)
			if def.Type == "Weapon" or def.Type == "Item" then
				-- ids -> the names players know; the old hidden INKWAVE weapons are never offered
				local info = ctx.ItemInfo and ctx.ItemInfo(r.Value)
				if info and info.Hidden and def.Type == "Weapon" then
					continue
				end
				if info and type(info.DisplayName) == "string" then
					label = info.DisplayName
				end
			elseif def.Type == "Players" or def.Type == "Player" then
				local v = tostring(r.Value)
				label = KEYWORDS[v] or (if string.sub(v, 1, 5) == "team:" then "Team " .. label else label)
			end
			local wire = r.Value
			if type(T.Encode) == "function" then
				local okE, w = pcall(T.Encode, r.Value, def)
				if okE and w ~= nil then
					wire = w
				end
			end
			table.insert(out, { Label = label, Value = r.Value, Wire = wire })
		end
	end
	return out
end
DashModel.argRows = argRows

function DashModel.options(ctx: any, row: any): { any }
	local out = {}
	if row.First then
		table.insert(out, { Label = row.First.Label, Value = row.First.Value, Wire = row.First.Value, Send = row.First.Send })
	end
	local opts = row.Options or {}
	if opts.List then
		for _, o in opts.List do
			table.insert(out, { Label = o.Label, Value = o.Value, Wire = o.Value, Send = o.Send })
		end
		return out
	end
	if opts.Arg then
		local rows = argRows(ctx, opts.Arg[1], opts.Arg[2])
		local skip = row.Skip or {}
		if row.Group == "WeaponClass" and ctx.WeaponClass then
			local groups: { [string]: { any } } = {}
			for _, r in rows do
				local g = ctx.WeaponClass(r.Value) or "Other"
				groups[g] = groups[g] or {}
				table.insert(groups[g], r)
			end
			for _, g in ctx.WeaponClassOrder or {} do
				if groups[g] and #groups[g] > 0 then
					table.insert(out, { Header = g, Label = g })
					for _, r in groups[g] do
						table.insert(out, r)
					end
				end
			end
		else
			for _, r in rows do
				if not skip[tostring(r.Value)] then
					table.insert(out, r)
				end
			end
		end
	end
	return out
end

-- A target option (from the Players / Player suggestions) -> Target.
function DashModel.targetFrom(option: any, localUserId: number?): Target
	if option == nil then
		return { Wire = nil, Label = "Pick a player", Kind = "None" }
	end
	local wire = option.Wire
	if wire == "me" or (localUserId ~= nil and wire == localUserId) then
		return { Wire = "me", Label = "You", UserId = localUserId, Kind = "Me" }
	end
	if type(wire) == "number" then
		return { Wire = wire, Label = option.Label, UserId = wire, Kind = "Player" }
	end
	if type(wire) == "string" then
		local uid = string.match(wire, "^u:(%d+)$")
		if uid then
			return { Wire = wire, Label = option.Label, UserId = tonumber(uid), Kind = "Player" }
		end
		if string.match(wire, "^b:%d+$") then
			return { Wire = wire, Label = option.Label, Kind = "Bot" }
		end
	end
	return { Wire = wire, Label = option.Label, Kind = "Group" }
end

function DashModel.snap(row: any, v: number): number
	local step = row.Step or 1
	local s = math.floor((v - row.Min) / step + 0.5) * step + row.Min
	return math.clamp(s, row.Min, row.Max)
end

function DashModel.formatValue(row: any, v: number): string
	if row.Kind == "Slider" then
		return string.format("%.2fx", v)
	elseif row.Format == "Clock" then
		return string.format("%d:%02d", v // 60, v % 60)
	end
	return tostring(math.floor(v + 0.5))
end

-- The toast text: the server's own words, plus "starts when you deploy" for body powers in the lobby.
function DashModel.reply(row: any, ok: boolean, text: string, ctx: any): string
	local t = if text ~= "" then text elseif ok then "Done" else "Refused"
	if ok and ctx.Lobby and row and row.Body and not string.find(t, "deploy", 1, true) then
		t ..= " · starts when you deploy"
	end
	return t
end

return DashModel
