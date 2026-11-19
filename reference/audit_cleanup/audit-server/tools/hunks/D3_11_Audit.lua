-- path: ServerScriptService.Server.Services.AdminService.Audit
-- D3 (server_meta#11): refused attempts can be entries too, and every entry waits in a pending list until AdminService
-- has written it to the profile store.
return {
	{ [==[⇥⇥:Count() -> number
⇥⇥:Clear()
]==], [==[⇥⇥:Count() -> number
⇥⇥:Clear()
⇥⇥(audit 2026-11-12, D3 / server_meta#11) every added entry also waits in a pending list (newest PENDING_MAX) until
⇥⇥AdminService writes it to the profile store (DataService:AppendAdminAudit):
⇥⇥:TakePending(max?) -> { Entry }   the oldest pending entries, removed from the list
⇥⇥:Requeue(entries)                 puts entries a write failed on back in front, for the next try
⇥⇥Clear() leaves the pending list alone (cleared entries are still written).
]==] },
	{ [==[⇥DryRun: boolean,
}
]==], [==[⇥DryRun: boolean,
⇥Refused: boolean?, -- (audit 2026-11-12, server_meta#11) refused before it ran (not an admin, bad args, a guard, a hook)
}
]==] },
	{ [==[⇥Clear: (self: Buffer) -> (),
}
]==], [==[⇥Clear: (self: Buffer) -> (),
⇥TakePending: (self: Buffer, max: number?) -> { Entry }, -- (audit 2026-11-12, server_meta#11)
⇥Requeue: (self: Buffer, entries: { Entry }) -> (),
}

-- (audit 2026-11-12, server_meta#11) the most entries kept waiting for the store (oldest dropped first)
local PENDING_MAX = 1000
]==] },
	{ [==[⇥local count = 0

⇥local buffer = {} :: Buffer
]==], [==[⇥local count = 0
⇥local pending: { Entry } = {} -- (audit 2026-11-12, server_meta#11) not yet written to the store, oldest first

⇥local buffer = {} :: Buffer
]==] },
	{ [==[⇥⇥items[head] = table.freeze(copy)
⇥⇥count = math.min(count + 1, capacity)
⇥end
]==], [==[⇥⇥items[head] = table.freeze(copy)
⇥⇥count = math.min(count + 1, capacity)
⇥⇥table.insert(pending, items[head])
⇥⇥if #pending > PENDING_MAX then
⇥⇥⇥table.remove(pending, 1)
⇥⇥end
⇥end
]==] },
	{ [==[⇥function buffer.Clear(_self: Buffer)
⇥⇥table.clear(items)
⇥⇥head = 0
⇥⇥count = 0
⇥end
]==], [==[⇥function buffer.Clear(_self: Buffer)
⇥⇥table.clear(items)
⇥⇥head = 0
⇥⇥count = 0
⇥end

⇥function buffer.TakePending(_self: Buffer, max: number?): { Entry }
⇥⇥local n = #pending
⇥⇥if type(max) == "number" and max == max then
⇥⇥⇥n = math.clamp(math.floor(max), 0, n)
⇥⇥end
⇥⇥local out = table.move(pending, 1, n, 1, table.create(n))
⇥⇥pending = table.move(pending, n + 1, #pending, 1, {})
⇥⇥return out
⇥end

⇥function buffer.Requeue(_self: Buffer, entries: { Entry })
⇥⇥local merged = table.move(entries, 1, #entries, 1, table.create(#entries + #pending))
⇥⇥table.move(pending, 1, #pending, #merged + 1, merged)
⇥⇥local extra = #merged - PENDING_MAX
⇥⇥if extra > 0 then
⇥⇥⇥merged = table.move(merged, extra + 1, #merged, 1, table.create(PENDING_MAX))
⇥⇥end
⇥⇥pending = merged
⇥end
]==] },
}
