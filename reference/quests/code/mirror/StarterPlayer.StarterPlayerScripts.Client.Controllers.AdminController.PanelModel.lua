--!strict
--[[
	PanelModel: the admin command bar's pure state. No instances, no services, no yields.
	Owner: client helper, admin panel 2026-10-08. CONTRACT.md §5 (Suggest / Encode) and §7, PLAN.md §3.

	It holds the typed text, the accepted steps (the command, then one value per active argument), the active
	prompt (ArgWalk.active over the command's Args, plus a yes / no prompt for Confirm commands), the rows
	(the catalog for the command prompt, ArgTypes[Type].Suggest for the others) ranked by PanelModel.rank,
	the highlight and the session history. It produces the request { Command, Args } for DebugCommand.

	  PanelModel.new(options?) -> Model
	  model:SetCatalog(commands)   model:GetCatalog()   model:Reset()   model:Refresh()
	  model:SetText(text) -> { Accepted, NoMatch }   typing; a space accepts the highlighted row and moves on
	                                                  (one-line typing: "give liam coins 500"), except in a
	                                                  Rest / Span text prompt; "\", tabs and newlines are dropped
	  model:Move(delta) -> bool        the highlight moves and wraps, over dimmed rows
	  model:SetHighlight(index) -> bool  (mouse hover)
	  model:Accept(index?) -> "Accepted" | "Cancelled" | "NoRow" | "Done"     Tab, Space, click
	  model:Tab() -> "Accepted" | "Skipped" | "Cancelled" | "NoRow" | "Done"  Tab (skips an empty optional prompt)
	  model:Back() -> bool             Backspace on an empty prompt: one step back, its value ready to edit
	  model:Enter() -> Action          { Kind = "Run", Request, Line } | "Next" | "Close" | "Cancelled" | "None"
	  model:BuildRequest() -> (Request?, string?)   ArgTypes Encode(value, def, slots) (a Span text gives a list)
	  model:BlockedReason(index?) -> string?         a dimmed row's Reason (why it can't be taken)
	  model:Remember()                 the current steps go into the history (call when sending)
	  model:HistoryPrev() / model:HistoryNext() -> bool   Ctrl+Up / Ctrl+Down (last options.HistorySize)
	  model:ReopenFailed(argIndex?)    a refused command: its failed prompt reopens with its value to edit
	  model:GetState() -> State        what PanelView draws: Prefix, Input, Hint, Preview (the highlighted
	                                   command, grey, while the command prompt is empty), Rows, Highlight,
	                                   PromptKey, plus Ready (Enter would run), Command, Prompt
	Pure helpers: PanelModel.matchTier(label, query) -> 0 exact | 1 prefix | 2 word start | 3 substring | nil
	              PanelModel.rank(rows, query) -> rows (aliases count; ties keep the given order)
	              PanelModel.splitUtf8(text, maxBytes) -> { string }
	ArgTypes / ArgWalk / AdminProtocol come from ReplicatedStorage.Shared.Admin, looked up lazily so a missing
	module never breaks the client boot; options can inject them (specs).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type ArgDef = {
	Name: string,
	Type: string,
	Optional: boolean?,
	Default: any,
	Needs: string?,
	When: any,
	Options: { [string]: any }?,
}
export type CatalogEntry = {
	Name: string,
	Aliases: { string }?,
	Group: string?,
	Description: string?,
	Order: number?,
	Confirm: boolean?,
	Args: { ArgDef }?,
}
export type Row = { Label: string, Value: any, Dim: boolean?, Reason: string?, Aliases: { string }? }
export type Request = { Command: string, Args: { any } }
export type Action = { Kind: string, Request: Request?, Line: string?, Reason: string? }
export type Options = {
	ArgTypes: { [string]: any }?,
	ArgWalk: any?,
	Protocol: any?,
	GetEnv: (() -> { [string]: any })?,
	HistorySize: number?,
	HintFormat: string?,
}

type Step = { Label: string, Value: any, Def: ArgDef?, Skipped: boolean?, Confirm: boolean? }
type Prompt = { Kind: string, Def: ArgDef?, Index: number, Optional: boolean, Confirm: boolean, Name: string }
type HistoryItem = { Steps: { Step }, Line: string }

local PanelModel = {}
PanelModel.__index = PanelModel

local CONFIRM_DEF: ArgDef = table.freeze({ Name = "confirm", Type = "Confirm" }) :: any
local FALLBACK_PROTOCOL = { CommandPrefix = "Admin.", MaxArgs = 8, MaxArgBytes = 64 }

------------------------------------------------------------------------------------------------
-- Shared modules (lazy, never fatal)
------------------------------------------------------------------------------------------------

local function sharedModule(name: string): any
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local folder = if shared ~= nil then shared:FindFirstChild("Admin") else nil
	local module = if folder ~= nil then folder:FindFirstChild(name) else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module)
	return if ok then result else nil
end

-- ArgWalk.active's rule, for when the shared module is missing (the panel still lists commands).
local function fallbackActive(args: { ArgDef }, values: { any }?): { ArgDef }
	local list: { ArgDef } = {}
	local given = values or {}
	for _, def in args do
		local when = def.When
		if when ~= nil then
			if type(when) ~= "table" or type(when.Arg) ~= "string" or type(when.Is) ~= "table" then
				continue
			end
			local value: any = nil
			local found = false
			for index, earlier in list do
				if earlier.Name == when.Arg then
					found = true
					value = given[index]
					if value == nil then
						value = earlier.Default
					end
					break
				end
			end
			if not found or value == nil or table.find(when.Is, value) == nil then
				continue
			end
		end
		table.insert(list, def)
	end
	return list
end

------------------------------------------------------------------------------------------------
-- Pure helpers
------------------------------------------------------------------------------------------------

local function isWordStart(label: string, position: number): boolean
	if position <= 1 then
		return true
	end
	local previous = string.sub(label, position - 1, position - 1)
	local current = string.sub(label, position, position)
	if not string.match(previous, "%w") then
		return string.match(current, "%w") ~= nil
	end
	if string.match(previous, "%l") and string.match(current, "%u") then
		return true -- camelCase: InkSniper -> "sniper"
	end
	if string.match(previous, "%a") and string.match(current, "%d") then
		return true
	end
	if string.match(previous, "%d") and string.match(current, "%a") then
		return true
	end
	return false
end

-- 0 exact, 1 prefix, 2 a word starts with it, 3 anywhere, nil no match (case-insensitive).
function PanelModel.matchTier(label: string, query: string): number?
	local l = string.lower(label)
	local q = string.lower(query)
	if q == "" then
		return 1
	end
	if l == q then
		return 0
	end
	if string.sub(l, 1, #q) == q then
		return 1
	end
	for position = 2, #l - #q + 1 do
		if string.sub(l, position, position + #q - 1) == q and isWordStart(label, position) then
			return 2
		end
	end
	if string.find(l, q, 1, true) ~= nil then
		return 3
	end
	return nil
end

-- Ranked copy of rows for the query: exact, prefix, word start, substring; a name match beats an alias
-- match of the same tier; ties keep the given order. Rows that match nothing are left out.
function PanelModel.rank(rows: { Row }, query: string): { Row }
	if query == "" then
		return table.clone(rows)
	end
	type Scored = { Row: Row, Tier: number, Alias: boolean, Index: number }
	local scored: { Scored } = {}
	for index, row in rows do
		local best = PanelModel.matchTier(row.Label, query)
		local viaAlias = false
		if type(row.Aliases) == "table" then
			for _, alias in row.Aliases :: { string } do
				if type(alias) == "string" then
					local tier = PanelModel.matchTier(alias, query)
					if tier ~= nil and (best == nil or tier < (best :: number)) then
						best = tier
						viaAlias = true
					end
				end
			end
		end
		if best ~= nil then
			table.insert(scored, { Row = row, Tier = best, Alias = viaAlias, Index = index })
		end
	end
	table.sort(scored, function(a: Scored, b: Scored): boolean
		if a.Tier ~= b.Tier then
			return a.Tier < b.Tier
		end
		if a.Alias ~= b.Alias then
			return not a.Alias
		end
		return a.Index < b.Index
	end)
	local out: { Row } = {}
	for _, item in scored do
		table.insert(out, item.Row)
	end
	return out
end

-- Splits text into pieces of at most maxBytes bytes, never inside a UTF-8 character.
function PanelModel.splitUtf8(text: string, maxBytes: number): { string }
	local pieces: { string } = {}
	local current = ""
	for _, code in utf8.codes(text) do
		local char = utf8.char(code)
		if #current + #char > maxBytes then
			table.insert(pieces, current)
			current = ""
		end
		current ..= char
	end
	if current ~= "" then
		table.insert(pieces, current)
	end
	return pieces
end

local function sanitize(text: string): string
	local cleaned = string.gsub(text, "[\\\t\r\n]", "")
	return cleaned
end

local function trim(text: string): string
	local trimmed = string.match(text, "^%s*(.-)%s*$")
	return trimmed or text
end

local function cloneSteps(steps: { Step }): { Step }
	local out: { Step } = {}
	for i, step in steps do
		out[i] = table.clone(step)
	end
	return out
end

------------------------------------------------------------------------------------------------
-- Model
------------------------------------------------------------------------------------------------

export type Model = typeof(setmetatable(
	{} :: {
		_options: Options,
		_catalog: { CatalogEntry },
		_steps: { Step },
		_input: string,
		_rows: { Row },
		_highlight: number,
		_touched: boolean,
		_history: { HistoryItem },
		_historyIndex: number?,
		_draft: { Steps: { Step }, Input: string }?,
		_types: { [string]: any }?,
		_walk: any?,
		_protocol: any?,
		_warned: { [string]: boolean },
	},
	PanelModel
))

function PanelModel.new(options: Options?): Model
	local self = setmetatable({
		_options = options or {},
		_catalog = {},
		_steps = {},
		_input = "",
		_rows = {},
		_highlight = 0,
		_touched = false,
		_history = {},
		_historyIndex = nil,
		_draft = nil,
		_types = nil,
		_walk = nil,
		_protocol = nil,
		_warned = {},
	}, PanelModel)
	return self
end

function PanelModel._typesTable(self: Model): { [string]: any }
	if self._options.ArgTypes ~= nil then
		return self._options.ArgTypes :: { [string]: any }
	end
	if self._types == nil then
		local found = sharedModule("ArgTypes")
		if type(found) == "table" then
			self._types = found
		end
	end
	return self._types or {}
end

function PanelModel._walker(self: Model): any
	if self._options.ArgWalk ~= nil then
		return self._options.ArgWalk
	end
	if self._walk == nil then
		local found = sharedModule("ArgWalk")
		if type(found) == "table" and type(found.active) == "function" then
			self._walk = found
		end
	end
	return self._walk
end

function PanelModel._proto(self: Model): any
	if self._options.Protocol ~= nil then
		return self._options.Protocol
	end
	if self._protocol == nil then
		local found = sharedModule("AdminProtocol")
		self._protocol = if type(found) == "table" then found else FALLBACK_PROTOCOL
	end
	return self._protocol
end

function PanelModel._env(self: Model): { [string]: any }
	local env: { [string]: any } = {}
	if self._options.GetEnv ~= nil then
		local ok, result = pcall(self._options.GetEnv :: () -> { [string]: any })
		if ok and type(result) == "table" then
			env = table.clone(result)
		end
	end
	env.Catalog = self._catalog
	return env
end

function PanelModel._warnOnce(self: Model, key: string, message: string)
	if not self._warned[key] then
		self._warned[key] = true
		warn("[Admin] " .. message)
	end
end

-- The command's active args for the values given so far, plus the yes / no prompt of Confirm commands.
function PanelModel._active(self: Model): { ArgDef }
	local first = self._steps[1]
	if first == nil then
		return {}
	end
	local entry = first.Value :: CatalogEntry
	local args: { ArgDef } = if type(entry.Args) == "table" then entry.Args :: { ArgDef } else {}
	local values: { any } = {}
	for i = 2, #self._steps do
		local step = self._steps[i]
		if not step.Skipped and not step.Confirm then
			values[i - 1] = step.Value
		end
	end
	local walk = self:_walker()
	local list: { ArgDef }
	if walk ~= nil then
		local ok, result = pcall(walk.active, args, values)
		list = if ok and type(result) == "table" then table.clone(result) else fallbackActive(args, values)
	else
		list = fallbackActive(args, values)
	end
	if entry.Confirm == true then
		table.insert(list, CONFIRM_DEF)
	end
	return list
end

function PanelModel._prompt(self: Model): Prompt?
	if #self._steps == 0 then
		return { Kind = "Command", Def = nil, Index = 0, Optional = false, Confirm = false, Name = "command" }
	end
	local active = self:_active()
	local index = #self._steps -- steps[1] is the command, so arg k is step k + 1
	local def = active[index]
	if def == nil then
		return nil
	end
	local confirm = def == CONFIRM_DEF
	return {
		Kind = "Arg",
		Def = def,
		Index = index,
		Optional = not confirm and def.Optional == true,
		Confirm = confirm,
		Name = if type(def.Name) == "string" then def.Name else "value",
	}
end

function PanelModel._isRest(self: Model, prompt: Prompt?): boolean
	if prompt == nil or prompt.Def == nil then
		return false
	end
	local def = prompt.Def :: ArgDef
	if type(def.Options) == "table" and (def.Options :: any).Span == true then
		return true
	end
	local argType = self:_typesTable()[def.Type]
	return type(argType) == "table" and argType.Rest == true
end

-- True when an arg the server needs is still missing after the current position.
function PanelModel._requiredRemaining(self: Model): boolean
	if #self._steps == 0 then
		return true
	end
	local active = self:_active()
	for index = #self._steps, #active do
		local def = active[index]
		if def == CONFIRM_DEF or def.Optional ~= true then
			return true
		end
	end
	return false
end

function PanelModel._suggest(self: Model, prompt: Prompt): { Row }
	local def = prompt.Def :: ArgDef
	local types = self:_typesTable()
	local argType = types[def.Type]
	if prompt.Confirm and (type(argType) ~= "table" or type(argType.Suggest) ~= "function") then
		return { { Label = "yes", Value = true }, { Label = "no", Value = false } }
	end
	if type(argType) ~= "table" or type(argType.Suggest) ~= "function" then
		-- unknown type: the typed text itself
		return if self._input ~= "" then { { Label = self._input, Value = self._input } } else {}
	end
	local ok, result = pcall(argType.Suggest, self._input, def, self:_env())
	if not ok or type(result) ~= "table" then
		self:_warnOnce("suggest:" .. def.Type, string.format("%s.Suggest failed: %s", def.Type, tostring(result)))
		return {}
	end
	local rows: { Row } = {}
	for _, row in result do
		if type(row) == "table" and type(row.Label) == "string" then
			table.insert(rows, row :: Row)
		end
	end
	return rows
end

function PanelModel._firstUsable(self: Model): number
	for index, row in self._rows do
		if not row.Dim then
			return index
		end
	end
	return 0
end

function PanelModel._refresh(self: Model, keepLabel: string?)
	local prompt = self:_prompt()
	local rows: { Row }
	local browseOnly = false
	if prompt == nil then
		rows = {}
	elseif prompt.Kind == "Command" then
		local all: { Row } = {}
		for _, entry in self._catalog do
			table.insert(all, { Label = entry.Name, Value = entry, Aliases = entry.Aliases })
		end
		rows = PanelModel.rank(all, self._input)
	else
		local suggested = self:_suggest(prompt)
		local ranked = if self:_isRest(prompt) then suggested else PanelModel.rank(suggested, self._input)
		-- Suggest knows its type best: when ranking drops everything, keep its rows on show to browse, but
		-- highlight none of them (integrator fix, 2026-10-09 live retest): typed text that matches nobody (a typo,
		-- a splatted bot's name, a raw "b:1") must never quietly become the first row ("me") on Enter or Space.
		-- Enter then answers NoMatch; the arrows still pick a row on purpose.
		if #ranked == 0 and #suggested > 0 then
			rows = suggested
			browseOnly = true
		else
			rows = ranked
		end
	end
	self._rows = rows
	self._highlight = if browseOnly then 0 else self:_firstUsable()
	if keepLabel ~= nil then
		for index, row in rows do
			if row.Label == keepLabel and not row.Dim then
				self._highlight = index
				break
			end
		end
	end
end

------------------------------------------------------------------------------------------------
-- Public
------------------------------------------------------------------------------------------------

function PanelModel.SetCatalog(self: Model, commands: { CatalogEntry })
	local list: { CatalogEntry } = {}
	if type(commands) == "table" then
		for _, entry in commands do
			if type(entry) == "table" and type(entry.Name) == "string" and entry.Name ~= "" then
				table.insert(list, entry)
			end
		end
	end
	self._catalog = list
	-- steps that name a command which is gone start over
	local first = self._steps[1]
	if first ~= nil then
		local known = false
		for _, entry in list do
			if entry.Name == (first.Value :: CatalogEntry).Name then
				first.Value = entry
				known = true
				break
			end
		end
		if not known then
			self._steps = {}
			self._input = ""
		end
	end
	self:_refresh()
end

function PanelModel.GetCatalog(self: Model): { CatalogEntry }
	return self._catalog
end

function PanelModel.Reset(self: Model)
	self._steps = {}
	self._input = ""
	self._touched = false
	self._historyIndex = nil
	self._draft = nil
	self:_refresh()
end

-- Re-reads the suggestions (players joined, the round changed), keeping the highlighted row when it stays.
function PanelModel.Refresh(self: Model)
	local current = self._rows[self._highlight]
	self:_refresh(if current ~= nil and self._touched then current.Label else nil)
end

function PanelModel.SetText(self: Model, text: string): { Accepted: number, NoMatch: boolean }
	local remaining = sanitize(if type(text) == "string" then text else "")
	local accepted = 0
	local noMatch = false
	self._touched = false
	self._historyIndex = nil
	while true do
		local prompt = self:_prompt()
		if prompt == nil then
			-- everything is filled in: nothing to type into
			noMatch = trim(remaining) ~= ""
			self._input = ""
			break
		end
		if self:_isRest(prompt) then
			self._input = (string.gsub(remaining, "^%s+", ""))
			break
		end
		-- a Space typed into an empty prompt takes the highlighted row (the preview in the bubble)
		if accepted == 0 and self._input == "" and string.match(remaining, "^%s+$") ~= nil then
			if self:Accept() == "Accepted" then
				accepted += 1
			end
			remaining = ""
			self._input = ""
			break
		end
		local head, rest = string.match(remaining, "^(%S*)%s(.*)$")
		if head == nil then
			self._input = remaining
			break
		end
		if head == "" then
			remaining = rest :: string
			continue
		end
		self._input = head :: string
		self:_refresh()
		local result = self:Accept()
		if result == "Accepted" then
			accepted += 1
			remaining = rest :: string
		elseif result == "Cancelled" then
			remaining = ""
			break
		else
			noMatch = true
			self._input = head :: string
			break
		end
	end
	self:_refresh()
	return { Accepted = accepted, NoMatch = noMatch }
end

function PanelModel.Move(self: Model, delta: number): boolean
	local count = #self._rows
	if count == 0 or delta == 0 then
		return false
	end
	local step = if delta > 0 then 1 else -1
	local index = self._highlight
	for _ = 1, count do
		index += step
		if index > count then
			index = 1
		elseif index < 1 then
			index = count
		end
		if not self._rows[index].Dim then
			local moved = index ~= self._highlight
			self._highlight = index
			self._touched = true
			return moved
		end
	end
	return false
end

function PanelModel.SetHighlight(self: Model, index: number): boolean
	local row = self._rows[index]
	if row == nil or row.Dim or index == self._highlight then
		return false
	end
	self._highlight = index
	return true
end

function PanelModel.Accept(self: Model, index: number?): string
	local prompt = self:_prompt()
	if prompt == nil then
		return "Done"
	end
	local row = self._rows[index or self._highlight]
	if row == nil or row.Dim then
		return "NoRow"
	end
	if prompt.Kind == "Command" then
		table.insert(self._steps, { Label = row.Label, Value = row.Value })
	elseif prompt.Confirm then
		if row.Value ~= true then
			self:Reset()
			return "Cancelled"
		end
		table.insert(self._steps, { Label = row.Label, Value = true, Def = prompt.Def, Confirm = true })
	else
		local label = row.Label
		if self:_isRest(prompt) then
			label = trim(label)
		end
		table.insert(self._steps, { Label = label, Value = row.Value, Def = prompt.Def })
	end
	self._input = ""
	self._touched = false
	self._historyIndex = nil
	self:_refresh()
	return "Accepted"
end

-- Leaves an optional prompt to its default.
function PanelModel._skip(self: Model, prompt: Prompt)
	table.insert(self._steps, { Label = "", Value = nil, Def = prompt.Def, Skipped = true })
	self._input = ""
	self._touched = false
	self:_refresh()
end

function PanelModel.Tab(self: Model): string
	local prompt = self:_prompt()
	if prompt == nil then
		return "Done"
	end
	local result = self:Accept()
	if result == "NoRow" and prompt.Optional and self._input == "" then
		self:_skip(prompt)
		return "Skipped"
	end
	return result
end

function PanelModel.Back(self: Model): boolean
	if self._input ~= "" or #self._steps == 0 then
		return false
	end
	local step = table.remove(self._steps) :: Step
	self._input = if step.Skipped then "" else step.Label
	self._touched = false
	self._historyIndex = nil
	self:_refresh(step.Label)
	return true
end

function PanelModel.Enter(self: Model): Action
	-- Enter on an empty bar closes it, unless the highlight was moved onto a command
	if #self._steps == 0 and self._input == "" and not (self._touched and self._rows[self._highlight] ~= nil) then
		return { Kind = "Close" }
	end
	local prompt = self:_prompt()
	if prompt ~= nil then
		if prompt.Optional and self._input == "" and not self._touched then
			-- an untouched empty optional prompt keeps its default
			if self:_requiredRemainingAfter(prompt) then
				self:_skip(prompt)
				return { Kind = "Next" }
			end
			return self:_run()
		end
		local result = self:Accept()
		if result == "Cancelled" then
			return { Kind = "Cancelled" }
		elseif result == "NoRow" then
			return { Kind = "None", Reason = self:BlockedReason() or "NoMatch" }
		end
	end
	if self:_requiredRemaining() then
		return { Kind = "Next" }
	end
	return self:_run()
end

-- Whether a required arg comes after the given (current) prompt.
function PanelModel._requiredRemainingAfter(self: Model, prompt: Prompt): boolean
	local active = self:_active()
	for index = prompt.Index + 1, #active do
		local def = active[index]
		if def == CONFIRM_DEF or def.Optional ~= true then
			return true
		end
	end
	return false
end

function PanelModel._run(self: Model): Action
	local request, problem = self:BuildRequest()
	if request == nil then
		return { Kind = "None", Reason = problem }
	end
	return { Kind = "Run", Request = request, Line = self:_line() }
end

function PanelModel._line(self: Model): string
	local parts: { string } = {}
	for _, step in self._steps do
		if not step.Skipped and step.Label ~= "" then
			table.insert(parts, step.Label)
		end
	end
	return table.concat(parts, " ")
end

local function isSpan(def: ArgDef?): boolean
	return def ~= nil and type(def.Options) == "table" and (def.Options :: any).Span == true
end

local function wireOk(value: any, maxBytes: number): boolean
	if type(value) == "string" then
		return #value <= maxBytes and utf8.len(value) ~= nil
	end
	return type(value) == "number" or type(value) == "boolean"
end

-- The DebugCommand payload for the steps so far: one wire value per active arg (a Span text may fill
-- several slots), the Confirm `true` last. Trailing skipped optional args are left out (the server fills
-- their Default); a skipped Span text sends no strings; another skipped arg before a given one sends its
-- Default (or "").
function PanelModel.BuildRequest(self: Model): (Request?, string?)
	local steps = self._steps
	local first = steps[1]
	if first == nil then
		return nil, "No command"
	end
	local entry = first.Value :: CatalogEntry
	local proto = self:_proto()
	local maxArgs = if type(proto.MaxArgs) == "number" then proto.MaxArgs else 8
	local maxBytes = if type(proto.MaxArgBytes) == "number" then proto.MaxArgBytes else 64
	local types = self:_typesTable()
	local last = 1
	for i = 2, #steps do
		if not steps[i].Skipped then
			last = i
		end
	end
	-- slots the steps after `index` need at least
	local function reserved(index: number): number
		local count = 0
		for j = index + 1, last do
			local later = steps[j]
			if not (later.Skipped and isSpan(later.Def)) then
				count += 1
			end
		end
		return count
	end
	local function encode(value: any, def: ArgDef, slots: number): (any, string?)
		local argType = types[def.Type]
		if type(argType) == "table" and type(argType.Encode) == "function" then
			local ok, wire, why = pcall(argType.Encode, value, def, slots)
			if not ok then
				return nil, string.format("Can't send %s", def.Name)
			end
			return wire, why
		end
		if isSpan(def) then
			return PanelModel.splitUtf8(trim(tostring(value)), maxBytes), nil
		end
		return value, nil
	end
	local args: { any } = {}
	for i = 2, last do
		local step = steps[i]
		if step.Confirm then
			table.insert(args, true)
			continue
		end
		local def = step.Def :: ArgDef
		if step.Skipped then
			if isSpan(def) then
				continue
			end
			local wire: any = nil
			if def.Default ~= nil then
				wire = encode(def.Default, def, 1)
			end
			if type(wire) == "table" or not wireOk(wire, maxBytes) then
				local default = def.Default
				wire = if wireOk(default, maxBytes) then default else ""
			end
			table.insert(args, wire)
			continue
		end
		local slots = maxArgs - #args - reserved(i)
		local wire, why = encode(step.Value, def, slots)
		if wire == nil then
			return nil, why or string.format("Can't send %s", def.Name)
		end
		if type(wire) == "table" then
			for _, piece in wire :: { any } do
				if not wireOk(piece, maxBytes) then
					return nil, string.format("Can't send %s", def.Name)
				end
				table.insert(args, piece)
			end
		elseif wireOk(wire, maxBytes) then
			table.insert(args, wire)
		else
			return nil, string.format("%s is too long", def.Name)
		end
	end
	if #args > maxArgs then
		return nil, "That's too long to send"
	end
	return { Command = tostring(proto.CommandPrefix or "Admin.") .. entry.Name, Args = args }, nil
end

-- Why the typed value can't be taken: the Reason of a dimmed row (the given one, else the best match).
function PanelModel.BlockedReason(self: Model, index: number?): string?
	local row = self._rows[index or 1]
	if index == nil and self._input == "" then
		return nil
	end
	if row ~= nil and row.Dim and type((row :: any).Reason) == "string" then
		return (row :: any).Reason
	end
	return nil
end

function PanelModel.Remember(self: Model)
	if #self._steps == 0 then
		return
	end
	local line = self:_line()
	local newest = self._history[#self._history]
	if newest == nil or newest.Line ~= line then
		table.insert(self._history, { Steps = cloneSteps(self._steps), Line = line })
	end
	local limit = self._options.HistorySize or 20
	while #self._history > limit do
		table.remove(self._history, 1)
	end
	self._historyIndex = nil
	self._draft = nil
end

function PanelModel._load(self: Model, steps: { Step }, input: string)
	self._steps = cloneSteps(steps)
	self._input = input
	self._touched = false
	self:_refresh()
end

function PanelModel.HistoryPrev(self: Model): boolean
	local count = #self._history
	if count == 0 then
		return false
	end
	local index = self._historyIndex
	if index == nil then
		self._draft = { Steps = cloneSteps(self._steps), Input = self._input }
		index = count
	elseif index > 1 then
		index -= 1
	else
		return false
	end
	self:_load(self._history[index].Steps, "")
	self._historyIndex = index
	return true
end

function PanelModel.HistoryNext(self: Model): boolean
	local index = self._historyIndex
	if index == nil then
		return false
	end
	if index < #self._history then
		self:_load(self._history[index + 1].Steps, "")
		self._historyIndex = index + 1
	else
		local draft = self._draft
		self:_load(if draft ~= nil then draft.Steps else {}, if draft ~= nil then draft.Input else "")
		self._historyIndex = nil
		self._draft = nil
	end
	return true
end

function PanelModel.GetHistory(self: Model): { string }
	local lines: { string } = {}
	for _, item in self._history do
		table.insert(lines, item.Line)
	end
	return lines
end

-- A refused command: the prompt that failed reopens with its value ready to edit. argIndex is the 1-based
-- arg the server blamed (AdminResult Data.Arg, when it sends one); else the last given arg (or the command).
function PanelModel.ReopenFailed(self: Model, argIndex: number?)
	if #self._steps == 0 then
		return
	end
	local target = #self._steps
	if type(argIndex) == "number" and argIndex >= 1 and argIndex + 1 <= #self._steps then
		target = math.floor(argIndex) + 1
	else
		while target > 1 and (self._steps[target].Confirm or self._steps[target].Skipped) do
			target -= 1
		end
	end
	local step = self._steps[target]
	while #self._steps >= target do
		table.remove(self._steps)
	end
	self._input = step.Label
	self._touched = false
	self._historyIndex = nil
	self:_refresh(step.Label)
end

export type State = {
	Prefix: string,
	Input: string,
	Hint: string?,
	Rows: { { Label: string, Dim: boolean? } },
	Highlight: number,
	PromptKey: string,
	Preview: string?,
	Ready: boolean,
	Command: string?,
	Prompt: string?,
	PromptType: string?,
	Optional: boolean,
}

function PanelModel.GetState(self: Model): State
	local prompt = self:_prompt()
	local rows: { { Label: string, Dim: boolean? } } = {}
	for _, row in self._rows do
		table.insert(rows, { Label = row.Label, Dim = row.Dim == true })
	end
	local hint: string? = nil
	if prompt ~= nil and prompt.Kind == "Arg" and self._input == "" then
		hint = string.format(self._options.HintFormat or "‹%s›", prompt.Name)
	end
	-- the command prompt previews the highlighted command, grey, while nothing is typed (the reference)
	local preview: string? = nil
	if prompt ~= nil and prompt.Kind == "Command" and self._input == "" then
		local row = self._rows[self._highlight]
		preview = if row ~= nil then row.Label else nil
	end
	local first = self._steps[1]
	return {
		Prefix = self:_line(),
		Input = self._input,
		Hint = hint,
		Preview = preview,
		Rows = rows,
		Highlight = self._highlight,
		PromptKey = tostring(#self._steps) .. ":" .. (if prompt ~= nil then prompt.Name else "done"),
		Ready = #self._steps > 0 and not self:_requiredRemainingFromInput(prompt),
		Command = if first ~= nil then (first.Value :: CatalogEntry).Name else nil,
		Prompt = if prompt ~= nil then prompt.Name else nil,
		PromptType = if prompt ~= nil and prompt.Def ~= nil then (prompt.Def :: ArgDef).Type else nil,
		Optional = prompt ~= nil and prompt.Optional,
	}
end

-- For GetState.Ready: would Enter run now (the current prompt optional and empty, nothing required after)?
function PanelModel._requiredRemainingFromInput(self: Model, prompt: Prompt?): boolean
	if prompt == nil then
		return false
	end
	if prompt.Kind == "Command" then
		return true
	end
	if not prompt.Optional then
		return true
	end
	return self:_requiredRemainingAfter(prompt)
end

return PanelModel
