--!strict
--[[
	UpdateLogModel: the Update List's cards, read from Shared.Config.UpdateLog, checked and sorted. Pure (no Instances,
	no services, no events). Read by the lobby top bar (HudCorner: "Soon!" while latest() == 0, D23) and by
	UpdateListController (the screen, and the join auto-open against the LastSeenUpdate setting, D14 / D15).
	(2026-11-11, Update List build, ul-data; reference/update_list/build/CONTRACT.md section 3, PLAN.md section 4b, D3)

		entries(): { Entry }             the valid blocks, newest Update first; blocks of one Update in written order (D3)
		latest(): number                 the highest valid Update; 0 when there is none
		pages(perPage): { { Entry } }    entries() cut into pages of perPage cards (4 on PC / TV, 3 on touch); an empty
		                                 log is one empty page, so #pages(n) == pageCount(n) always
		pageCount(perPage): number       at least 1
		isNew(entry, lastSeen): boolean  entry.Update > lastSeen (the LastSeenUpdate setting; a missing mark counts as 0)
		problems(): { string }           one line per skipped block, in written order (the controller warns them once)
		setSource(list) / reset()        specs only: read `list` instead of UpdateLog / go back to UpdateLog

	Entry = { Update, Name, Description, Image, Date, DateText ("10 Nov 2026"), Index (the block's place in UpdateLog as
	written: 1 = the first, oldest block) }. Every call returns fresh tables, so callers may change them freely.
	perPage below 1 (or not a number) counts as 1, a fraction is rounded down.

	A block is skipped (never a broken screen) when it is not a { ... } table, or when:
	- Update is not a whole number from 1 to 1000000 (1000000 = the LastSeenUpdate setting's Max: a higher Update could
	  never be marked seen, so the list would open on every join);
	- Name is not 1-40 characters, or only spaces;
	- Description is not 1-300 characters, or only spaces;
	- Image is not "rbxassetid://<digits>" (or the id is 0);
	- Date is not a real calendar date written "YYYY-MM-DD" (year 2000 or later).
	An UpdateLog that fails to load (a typo in the module) reads as an empty log with one problem line.
]]

local UpdateLogModel = {}

export type Entry = {
	Update: number,
	Name: string,
	Description: string,
	Image: string,
	Date: string,
	DateText: string,
	Index: number,
}

-- (audit 2026-11-12, shared#46) the seen mark's ceiling is SettingsConfig's (it was a copy: 1000000)
local MAX_UPDATE = (require(script.Parent.Config.SettingsConfig) :: any).Fields.LastSeenUpdate.Max :: number
local MAX_PER_PAGE = 1000000
local NAME_MAX = 40
local DESCRIPTION_MAX = 300
local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
local MONTH_DAYS = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }

type Loaded = { Entries: { Entry }, Problems: { string } }

local overridden = false -- setSource was called (specs)
local override: any = nil
local loaded: Loaded? = nil

-- A value as a problem line shows it: text in quotes (one line, cut at 40 characters), else its value or kind.
local function shown(value: any): string
	if value == nil then
		return "nothing"
	elseif type(value) == "number" or type(value) == "boolean" then
		return tostring(value)
	elseif type(value) ~= "string" then
		return "a " .. typeof(value)
	end
	local text = string.gsub(value, "%c", " ")
	local count = utf8.len(text)
	if count ~= nil and count > 40 then
		text = string.sub(text, 1, (utf8.offset(text, 38) :: number) - 1) .. "..."
	elseif count == nil and #text > 40 then
		text = string.sub(text, 1, 37) .. "..."
	end
	return '"' .. text .. '"'
end

local function checkUpdate(value: any, reasons: { string })
	if type(value) ~= "number" or value ~= value or value % 1 ~= 0 or value < 1 or value > MAX_UPDATE then
		table.insert(reasons, string.format("Update must be a whole number from 1 to %d (got %s)", MAX_UPDATE, shown(value)))
	end
end

local function checkText(value: any, field: string, max: number, reasons: { string })
	if type(value) ~= "string" then
		table.insert(reasons, string.format("%s must be text in quotes (got %s)", field, shown(value)))
		return
	end
	local count = utf8.len(value)
	if count == nil then
		table.insert(reasons, field .. " is not valid text (UTF-8)")
	elseif string.find(value, "%S") == nil then
		table.insert(reasons, field .. " is empty")
	elseif count > max then
		table.insert(reasons, string.format("%s has %d characters (at most %d)", field, count, max))
	end
end

local function checkImage(value: any, reasons: { string })
	local digits = if type(value) == "string" then string.match(value, "^rbxassetid://(%d+)$") else nil
	if digits == nil or tonumber(digits) == 0 then
		table.insert(reasons, string.format('Image must be "rbxassetid://<the picture\'s number>" (got %s)', shown(value)))
	end
end

