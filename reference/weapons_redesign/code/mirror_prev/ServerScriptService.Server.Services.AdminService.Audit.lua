--!strict
--[[
	Audit — the ring buffer of admin actions on this server (CONTRACT §4.3 step 9, PLAN §7 Logging).
	AdminService's built-in AfterRun hook adds one entry per command that ran (dry runs included).

	Audit.new(size) -> Buffer
		:Add(entry)                 keeps the newest `size` entries
		:List(count?) -> { Entry }  newest first (copies)
		:Count() -> number
		:Clear()
	Owner: server helper, admin panel 2026-10-08.
]]

export type Entry = {
	At: number, -- effects.Now() (os.time seconds by default)
	UserId: number, -- the caller
	Name: string, -- the caller's name
	Command: string, -- definition Name (no prefix)
	Args: { string }, -- the raw wire args, as text
	Ok: boolean,
	Text: string,
	DryRun: boolean,
}

export type Buffer = {
	Add: (self: Buffer, entry: Entry) -> (),
	List: (self: Buffer, count: number?) -> { Entry },
	Count: (self: Buffer) -> number,
	Clear: (self: Buffer) -> (),
}

local Audit = {}

function Audit.new(size: number?): Buffer
	local capacity = math.max(1, math.floor(if type(size) == "number" and size == size then size else 200))
	local items: { Entry } = {}
	local head = 0 -- index of the newest entry
	local count = 0

	local buffer = {} :: Buffer

	function buffer.Add(_self: Buffer, entry: Entry)
		head = head % capacity + 1
		local copy = table.clone(entry)
		copy.Args = table.freeze(table.clone(entry.Args or {}))
		items[head] = table.freeze(copy)
		count = math.min(count + 1, capacity)
	end

	function buffer.List(_self: Buffer, wanted: number?): { Entry }
		local n = count
		if type(wanted) == "number" and wanted == wanted then
			n = math.clamp(math.floor(wanted), 0, count)
		end
		local out: { Entry } = table.create(n)
		local index = head
		for _ = 1, n do
			table.insert(out, items[index])
			index -= 1
			if index < 1 then
				index = capacity
			end
		end
		return out
	end

	function buffer.Count(_self: Buffer): number
		return count
	end

	function buffer.Clear(_self: Buffer)
		table.clear(items)
		head = 0
		count = 0
	end

	return table.freeze(buffer)
end

return Audit
