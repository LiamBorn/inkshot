--!strict
--[[
	Audit — the ring buffer of admin actions on this server (CONTRACT §4.3 step 9, PLAN §7 Logging).
	AdminService's built-in AfterRun hook adds one entry per command that ran (dry runs included).

	Audit.new(size) -> Buffer
		:Add(entry)                 keeps the newest `size` entries
		:List(count?) -> { Entry }  newest first (copies)
		:Count() -> number
		:Clear()
		(audit 2026-11-12, D3 / server_meta#11) every added entry also waits in a pending list (newest PENDING_MAX) until
		AdminService writes it to the profile store (DataService:AppendAdminAudit):
		:TakePending(max?) -> { Entry }   the oldest pending entries, removed from the list
		:Requeue(entries)                 puts entries a write failed on back in front, for the next try
		Clear() leaves the pending list alone (cleared entries are still written).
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
	Refused: boolean?, -- (audit 2026-11-12, server_meta#11) refused before it ran (not an admin, bad args, a guard, a hook)
}

export type Buffer = {
	Add: (self: Buffer, entry: Entry) -> (),
	List: (self: Buffer, count: number?) -> { Entry },
	Count: (self: Buffer) -> number,
	Clear: (self: Buffer) -> (),
	TakePending: (self: Buffer, max: number?) -> { Entry }, -- (audit 2026-11-12, server_meta#11)
	Requeue: (self: Buffer, entries: { Entry }) -> (),
}

-- (audit 2026-11-12, server_meta#11) the most entries kept waiting for the store (oldest dropped first)
local PENDING_MAX = 1000

local Audit = {}

function Audit.new(size: number?): Buffer
	local capacity = math.max(1, math.floor(if type(size) == "number" and size == size then size else 200))
	local items: { Entry } = {}
	local head = 0 -- index of the newest entry
	local count = 0
	local pending: { Entry } = {} -- (audit 2026-11-12, server_meta#11) not yet written to the store, oldest first

	local buffer = {} :: Buffer

	function buffer.Add(_self: Buffer, entry: Entry)
		head = head % capacity + 1
		local copy = table.clone(entry)
		copy.Args = table.freeze(table.clone(entry.Args or {}))
		items[head] = table.freeze(copy)
		count = math.min(count + 1, capacity)
		table.insert(pending, items[head])
		if #pending > PENDING_MAX then
			table.remove(pending, 1)
		end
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

	function buffer.TakePending(_self: Buffer, max: number?): { Entry }
		local n = #pending
		if type(max) == "number" and max == max then
			n = math.clamp(math.floor(max), 0, n)
		end
		local out = table.move(pending, 1, n, 1, table.create(n))
		pending = table.move(pending, n + 1, #pending, 1, {})
		return out
	end

	function buffer.Requeue(_self: Buffer, entries: { Entry })
		local merged = table.move(entries, 1, #entries, 1, table.create(#entries + #pending))
		table.move(pending, 1, #pending, #merged + 1, merged)
		local extra = #merged - PENDING_MAX
		if extra > 0 then
			merged = table.move(merged, extra + 1, #merged, 1, table.create(PENDING_MAX))
		end
		pending = merged
	end

	return table.freeze(buffer)
end

return Audit