-- (year, month, day) of a real "YYYY-MM-DD" date in 2000 or later, else nil.
local function parseDate(value: any): (number?, number?, number?)
	if type(value) ~= "string" then
		return nil, nil, nil
	end
	local y, m, d = string.match(value, "^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
	if y == nil or m == nil or d == nil then
		return nil, nil, nil
	end
	local year, month, day = tonumber(y) :: number, tonumber(m) :: number, tonumber(d) :: number
	if year < 2000 or month < 1 or month > 12 or day < 1 then
		return nil, nil, nil
	end
	local days = MONTH_DAYS[month]
	if month == 2 and year % 4 == 0 and (year % 100 ~= 0 or year % 400 == 0) then
		days = 29
	end
	if day > days then
		return nil, nil, nil
	end
	return year, month, day
end

-- The list to read: setSource's, else Shared.Config.UpdateLog (a module that fails to load is a problem, not an error).
local function readSource(): (any, string?)
	if overridden then
		return override, nil
	end
	local ok, result = pcall(function(): any
		return require(script.Parent.Config.UpdateLog) :: any
	end)
	if not ok then
		return nil, "UpdateLog could not be loaded, so the Update List is empty: " .. tostring(result)
	end
	return result, nil
end

local function build(): Loaded
	local list, loadProblem = readSource()
	local entries: { Entry } = {}
	local problems: { string } = {}
	if loadProblem ~= nil then
		table.insert(problems, loadProblem)
		return { Entries = entries, Problems = problems }
	end
	if type(list) ~= "table" then
		table.insert(problems, string.format("UpdateLog must return a list of { ... } blocks (got %s)", shown(list)))
		return { Entries = entries, Problems = problems }
	end
	local count = #list
	for key in list do
		if type(key) ~= "number" or key % 1 ~= 0 or key < 1 or key > count then
			table.insert(problems, string.format("UpdateLog: %s is outside a block (each card is its own { ... } block in the list)", shown(key)))
		end
	end
	for index = 1, count do
		local block = list[index]
		if type(block) ~= "table" then
			table.insert(problems, string.format("UpdateLog block %d skipped: not a { ... } block (got %s)", index, shown(block)))
			continue
		end
		local reasons: { string } = {}
		checkUpdate(block.Update, reasons)
		checkText(block.Name, "Name", NAME_MAX, reasons)
		checkText(block.Description, "Description", DESCRIPTION_MAX, reasons)
		checkImage(block.Image, reasons)
		local year, month, day = parseDate(block.Date)
		if year == nil then
			table.insert(reasons, string.format('Date must be a real date written "YYYY-MM-DD", like "2026-11-10" (got %s)', shown(block.Date)))
		end
		if #reasons > 0 then
			local label = if type(block.Name) == "string" then " " .. shown(block.Name) else ""
			table.insert(problems, string.format("UpdateLog block %d%s skipped: %s", index, label, table.concat(reasons, "; ")))
			continue
		end
		table.insert(entries, {
			Update = block.Update,
			Name = block.Name,
			Description = block.Description,
			Image = block.Image,
			Date = block.Date,
			DateText = string.format("%d %s %d", day :: number, MONTHS[month :: number], year :: number),
			Index = index,
		})
	end
	-- newest Update first; blocks of one Update in the order written (PLAN D3)
	table.sort(entries, function(a: Entry, b: Entry): boolean
		if a.Update ~= b.Update then
			return a.Update > b.Update
		end
		return a.Index < b.Index
	end)
	return { Entries = entries, Problems = problems }
end

local function get(): Loaded
	local current = loaded
	if current == nil then
		current = build()
		loaded = current
	end
	return current
end

local function perPageOf(perPage: any): number
	if type(perPage) ~= "number" or perPage ~= perPage or perPage < 1 then
		return 1
	end
	return math.min(math.floor(perPage), MAX_PER_PAGE)
end

function UpdateLogModel.entries(): { Entry }
	local result: { Entry } = {}
	for index, entry in get().Entries do
		result[index] = table.clone(entry)
	end
	return result
end

function UpdateLogModel.latest(): number
	local newest = get().Entries[1]
	return if newest ~= nil then newest.Update else 0
end

function UpdateLogModel.pages(perPage: number): { { Entry } }
	local per = perPageOf(perPage)
	local result: { { Entry } } = { {} }
	for index, entry in UpdateLogModel.entries() do
		local page = math.ceil(index / per)
		local cards = result[page]
		if cards == nil then
			cards = {}
			result[page] = cards
		end
		table.insert(cards, entry)
	end
	return result
end

function UpdateLogModel.pageCount(perPage: number): number
	return math.max(1, math.ceil(#get().Entries / perPageOf(perPage)))
end

function UpdateLogModel.isNew(entry: Entry, lastSeen: number): boolean
	local update = if type(entry) == "table" then (entry :: any).Update else nil
	if type(update) ~= "number" then
		return false
	end
	local seen = if type(lastSeen) == "number" and lastSeen == lastSeen then lastSeen else 0
	return update > seen
end

function UpdateLogModel.problems(): { string }
	return table.clone(get().Problems)
end

-- Specs only: read `list` (any value; a non-list is an empty log with a problem) instead of Shared.Config.UpdateLog.
function UpdateLogModel.setSource(list: any)
	overridden = true
	override = list
	loaded = nil
end

-- Specs only: back to Shared.Config.UpdateLog.
function UpdateLogModel.reset()
	overridden = false
	override = nil
	loaded = nil
end

return UpdateLogModel
